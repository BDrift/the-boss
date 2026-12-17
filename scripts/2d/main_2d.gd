extends Node2D
## THE 2D GAME MANAGER (root of scenes/2d/main_2d.tscn).
## Works exactly like scripts/main.gd (the 3D game manager): same three phases,
## same hero learning, upgrades, perks and game over. Only the world is 2D.
##
## Shared with the 3D version (change once, both versions change):
##   upgrade_list.gd, upgrades.gd, progression_list.gd, progress.gd,
##   hero_counters.gd, damage_tracker.gd, minion_data.gd, wave_manager.gd,
##   arena.gd (size, door, gates), the balance numbers in the 3D unit scenes,
##   and ALL the UI (HUD, planning screen, round screen, game over, pause menu).

enum Phase { PLANNING, HORDES, BOSS, ROUND_END, GAME_OVER }

signal round_started(round_number: int, hero: Hero2D)
signal phase_changed(phase: Phase)

const HERO_SCENE := preload("res://scenes/2d/hero_2d.tscn")

## Read from scenes/main.tscn (the 3D game) in _ready, so both use the same values.
var heal_between_rounds: float = 0.3
var mana_per_round: float = 45.0

var round_number: int = 0
var phase: Phase = Phase.PLANNING
var hero_counters: Dictionary = {}
var damage_tracker := DamageTracker.new()
var hero: Hero2D
var is_game_over: bool = false
var rerolls_left: int = 0
## True in the 2D game. The shared autotest uses it.
var is_2d := true

@onready var units: Node2D = $Units
@onready var boss: Boss2D = $Units/Boss
@onready var wave_manager: WaveManager = $WaveManager
@onready var landing_marker: Node2D = $LandingMarker
@onready var hud = $HUD
@onready var planning_screen = $PlanningScreen
@onready var round_screen = $RoundScreen
@onready var game_over_screen = $GameOverScreen
@onready var camera: Camera2D = $Camera2D

var _base_max_mana: float = 0.0


func _ready() -> void:
	_read_settings_from_3d()
	boss.died.connect(_on_boss_died)
	boss.landed.connect(_on_boss_landed)
	planning_screen.plan_confirmed.connect(_on_plan_confirmed)
	round_screen.upgrade_chosen.connect(_on_upgrade_chosen)
	_base_max_mana = boss.max_mana
	Progress.apply_perks(boss)
	rerolls_left = int(boss.bonus("rerolls"))
	hud.setup(self, boss)
	landing_marker.radius = boss.landing_radius * Arena2D.PX
	if "--autotest" in OS.get_cmdline_user_args():
		add_child(load("res://scripts/debug/autotest.gd").new())
	start_round(1)


## Uses the same mana_per_round and heal_between_rounds as the 3D game (scenes/main.tscn).
func _read_settings_from_3d() -> void:
	var script_3d: Script = load("res://scripts/main.gd")
	for prop in ["mana_per_round", "heal_between_rounds"]:
		var value = script_3d.get_property_default_value(prop)
		if value != null:
			set(prop, value)
	var state := (load("res://scenes/main.tscn") as PackedScene).get_state()
	for i in state.get_node_property_count(0):
		var prop := state.get_node_property_name(0, i)
		if prop in ["mana_per_round", "heal_between_rounds"]:
			set(prop, state.get_node_property_value(0, i))


func _set_phase(new_phase: Phase) -> void:
	phase = new_phase
	landing_marker.visible = phase == Phase.HORDES
	phase_changed.emit(phase)


# ---------------------------------------------------------------- 1. Planning

func start_round(number: int) -> void:
	round_number = number
	damage_tracker.reset()
	boss.leave_arena()
	boss.max_mana = _base_max_mana + mana_per_round * (number - 1) + boss.bonus("mana_budget")
	boss.mana = boss.max_mana

	hero = HERO_SCENE.instantiate()
	units.add_child(hero)
	hero.global_position = Arena2D.hero_door()
	hero.face_towards(Vector2.ZERO)
	hero.setup(round_number, hero_counters)
	camera.snap()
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
		jump_in(Vector2(0, 2) * Arena2D.PX)


func _process(_delta: float) -> void:
	if phase == Phase.HORDES and not boss.controlled_by_ai:
		landing_marker.global_position = boss.get_mouse_ground_point()


func _unhandled_input(event: InputEvent) -> void:
	if phase != Phase.HORDES or boss.controlled_by_ai:
		return
	if event.is_action_pressed("send_wave"):
		wave_manager.send_next_wave()
	elif event.is_action_pressed("attack"):
		jump_in(boss.get_mouse_ground_point())


# ---------------------------------------------------------------- 3. Boss fight

## "target" in pixels. (The autotest may pass a Vector3 in meters.)
func jump_in(target) -> void:
	if phase != Phase.HORDES:
		return
	if target is Vector3:
		target = Arena2D.to_2d(target)
	wave_manager.stop()
	_set_phase(Phase.BOSS)
	boss.jump_in(target)


func _on_boss_landed() -> void:
	if is_instance_valid(hero):
		print("Boss jumped in. Hero health left: %d / %d" % [hero.health, hero.max_health])


func _on_hero_damaged(amount: float, source: String) -> void:
	damage_tracker.record(amount, source)


# ---------------------------------------------------------------- Round end

func _on_hero_died(_unit: Unit2D) -> void:
	if is_game_over:
		return
	wave_manager.stop()
	_set_phase(Phase.ROUND_END)
	Engine.time_scale = Effects.base_time_scale * 0.3
	Effects2D.spawn_text(units, hero.global_position + Vector2(0, -3.0 * Arena2D.PX), "HERO SLAIN", Color(1, 0.3, 0.2), 90)
	await get_tree().create_timer(0.6, true, false, true).timeout
	Engine.time_scale = Effects.base_time_scale
	await get_tree().create_timer(1.0).timeout
	if is_game_over:
		return
	_clear_minions()

	var top_source := damage_tracker.get_top_source()
	var learn_message := ""
	var counter := ""
	if top_source != "":
		counter = HeroCounters.COUNTER_FOR_SOURCE[top_source]
		hero_counters[counter] = hero_counters.get(counter, 0) + 1
		learn_message = HeroCounters.learn_message(top_source, counter, hero_counters[counter])
	print("Round %d won. Damage to hero: %s -> learned %s" % [round_number, damage_tracker.totals, counter])

	get_tree().paused = true
	round_screen.show_round_end(round_number, damage_tracker.totals, top_source, counter, learn_message, roll_upgrades(), boss)


func roll_upgrades() -> Array:
	return Upgrades.random_choices(3 + int(boss.bonus("upgrade_choices")), boss)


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


func _on_boss_died(_unit: Unit2D) -> void:
	is_game_over = true
	_set_phase(Phase.GAME_OVER)
	var rounds_survived := round_number - 1
	print("Game over. Rounds survived: %d" % rounds_survived)
	var souls := Progress.finish_run(rounds_survived, hero_counters)
	await get_tree().create_timer(1.5).timeout
	get_tree().paused = true
	game_over_screen.show_game_over(rounds_survived, hero_counters, souls)


func _clear_minions() -> void:
	for minion in get_tree().get_nodes_in_group("minions"):
		minion.queue_free()
