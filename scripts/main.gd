extends Node3D
## THE GAME MANAGER (attached to the root of main.tscn).
## Every round has three phases:
##   1. PLANNING  - the game is paused. You spend mana on troops for 3 waves.
##   2. HORDES    - the waves attack the hero one at a time. You watch.
##                  Space = send the next wave early. Left click = jump in.
##   3. BOSS      - the boss jumps into the arena and you fight with WASD/mouse.
##                  Leftover mana can still summon troops with 1-4.
## Hero dies -> the hero "learns" (counter to your biggest damage source),
##              you pick 1 of 3 upgrades, the next round starts.
## Boss dies -> game over screen with the number of rounds survived.

enum Phase { PLANNING, HORDES, BOSS, ROUND_END, GAME_OVER }

## Sent when a round starts (the HUD listens to this).
signal round_started(round_number: int, hero: Hero)
## Sent whenever the phase changes (the HUD listens to this).
signal phase_changed(phase: Phase)

const HERO_SCENE := preload("res://scenes/hero.tscn")

## Fraction of the boss's max health restored between rounds.
@export var heal_between_rounds: float = 0.3
## Extra mana to spend for every round after the first.
@export var mana_per_round: float = 45.0

var round_number: int = 0
var phase: Phase = Phase.PLANNING
## Counters the hero has learned so far: counter name -> level.
var hero_counters: Dictionary = {}
var damage_tracker := DamageTracker.new()
var hero: Hero
var is_game_over: bool = false
## Rerolls of the upgrade cards left this run (perk "Fate Weaver").
var rerolls_left: int = 0

@onready var units: Node3D = $Units
@onready var boss: Boss = $Units/Boss
@onready var wave_manager: WaveManager = $WaveManager
@onready var landing_marker: Node3D = $LandingMarker
@onready var hud = $HUD
@onready var planning_screen = $PlanningScreen
@onready var round_screen = $RoundScreen
@onready var game_over_screen = $GameOverScreen

var _base_max_mana: float = 0.0
# Only used for the balance log in the output window.
var _boss_fight_start_time: int = 0
var _boss_health_at_landing: float = 0.0


func _ready() -> void:
	boss.died.connect(_on_boss_died)
	boss.landed.connect(_on_boss_landed)
	planning_screen.plan_confirmed.connect(_on_plan_confirmed)
	round_screen.upgrade_chosen.connect(_on_upgrade_chosen)
	_base_max_mana = boss.max_mana
	# Permanent perks bought at the Dark Altar (see progression_list.gd).
	Progress.apply_perks(boss)
	rerolls_left = int(boss.bonus("rerolls"))
	hud.setup(self, boss)
	# The automatic test only runs when the game is started with extra
	# command line arguments. Pressing F5 in Godot never starts it.
	if "--autotest" in OS.get_cmdline_user_args():
		add_child(load("res://scripts/debug/autotest.gd").new())
	start_round(1)


func _set_phase(new_phase: Phase) -> void:
	phase = new_phase
	landing_marker.visible = phase == Phase.HORDES
	phase_changed.emit(phase)


# ---------------------------------------------------------------- 1. Planning

func start_round(number: int) -> void:
	round_number = number
	damage_tracker.reset()
	boss.leave_arena()
	# The mana budget grows every round. Upgrades ("War Chest") add to it.
	boss.max_mana = _base_max_mana + mana_per_round * (number - 1) + boss.bonus("mana_budget")
	boss.mana = boss.max_mana

	hero = HERO_SCENE.instantiate()
	units.add_child(hero)
	hero.global_position = Arena.HERO_DOOR
	hero.face_towards(Vector3.ZERO)
	hero.setup(round_number, hero_counters)
	$Camera3D.snap()
	hero.damaged.connect(_on_hero_damaged)
	hero.died.connect(_on_hero_died)
	round_started.emit(round_number, hero)
	print("Round %d: hero has %d health, %.1f damage, counters %s" % [
		round_number, hero.max_health, hero.damage, hero_counters])

	_set_phase(Phase.PLANNING)
	get_tree().paused = true
	planning_screen.open(round_number, hero, boss)


# ---------------------------------------------------------------- 2. Hordes

func _on_plan_confirmed(waves: Array) -> void:
	get_tree().paused = false
	var troop_count := 0
	for wave in waves:
		for troop_type in wave:
			troop_count += wave[troop_type] * boss.get_pack_size(troop_type)
	print("Waves planned: %s = %d troops (mana left %d)" % [waves, troop_count, boss.mana])
	_set_phase(Phase.HORDES)
	hero.active = true
	wave_manager.start(waves, boss)
	if not wave_manager.has_more_waves():
		# No troops bought: the boss jumps straight in.
		jump_in(Vector3(0, 0, 2))


func _process(_delta: float) -> void:
	if phase == Phase.HORDES:
		landing_marker.global_position = boss.get_mouse_ground_point() if not boss.controlled_by_ai else landing_marker.global_position


func _unhandled_input(event: InputEvent) -> void:
	if phase != Phase.HORDES or boss.controlled_by_ai:
		return
	if event.is_action_pressed("send_wave"):
		wave_manager.send_next_wave()
	elif event.is_action_pressed("attack"):
		jump_in(boss.get_mouse_ground_point())


# ---------------------------------------------------------------- 3. Boss fight

func jump_in(target: Vector3) -> void:
	if phase != Phase.HORDES:
		return
	# Waves that were not sent yet are cancelled (their mana is lost).
	wave_manager.stop()
	_set_phase(Phase.BOSS)
	boss.jump_in(target)


func _on_boss_landed() -> void:
	_boss_fight_start_time = Time.get_ticks_msec()
	_boss_health_at_landing = boss.health
	print("Boss jumped in. Hero health left: %d / %d" % [hero.health, hero.max_health] if is_instance_valid(hero) else "")


func _on_hero_damaged(amount: float, source: String) -> void:
	damage_tracker.record(amount, source)


# ---------------------------------------------------------------- Round end

func _on_hero_died(_unit: Unit) -> void:
	if is_game_over:
		return
	wave_manager.stop()
	_set_phase(Phase.ROUND_END)
	# Slow motion on the killing blow, then let the death animation play.
	Engine.time_scale = Effects.base_time_scale * 0.3
	Effects.spawn_text(units, hero.global_position + Vector3(0, 3, 0), "HERO SLAIN", Color(1, 0.3, 0.2), 90)
	await get_tree().create_timer(0.6, true, false, true).timeout
	Engine.time_scale = Effects.base_time_scale
	await get_tree().create_timer(1.0).timeout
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
	if _boss_fight_start_time > 0:
		print("  Boss fight: %.1f s (game time), boss lost %d health" % [
			(Time.get_ticks_msec() - _boss_fight_start_time) / 1000.0 * Engine.time_scale, _boss_health_at_landing - boss.health])
	_boss_fight_start_time = 0

	get_tree().paused = true
	round_screen.show_round_end(round_number, damage_tracker.totals, top_source, counter, learn_message, roll_upgrades(), boss)


## The upgrade cards to choose from (3, or more with the "Wide Choice" perk).
func roll_upgrades() -> Array:
	return Upgrades.random_choices(3 + int(boss.bonus("upgrade_choices")), boss)


## Called by the round screen's Reroll button.
func reroll_upgrades() -> Array:
	if rerolls_left <= 0:
		return []
	rerolls_left -= 1
	return roll_upgrades()


func _on_upgrade_chosen(upgrade_id: String) -> void:
	Upgrades.apply(upgrade_id, boss)
	boss.heal(boss.max_health * (heal_between_rounds + boss.bonus("round_heal") / 100.0))
	get_tree().paused = false
	start_round(round_number + 1)


func _on_boss_died(_unit: Unit) -> void:
	is_game_over = true
	_set_phase(Phase.GAME_OVER)
	# Rounds survived = heroes defeated (the current round was lost).
	var rounds_survived := round_number - 1
	print("Game over. Rounds survived: %d" % rounds_survived)
	var souls := Progress.finish_run(rounds_survived, hero_counters)
	await get_tree().create_timer(1.5).timeout
	get_tree().paused = true
	game_over_screen.show_game_over(rounds_survived, hero_counters, souls)


func _clear_minions() -> void:
	for minion in get_tree().get_nodes_in_group("minions"):
		minion.queue_free()
