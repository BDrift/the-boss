extends Node
## PROGRESSION (autoload, available everywhere as "Progress").
## Remembers things between runs: gold, bought perks and unlocks, best score,
## won runs and the Hero's Oath. Saved to user://progress.cfg.
## What can be bought is listed in progression_list.gd.

const SAVE_PATH := "user://progress.cfg"

var gold: int = 0
var best_rounds: int = 0
var runs_played: int = 0
var runs_won: int = 0
## Perk id -> level bought.
var perk_levels: Dictionary = {}
## Ids of the unlocks bought (ProgressionList.UNLOCKS).
var unlocks: Array = []
## Highest Hero's Oath beaten (-1 = no run won yet, 0 = won without an oath).
var best_oath_won: int = -1
## The oath chosen in the main menu for the next run (0 = no oath).
var selected_oath: int = 0


func _ready() -> void:
	load_progress()


func perk_level(perk_id: String) -> int:
	return perk_levels.get(perk_id, 0)


## Gold needed for the next level of a perk (-1 if it is maxed out).
func next_cost(perk: Dictionary) -> int:
	var level := perk_level(perk["id"])
	if level >= perk["costs"].size():
		return -1
	return perk["costs"][level]


func buy(perk: Dictionary) -> bool:
	var cost := next_cost(perk)
	if cost < 0 or gold < cost:
		return false
	gold -= cost
	perk_levels[perk["id"]] = perk_level(perk["id"]) + 1
	save_progress()
	return true


func is_unlocked(unlock_id: String) -> bool:
	# The automatic test can unlock everything with --unlock_all.
	if "--unlock_all" in OS.get_cmdline_user_args():
		return true
	return unlocks.has(unlock_id)


func buy_unlock(unlock: Dictionary) -> bool:
	if unlocks.has(unlock["id"]) or gold < int(unlock["cost"]):
		return false
	gold -= int(unlock["cost"])
	unlocks.append(unlock["id"])
	save_progress()
	return true


## The highest oath you may choose: one above the best oath you have beaten.
func max_oath() -> int:
	if best_oath_won < 0:
		return 0
	return mini(best_oath_won + 1, ProgressionList.OATHS.size())


## The oath used in this run (the test can force one with --oath=N).
func active_oath() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--oath="):
			return clampi(int(arg.trim_prefix("--oath=")), 0, ProgressionList.OATHS.size())
	return clampi(selected_oath, 0, max_oath())


## Sum of one rule ("hero_health", ...) over all oath levels in this run.
func oath_value(stat: String) -> float:
	var total := 0.0
	for i in active_oath():
		if ProgressionList.OATHS[i]["stat"] == stat:
			total += float(ProgressionList.OATHS[i]["value"])
	return total


## Adds every bought perk to the boss's bonuses. Called at the start of a run.
func apply_perks(boss: Boss) -> void:
	for perk in ProgressionList.ALL:
		var level := perk_level(perk["id"])
		if level > 0:
			var stat: String = perk["stat"]
			boss.bonuses[stat] = boss.bonus(stat) + float(perk["value"]) * level
	boss.max_health = boss.base_max_health * boss.mult("boss_health")
	boss.health = boss.max_health


## The gold a run is worth (also shown on the end screen).
func gold_for_run(rounds_won: int, hero_counters: Dictionary, won: bool) -> int:
	var counter_levels := 0
	for counter in hero_counters:
		counter_levels += hero_counters[counter]
	var earned := rounds_won * ProgressionList.GOLD_PER_ROUND + counter_levels * ProgressionList.GOLD_PER_HERO_COUNTER
	if won:
		earned += ProgressionList.GOLD_FOR_WIN
	return roundi(earned * (1.0 + ProgressionList.GOLD_PER_OATH * active_oath()))


## Called when the run ends. Returns the gold earned this run.
func finish_run(rounds_won: int, hero_counters: Dictionary, won: bool) -> int:
	var earned := gold_for_run(rounds_won, hero_counters, won)
	gold += earned
	runs_played += 1
	best_rounds = maxi(best_rounds, rounds_won)
	if won:
		runs_won += 1
		best_oath_won = maxi(best_oath_won, active_oath())
	save_progress()
	return earned


func reset_progress() -> void:
	gold = 0
	best_rounds = 0
	runs_played = 0
	runs_won = 0
	perk_levels.clear()
	unlocks.clear()
	best_oath_won = -1
	selected_oath = 0
	save_progress()


func save_progress() -> void:
	# The automatic test must never change the player's real save.
	if "--autotest" in OS.get_cmdline_user_args():
		return
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "gold", gold)
	cfg.set_value("progress", "best_rounds", best_rounds)
	cfg.set_value("progress", "runs_played", runs_played)
	cfg.set_value("progress", "runs_won", runs_won)
	cfg.set_value("progress", "perk_levels", perk_levels)
	cfg.set_value("progress", "unlocks", unlocks)
	cfg.set_value("progress", "best_oath_won", best_oath_won)
	cfg.set_value("progress", "selected_oath", selected_oath)
	cfg.save(SAVE_PATH)


func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	# Older saves called the currency "souls".
	gold = cfg.get_value("progress", "gold", cfg.get_value("progress", "souls", 0))
	best_rounds = cfg.get_value("progress", "best_rounds", 0)
	runs_played = cfg.get_value("progress", "runs_played", 0)
	runs_won = cfg.get_value("progress", "runs_won", 0)
	perk_levels = cfg.get_value("progress", "perk_levels", {})
	unlocks = cfg.get_value("progress", "unlocks", [])
	best_oath_won = cfg.get_value("progress", "best_oath_won", -1)
	selected_oath = cfg.get_value("progress", "selected_oath", 0)
