extends Node
## PROGRESSION (autoload, available everywhere as "Progress").
## Remembers things between runs: souls, bought perks and best score.
## Saved to user://progress.cfg. The perks are listed in progression_list.gd.

const SAVE_PATH := "user://progress.cfg"

var souls: int = 0
var best_rounds: int = 0
var runs_played: int = 0
## How many runs were won (the final hero beaten).
var wins: int = 0
## Perk id -> level bought.
var perk_levels: Dictionary = {}


func _ready() -> void:
	load_progress()


func perk_level(perk_id: String) -> int:
	return perk_levels.get(perk_id, 0)


## Souls needed for the next level of a perk (-1 if it is maxed out).
func next_cost(perk: Dictionary) -> int:
	var level := perk_level(perk["id"])
	if level >= perk["costs"].size():
		return -1
	return perk["costs"][level]


func buy(perk: Dictionary) -> bool:
	var cost := next_cost(perk)
	if cost < 0 or souls < cost:
		return false
	souls -= cost
	perk_levels[perk["id"]] = perk_level(perk["id"]) + 1
	save_progress()
	return true


## Adds every bought perk to the boss's bonuses. Called at the start of a run.
func apply_perks(boss: Boss) -> void:
	for perk in ProgressionList.ALL:
		var level := perk_level(perk["id"])
		if level > 0:
			var stat: String = perk["stat"]
			boss.bonuses[stat] = boss.bonus(stat) + float(perk["value"]) * level
	boss.max_health = boss.base_max_health * boss.mult("boss_health")
	boss.health = boss.max_health


## Called at game over. Returns the souls earned this run.
func finish_run(rounds_survived: int, hero_counters: Dictionary, won: bool = false) -> int:
	var counter_levels := 0
	for counter in hero_counters:
		counter_levels += hero_counters[counter]
	var earned := rounds_survived * ProgressionList.SOULS_PER_ROUND + counter_levels * ProgressionList.SOULS_PER_HERO_COUNTER
	if won:
		earned += ProgressionList.SOULS_FOR_VICTORY
		wins += 1
	souls += earned
	runs_played += 1
	best_rounds = maxi(best_rounds, rounds_survived)
	save_progress()
	return earned


func reset_progress() -> void:
	souls = 0
	best_rounds = 0
	runs_played = 0
	wins = 0
	perk_levels.clear()
	save_progress()


func save_progress() -> void:
	# The automatic test must never change the player's real save.
	if "--autotest" in OS.get_cmdline_user_args():
		return
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "souls", souls)
	cfg.set_value("progress", "best_rounds", best_rounds)
	cfg.set_value("progress", "runs_played", runs_played)
	cfg.set_value("progress", "wins", wins)
	cfg.set_value("progress", "perk_levels", perk_levels)
	cfg.save(SAVE_PATH)


func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	souls = cfg.get_value("progress", "souls", 0)
	best_rounds = cfg.get_value("progress", "best_rounds", 0)
	runs_played = cfg.get_value("progress", "runs_played", 0)
	wins = cfg.get_value("progress", "wins", 0)
	perk_levels = cfg.get_value("progress", "perk_levels", {})
