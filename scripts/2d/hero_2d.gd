class_name Hero2D
extends Unit2D
## The 2D version of hero.gd: the hero AI. Same targeting, cleave, dodging,
## scaling per round and counters. The numbers are copied from scenes/hero.tscn
## (the 3D hero), and the counter rules come from the shared hero_counters.gd.

@export_group("Base stats (round 1)")
@export var base_health: float = 650.0
@export var base_damage: float = 16.0
@export var move_speed: float = 5.5
@export var attack_range: float = 0.9
@export var attack_cooldown: float = 0.6
@export_group("Cleave")
@export var cleave_half_angle: float = 75.0
@export var cleave_reach: float = 1.6
@export var cleave_damage_fraction: float = 0.75
@export_group("Scaling per round")
@export var health_per_round: float = 130.0
@export var damage_per_round: float = 2.5
@export_group("Dodging")
@export var dodge_speed: float = 13.0
@export var dodge_duration: float = 0.25
@export var dodge_cooldown: float = 2.0

var counters: Dictionary = {}
var damage: float = 11.0
var dodge_chance: float = 0.3
var round_number: int = 1
var active: bool = false

var _attack_cooldown_left: float = 0.0
var _dodge_cooldown_left: float = 0.0
var _dodge_time_left: float = 0.0
var _dodge_dir: Vector2 = Vector2.ZERO
var _spin_cooldown_left: float = 1.0
var _bow_cooldown_left: float = 0.5
var _time: float = 0.0
var _fear_time_left: float = 0.0
var _fear_from: Vector2 = Vector2.ZERO


func _ready() -> void:
	if stats_scene == "":
		stats_scene = "res://scenes/hero.tscn"
	super()
	add_to_group("hero")
	damage_number_color = Color(1, 0.35, 0.3)
	collision_layer = 4
	collision_mask = 2


func setup(round_num: int, learned_counters: Dictionary) -> void:
	round_number = round_num
	max_health = base_health + health_per_round * (round_num - 1)
	health = max_health
	damage = base_damage + damage_per_round * (round_num - 1)
	dodge_chance = minf(0.3 + 0.04 * (round_num - 1), 0.6)
	counters = learned_counters.duplicate()
	if model and model.has_method("set_gear"):
		model.set_gear(counters)
	var boss := _get_boss()
	if boss:
		boss.slam_started.connect(_on_boss_slam_started)
	health_changed.emit(health, max_health)


func has_counter(counter: String) -> bool:
	return counters.get(counter, 0) > 0


func counter_level(counter: String) -> int:
	return counters.get(counter, 0)


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_time += delta
	update_status_effects(delta)
	if not active:
		return
	_attack_cooldown_left = maxf(_attack_cooldown_left - delta, 0.0)
	_dodge_cooldown_left = maxf(_dodge_cooldown_left - delta, 0.0)
	_spin_cooldown_left = maxf(_spin_cooldown_left - delta, 0.0)
	_bow_cooldown_left = maxf(_bow_cooldown_left - delta, 0.0)
	var speed_mult := 1.0 - slow_amount
	var px := Arena2D.PX

	if _fear_time_left > 0.0:
		_fear_time_left -= delta
		var away := (global_position - _fear_from).normalized()
		velocity = away * move_speed * speed_mult * px
		face_towards(global_position + away * px)
		move_and_slide()
		global_position = Arena2D.clamp_position(global_position, body_radius)
		return

	if _dodge_time_left > 0.0:
		_dodge_time_left -= delta
		velocity = _dodge_dir * dodge_speed * px
		move_and_slide()
		global_position = Arena2D.clamp_position(global_position, body_radius)
		return

	if has_counter("bow"):
		_try_shoot_bow()
	if has_counter("holy_sword"):
		_try_spin_attack()

	var target := _choose_target()
	var desired := Vector2.ZERO
	if target:
		face_towards(target.global_position)
		var to_target := target.global_position - global_position
		if edge_distance_to(target) > attack_range:
			desired = to_target.normalized() * move_speed * speed_mult * px
		else:
			if _attack_cooldown_left <= 0.0:
				_melee_attack(target)
			var side := to_target.orthogonal().normalized()
			desired = side * sin(_time * 2.0) * move_speed * 0.35 * px
	else:
		var middle := Vector2(0, -2) * px
		var to_middle := middle - global_position
		if to_middle.length() > px:
			face_towards(middle)
			desired = to_middle.normalized() * move_speed * 0.4 * px

	velocity = desired + consume_knockback(delta)
	move_and_slide()
	global_position = Arena2D.clamp_position(global_position, body_radius)


func _choose_target() -> Unit2D:
	var nearest: Unit2D = null
	var nearest_dist := 3.0
	var brute: Unit2D = null
	for node in get_tree().get_nodes_in_group("minions"):
		var minion := node as Minion2D
		if minion.is_dead:
			continue
		if minion.is_flying and not has_counter("bow") and edge_distance_to(minion) > 1.0:
			continue
		var dist := edge_distance_to(minion)
		if minion.is_large and dist < 3.5:
			brute = minion
		if dist < nearest_dist:
			nearest = minion
			nearest_dist = dist
	if brute:
		return brute
	if nearest:
		return nearest
	var boss := _get_boss()
	if boss and not boss.is_dead and boss.in_arena:
		return boss
	return null


func _melee_attack(target: Unit2D) -> void:
	_attack_cooldown_left = attack_cooldown
	target.take_damage(_sword_damage_against(target), "hero")
	play_attack_animation(0.12)
	Effects2D.spawn_sparks(get_parent(), target.global_position + Vector2(0, -0.8 * Arena2D.PX), Color(1.0, 0.85, 0.5))
	var dir := (target.global_position - global_position).normalized()
	var max_cos := cos(deg_to_rad(cleave_half_angle))
	for node in get_tree().get_nodes_in_group("minions") + get_tree().get_nodes_in_group("boss"):
		var unit := node as Unit2D
		if unit == target or unit.is_dead or edge_distance_to(unit) > cleave_reach:
			continue
		if unit is Boss2D and not (unit as Boss2D).in_arena:
			continue
		var to_unit := unit.global_position - global_position
		if to_unit.length() > 0.5 and dir.dot(to_unit.normalized()) < max_cos:
			continue
		unit.take_damage(_sword_damage_against(unit) * cleave_damage_fraction, "hero")


func _sword_damage_against(target: Unit2D) -> float:
	var dmg := damage
	if target.is_large and target is Minion2D and has_counter("hammer"):
		dmg *= 1.5 + 0.5 * counter_level("hammer")
	if target.is_flying and not has_counter("bow"):
		dmg *= 0.5
	return dmg


func _try_spin_attack() -> void:
	if _spin_cooldown_left > 0.0:
		return
	var level := counter_level("holy_sword")
	var radius := 3.0 + 0.3 * (level - 1)
	var victims: Array[Unit2D] = []
	for node in get_tree().get_nodes_in_group("minions") + get_tree().get_nodes_in_group("boss"):
		var unit := node as Unit2D
		if unit is Boss2D and not (unit as Boss2D).in_arena:
			continue
		if not unit.is_dead and edge_distance_to(unit) < radius - body_radius:
			victims.append(unit)
	var boss_close := victims.any(func(u): return u is Boss2D)
	if victims.size() < 2 and not boss_close:
		return
	_spin_cooldown_left = 4.0 / (1.0 + 0.25 * (level - 1))
	for unit in victims:
		unit.take_damage(damage * (0.8 + 0.3 * (level - 1)), "hero")
		if unit is Minion2D and not unit.is_large:
			unit.apply_knockback((unit.global_position - global_position).normalized() * 9.0)
	Effects2D.spawn_ring(get_parent(), global_position, radius, Color(1, 0.95, 0.4, 0.6), 0.35)
	Effects2D.spawn_text(get_parent(), global_position + Vector2(0, -2.5 * Arena2D.PX), "SPIN!", Color(1, 0.95, 0.5), 48)
	if model:
		model.create_tween().tween_property(model, "rotation", TAU, 0.3).from(0.0)


func _try_shoot_bow() -> void:
	if _bow_cooldown_left > 0.0:
		return
	var level := counter_level("bow")
	var best: Unit2D = null
	var best_dist := 11.0
	for node in get_tree().get_nodes_in_group("minions"):
		var minion := node as Minion2D
		if minion.is_dead or not minion.is_flying:
			continue
		var dist := Arena2D.meters(global_position, minion.global_position)
		if dist < best_dist:
			best = minion
			best_dist = dist
	if best == null:
		return
	_bow_cooldown_left = 1.2 / (1.0 + 0.3 * (level - 1))
	Arrow2D.shoot(get_parent(), global_position + Vector2(0, -1.0 * Arena2D.PX), best, damage * (1.3 + 0.4 * (level - 1)))


func _modify_incoming_damage(amount: float, source: String, is_poison: bool) -> float:
	if is_poison and has_counter("antidote"):
		amount *= 0.25 / counter_level("antidote")
	if source == "boss" and has_counter("shield"):
		var level := counter_level("shield")
		var parry_chance := minf(0.2 + 0.08 * (level - 1), 0.5)
		if randf() < parry_chance:
			Effects2D.spawn_text(get_parent(), global_position + Vector2(0, -2.5 * Arena2D.PX), "PARRY!", Color(0.5, 0.7, 1.0))
			var boss := _get_boss()
			if boss:
				boss.stun(0.8)
			return 0.0
		amount *= maxf(0.8 - 0.1 * (level - 1), 0.5)
	return amount


func fear(from: Vector2, duration: float) -> void:
	_fear_from = from
	_fear_time_left = duration
	_dodge_time_left = 0.0
	Effects2D.spawn_text(get_parent(), global_position + Vector2(0, -2.5 * Arena2D.PX), "FEAR!", Color(0.8, 0.5, 1.0), 56)


func _on_boss_slam_started(center: Vector2, radius: float) -> void:
	if is_dead or _dodge_cooldown_left > 0.0:
		return
	var away := global_position - center
	if away.length() / Arena2D.PX > radius + body_radius + 0.3:
		return
	if randf() > dodge_chance:
		return
	if away.length() < 5.0:
		away = Vector2(randf_range(-1, 1), randf_range(-1, 1))
	_dodge_dir = away.normalized()
	_dodge_time_left = dodge_duration
	_dodge_cooldown_left = dodge_cooldown
	Effects2D.spawn_text(get_parent(), global_position + Vector2(0, -2.3 * Arena2D.PX), "dodge", Color(0.8, 0.9, 1.0), 40)


func _get_boss() -> Boss2D:
	return get_tree().get_first_node_in_group("boss") as Boss2D


func _on_death() -> void:
	collision_layer = 0
	collision_mask = 0
	var tween := create_tween()
	if model:
		tween.tween_property(model, "rotation", PI / 2.0, 0.5)
	tween.tween_interval(0.8)
	tween.tween_property(self, "scale", Vector2(0.01, 0.01), 0.3)
	tween.tween_callback(queue_free)
