class_name Boss2D
extends Unit2D
## The 2D version of boss.gd (the player). Same controls, same upgrades:
## WASD move, mouse aim, left click slam, 1-4 summon, Q/E spells.
## The base numbers are copied from scenes/boss.tscn (the 3D boss), and the
## upgrades come from the shared scripts/upgrade_list.gd.

signal mana_changed(current: float, maximum: float)
signal slam_started(center: Vector2, radius: float)
signal landed

@export_group("Movement")
@export var move_speed: float = 4.0
@export_group("Ground slam")
@export var slam_damage: float = 40.0
@export var slam_radius: float = 3.3
@export var slam_reach: float = 2.2
@export var slam_cooldown: float = 1.6
@export var slam_windup: float = 0.35
@export_group("Jump in")
@export var landing_damage: float = 50.0
@export var landing_radius: float = 4.0
@export_group("Mana")
@export var max_mana: float = 150.0
@export var mana_regen: float = 4.0
@export_group("Spells")
@export var fire_rain_damage_per_second: float = 30.0
@export var fire_rain_radius: float = 2.8
@export var fire_rain_duration: float = 3.0
@export var fire_rain_cooldown: float = 12.0
@export var fear_roar_range: float = 9.0
@export var fear_roar_duration: float = 2.0
@export var fear_roar_cooldown: float = 15.0

var upgrade_levels: Dictionary = {}
var bonuses: Dictionary = {}
var base_max_health: float = 0.0
var mana: float = 0.0
var in_arena: bool = false
## Where the mouse points (pixels).
var aim_point: Vector2 = Vector2.ZERO
var controlled_by_ai: bool = false
var ai_move_input: Vector2 = Vector2.ZERO

var spell_cooldowns: Dictionary = {"fire_rain": 0.0, "fear_roar": 0.0}
var _slam_cooldown_left: float = 0.0
var _stun_left: float = 0.0
var _is_slamming: bool = false
var _second_wind_used: bool = false

@onready var _units_parent: Node = get_parent()


func _ready() -> void:
	if stats_scene == "":
		stats_scene = "res://scenes/boss.tscn"
	super()
	add_to_group("boss")
	damage_number_color = Color(1, 0.6, 0.2)
	base_max_health = max_health
	mana = max_mana
	leave_arena()


# ---------------------------------------------------------------- Upgrades (same as boss.gd)

func bonus(stat: String) -> float:
	return bonuses.get(stat, 0.0)


func mult(stat: String) -> float:
	return 1.0 + bonus(stat) / 100.0


func upgrade_level(upgrade_id: String) -> int:
	return upgrade_levels.get(upgrade_id, 0)


func has_spell(spell: String) -> bool:
	return bonus("spell_" + spell) > 0.0


func add_upgrade(upgrade: Dictionary) -> void:
	upgrade_levels[upgrade["id"]] = upgrade_level(upgrade["id"]) + 1
	for stat in String(upgrade["stat"]).split(","):
		bonuses[stat.strip_edges()] = bonus(stat.strip_edges()) + float(upgrade["value"])
	var new_max := base_max_health * mult("boss_health")
	var gained := new_max - max_health
	max_health = new_max
	heal(gained)


func get_slam_damage() -> float: return slam_damage * mult("slam_damage")
func get_slam_radius() -> float: return slam_radius * mult("slam_radius")
func get_slam_cooldown() -> float: return slam_cooldown * maxf(1.0 - bonus("slam_cooldown") / 100.0, 0.3)
func get_move_speed() -> float: return move_speed * mult("boss_speed")


# ---------------------------------------------------------------- Every frame

func _physics_process(delta: float) -> void:
	if is_dead or not in_arena:
		return
	update_status_effects(delta)
	if mana < max_mana:
		mana = minf(mana + mana_regen * mult("mana_regen") * delta, max_mana)
		mana_changed.emit(mana, max_mana)
	_slam_cooldown_left = maxf(_slam_cooldown_left - delta, 0.0)
	for spell in spell_cooldowns:
		spell_cooldowns[spell] = maxf(spell_cooldowns[spell] - delta, 0.0)

	if _stun_left > 0.0:
		_stun_left -= delta
		velocity = Vector2.ZERO
		return

	if not controlled_by_ai:
		aim_point = get_mouse_ground_point()
	face_towards(aim_point)

	var input := ai_move_input
	if not controlled_by_ai:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var speed := get_move_speed()
	if _is_slamming:
		speed *= 0.3
	velocity = input * speed * Arena2D.PX
	move_and_slide()
	global_position = Arena2D.clamp_position(global_position, body_radius)


func _unhandled_input(event: InputEvent) -> void:
	if is_dead or controlled_by_ai or not in_arena:
		return
	if event.is_action_pressed("attack"):
		try_slam()
	elif event.is_action_pressed("spell_1"):
		try_fire_rain()
	elif event.is_action_pressed("spell_2"):
		try_fear_roar()
	for i in MinionData.ORDER.size():
		if event.is_action_pressed("summon_%d" % (i + 1)):
			try_summon(MinionData.ORDER[i])


# ---------------------------------------------------------------- Entering / leaving

func leave_arena() -> void:
	in_arena = false
	visible = false
	collision_layer = 0
	velocity = Vector2.ZERO
	_second_wind_used = false
	for spell in spell_cooldowns:
		spell_cooldowns[spell] = 0.0


## The boss drops from the sky and lands at "target" (pixels) with a big slam.
func jump_in(target: Vector2) -> void:
	target = Arena2D.clamp_position(target, body_radius)
	global_position = target
	aim_point = target + Vector2(0, -Arena2D.PX)
	visible = true
	Effects2D.spawn_ring(_units_parent, target, landing_radius, Color(1, 0.2, 0.05, 0.35), 0.7)
	if model:
		model.position = Vector2(0, -16.0 * Arena2D.PX)
		var tween := model.create_tween()
		tween.tween_property(model, "position", Vector2.ZERO, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(0.7, false).timeout
	in_arena = true
	collision_layer = 2
	collision_mask = 4
	_slam_cooldown_left = 0.5
	Effects2D.spawn_ring(_units_parent, target, landing_radius, Color(1, 0.45, 0.1, 0.5), 0.5)
	Effects2D.spawn_text(_units_parent, target + Vector2(0, -3.5 * Arena2D.PX), "THE BOSS ARRIVES", Color(1, 0.4, 0.2), 80)
	Effects2D.shake_camera(get_viewport(), 0.5, 0.6)
	Effects2D.spawn_sparks(_units_parent, target, Color(1.0, 0.4, 0.1), 70, 10.0, 0.18)
	Effects.hit_stop(get_tree(), 0.08)
	if model:
		model.scale = Vector2(1.25, 0.7)
		model.create_tween().tween_property(model, "scale", Vector2.ONE, 0.3)
	_damage_heroes_in_circle(target, landing_radius, landing_damage * mult("landing_damage"))
	landed.emit()


# ---------------------------------------------------------------- Ground slam

func can_slam() -> bool:
	return _slam_cooldown_left <= 0.0 and not _is_slamming and _stun_left <= 0.0 and not is_dead and in_arena


func get_slam_cooldown_ratio() -> float:
	return _slam_cooldown_left / get_slam_cooldown()


func get_slam_center() -> Vector2:
	return global_position + facing * slam_reach * Arena2D.PX


func try_slam() -> void:
	if not can_slam():
		return
	_is_slamming = true
	_slam_cooldown_left = get_slam_cooldown()
	var radius := get_slam_radius()
	var center := get_slam_center()
	slam_started.emit(center, radius)
	Effects2D.spawn_ring(_units_parent, center, radius, Color(1, 0.3, 0.1, 0.25), slam_windup)
	play_attack_animation(slam_windup)
	await get_tree().create_timer(slam_windup, false).timeout
	_is_slamming = false
	if is_dead:
		return
	center = get_slam_center()
	Effects2D.spawn_ring(_units_parent, center, radius, Color(1, 0.5, 0.1, 0.8), 0.35)
	Effects2D.shake_camera(get_viewport(), 0.18, 0.2)
	Effects2D.spawn_sparks(_units_parent, center, Color(1.0, 0.5, 0.15), 28, 7.0, 0.14)
	var damage := get_slam_damage()
	var hits := _damage_heroes_in_circle(center, radius, damage)
	if hits > 0:
		Effects.hit_stop(get_tree(), 0.05)
		if bonus("slam_lifesteal") > 0.0:
			heal(damage * hits * bonus("slam_lifesteal") / 100.0)


## "center" in pixels, "radius" in meters.
func _damage_heroes_in_circle(center: Vector2, radius: float, amount: float) -> int:
	var hits := 0
	for hero in get_tree().get_nodes_in_group("hero"):
		var unit := hero as Unit2D
		if unit.is_dead:
			continue
		if Arena2D.meters(unit.global_position, center) <= radius + unit.body_radius:
			unit.take_damage(amount, "boss")
			var away := unit.global_position - center
			unit.apply_knockback(away.normalized() * 10.0 if away.length() > 5.0 else Vector2.DOWN * 10.0)
			hits += 1
	return hits


func stun(duration: float) -> void:
	_stun_left = maxf(_stun_left, duration)
	Effects2D.spawn_text(_units_parent, global_position + Vector2(0, -3.5 * Arena2D.PX), "STUNNED", Color(1, 1, 0.4))


# ---------------------------------------------------------------- Spells

func get_spell_cooldown_ratio(spell: String) -> float:
	var total := fire_rain_cooldown if spell == "fire_rain" else fear_roar_cooldown
	return spell_cooldowns[spell] / total


func try_fire_rain() -> void:
	if not has_spell("fire_rain") or spell_cooldowns["fire_rain"] > 0.0 or not in_arena or is_dead:
		return
	spell_cooldowns["fire_rain"] = fire_rain_cooldown
	var center := aim_point
	var dps := fire_rain_damage_per_second * mult("fire_rain_power")
	Effects2D.spawn_text(_units_parent, global_position + Vector2(0, -4.0 * Arena2D.PX), "FIRE RAIN", Color(1, 0.5, 0.1), 64)
	var ticks := int(fire_rain_duration / 0.25)
	for i in ticks:
		Effects2D.spawn_ring(_units_parent, center, fire_rain_radius, Color(1, 0.3, 0.05, 0.18), 0.25)
		for k in 2:
			var offset := Vector2.from_angle(randf() * TAU) * randf() * fire_rain_radius * Arena2D.PX
			Effects2D.spawn_fireball(_units_parent, center + offset)
		for hero in get_tree().get_nodes_in_group("hero"):
			var unit := hero as Unit2D
			if not unit.is_dead and Arena2D.meters(unit.global_position, center) <= fire_rain_radius + unit.body_radius:
				unit.take_damage(dps * 0.25, "boss")
		await get_tree().create_timer(0.25, false).timeout
		if is_dead or not in_arena:
			return


func try_fear_roar() -> void:
	if not has_spell("fear_roar") or spell_cooldowns["fear_roar"] > 0.0 or not in_arena or is_dead:
		return
	spell_cooldowns["fear_roar"] = fear_roar_cooldown
	Effects2D.spawn_ring(_units_parent, global_position, fear_roar_range, Color(0.6, 0.2, 1.0, 0.35), 0.6)
	Effects2D.spawn_text(_units_parent, global_position + Vector2(0, -4.0 * Arena2D.PX), "ROAAAR!", Color(0.8, 0.5, 1.0), 80)
	Effects2D.shake_camera(get_viewport(), 0.3, 0.5)
	for hero in get_tree().get_nodes_in_group("hero"):
		var h := hero as Hero2D
		if h and not h.is_dead and Arena2D.meters(global_position, h.global_position) <= fear_roar_range:
			h.fear(global_position, fear_roar_duration + bonus("fear_duration"))


# ---------------------------------------------------------------- Troops

func get_minion_cost(minion_type: String) -> float:
	var discount := (bonus("troop_cost") + bonus(minion_type + "_cost")) / 100.0
	return roundf(MinionData.INFO[minion_type]["cost"] * maxf(1.0 - discount, 0.3))


func get_pack_size(minion_type: String) -> int:
	return MinionData.INFO[minion_type]["count"] + int(bonus(minion_type + "_count"))


func try_summon(minion_type: String) -> bool:
	if is_dead or not in_arena or not MinionData.INFO.has(minion_type):
		return false
	var cost := get_minion_cost(minion_type)
	if mana < cost:
		return false
	mana -= cost
	mana_changed.emit(mana, max_mana)
	var forward := aim_point - global_position
	forward = forward.normalized() if forward.length() > 5.0 else Vector2.UP
	spawn_troops(minion_type, global_position + forward * (body_radius + 1.2) * Arena2D.PX)
	return true


## Puts one pack of troops around "center". The shared wave_manager.gd passes
## a 3D position in meters (Vector3), the boss passes pixels (Vector2).
func spawn_troops(minion_type: String, center) -> Array:
	if center is Vector3:
		center = Arena2D.to_2d(center)
	var info: Dictionary = MinionData.INFO[minion_type]
	var scene: PackedScene = load("res://scenes/2d/minions/%s.tscn" % minion_type)
	var spawned: Array = []
	var count := get_pack_size(minion_type)
	var spread := (0.8 + 0.35 * sqrt(float(count))) * Arena2D.PX
	for i in count:
		var minion: Minion2D = scene.instantiate()
		var offset := Vector2(randf_range(-spread, spread), randf_range(-spread, spread))
		_units_parent.add_child(minion)
		minion.global_position = Arena2D.clamp_position(center + offset)
		minion.apply_boss_bonuses(self)
		minion.died.connect(_on_troop_died)
		Effects2D.spawn_ring(_units_parent, minion.global_position, 0.7, info["color"] * Color(1, 1, 1, 0.6), 0.4)
		spawned.append(minion)
	return spawned


func _on_troop_died(_unit: Unit2D) -> void:
	if bonus("mana_per_death") > 0.0:
		mana = minf(mana + bonus("mana_per_death"), max_mana)
		mana_changed.emit(mana, max_mana)


func take_damage(amount: float, source: String, is_poison: bool = false) -> void:
	super(amount, source, is_poison)
	if not is_dead and not _second_wind_used and bonus("second_wind") > 0.0 and health < max_health * 0.25:
		_second_wind_used = true
		heal(max_health * bonus("second_wind") / 100.0)
		Effects2D.spawn_text(_units_parent, global_position + Vector2(0, -4.0 * Arena2D.PX), "SECOND WIND", Color(0.4, 1, 0.5), 72)


## The point under the mouse, in world pixels.
func get_mouse_ground_point() -> Vector2:
	return get_global_mouse_position()


func _on_death() -> void:
	collision_layer = 0
	if model:
		model.create_tween().tween_property(model, "rotation", -PI / 2.0, 0.6)
