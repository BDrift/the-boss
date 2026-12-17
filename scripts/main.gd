extends Node3D
## THE GAME MANAGER (attached to the root of main.tscn).
## Runs the round loop:
##   1. A hero walks in through the door (stronger every round).
##   2. Fight until the hero or the boss dies.
##   3. Hero died  -> the hero "learns" (gets a counter to your best damage source),
##                    you pick 1 of 3 upgrades, next round starts.
##      Boss died  -> game over screen with the number of rounds survived.

## Sent when a round starts (the HUD listens to this).
signal round_started(round_number: int, hero: Hero)

const HERO_SCENE := preload("res://scenes/hero.tscn")

## Fraction of the boss's max health restored between rounds.
@export var heal_between_rounds: float = 0.3

var round_number: int = 0
## Counters the hero has learned so far: counter name -> level.
var hero_counters: Dictionary = {}
var damage_tracker := DamageTracker.new()
var hero: Hero
var is_game_over: bool = false

@onready var units: Node3D = $Units
@onready var boss: Boss = $Units/Boss
@onready var hud = $HUD
@onready var round_screen = $RoundScreen
@onready var game_over_screen = $GameOverScreen


func _ready() -> void:
	boss.died.connect(_on_boss_died)
	round_screen.upgrade_chosen.connect(_on_upgrade_chosen)
	hud.setup(self, boss)
	# The automatic test only runs when the game is started with extra
	# command line arguments. Pressing F5 in Godot never starts it.
	if OS.get_cmdline_user_args().size() > 0:
		add_child(load("res://scripts/debug/autotest.gd").new())
	start_round(1)


func start_round(number: int) -> void:
	round_number = number
	damage_tracker.reset()
	hero = HERO_SCENE.instantiate()
	units.add_child(hero)
	hero.global_position = Arena.HERO_DOOR
	hero.setup(round_number, hero_counters)
	hero.damaged.connect(_on_hero_damaged)
	hero.died.connect(_on_hero_died)
	round_started.emit(round_number, hero)
	print("Round %d: hero has %d health, %.1f damage, counters %s" % [
		round_number, hero.max_health, hero.damage, hero_counters])


func _on_hero_damaged(amount: float, source: String) -> void:
	damage_tracker.record(amount, source)


func _on_hero_died(_unit: Unit) -> void:
	if is_game_over:
		return
	# Let the death animation play for a moment.
	await get_tree().create_timer(1.2).timeout
	if is_game_over:
		return
	_clear_minions()

	# ---- THE HERO LEARNS ----
	var top_source := damage_tracker.get_top_source()
	var learn_message := ""
	var counter := ""
	if top_source != "":
		counter = HeroCounters.COUNTER_FOR_SOURCE[top_source]
		hero_counters[counter] = hero_counters.get(counter, 0) + 1
		learn_message = HeroCounters.learn_message(top_source, counter, hero_counters[counter])
	print("Round %d won. Damage to hero: %s -> learned %s" % [round_number, damage_tracker.totals, counter])

	get_tree().paused = true
	round_screen.show_round_end(round_number, damage_tracker.totals, top_source, counter, learn_message, Upgrades.random_choices(3))


func _on_upgrade_chosen(upgrade_id: String) -> void:
	Upgrades.apply(upgrade_id, boss)
	boss.heal(boss.max_health * heal_between_rounds)
	boss.mana = boss.max_mana
	get_tree().paused = false
	start_round(round_number + 1)


func _on_boss_died(_unit: Unit) -> void:
	is_game_over = true
	# Rounds survived = heroes defeated (the current round was lost).
	var rounds_survived := round_number - 1
	print("Game over. Rounds survived: %d" % rounds_survived)
	await get_tree().create_timer(1.0).timeout
	get_tree().paused = true
	game_over_screen.show_game_over(rounds_survived, hero_counters)


func _clear_minions() -> void:
	for minion in get_tree().get_nodes_in_group("minions"):
		minion.queue_free()
