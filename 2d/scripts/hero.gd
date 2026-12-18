class_name Hero
extends Unit
## The hero: an AI that comes in through the door to kill the boss.
## - Walks towards the boss, but first fights troops that get in his way
##   (brutes "taunt" him, so he hits those first).
## - His sword hits everything in a wide arc in front of him (cleave).
## - Sometimes dodges out of the boss's ground slam.
## - Gets stronger every round (see setup()).
## - Uses the counters he has learned (see hero_counters.gd for the list).
## Distances and speeds are in meters.

@export_group("Base stats (round 1)")
@export var base_health: float = 3000.0
@export var base_damage: float = 16.0
@export var move_speed: float = 5.5
@export var attack_range: float = 0.9
@export var attack_cooldown: float = 0.6
@export_group("Cleave")
@export var cleave_half_angle: float = 75.0
@export var cleave_reach: float = 1.6
@export var cleave_damage_fraction: float = 0.75
## The hero mows down the horde: his hits do this many times more damage to demons (not to the boss).
@export var damage_vs_troops: float = 2.5
@export_group("Scaling per round")
@export var health_per_round: float = 800.0
@export var damage_per_round: float = 2.5
@export_group("Dodging")
@export var dodge_speed: float = 13.0
@export var dodge_duration: float = 0.25
@export var dodge_cooldown: float = 2.0

var counters: Dictionary = {}
## The hero's class: knight, ranger, cleric or berserker (see champion_list.gd).
var hero_class: String = "knight"
## Counters he is born with (Ranger: bow). They don't take a slot.
var innate: Dictionary = {}
var _special_left: float = 3.0
var _lunge_left: float = 0.0
var _lunge_dir: Vector2 = Vector2.ZERO
var _lunge_hit: Array = []
## Champion traits (see champion_list.gd).
var traits: Array = []
var regen_per_second: float = 0.0
## Juggernaut: no stagger, no knockback.
var unstoppable: bool = false

## How much tougher (health and damage) each "veteran" level makes the hero.
const VETERAN_BONUS := 0.08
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
var _stagger_left: float = 0.0


func _ready() -> void:
	super()
	add_to_group("hero")
	damage_number_color = Color(1, 0.35, 0.3)
	collision_layer = 4
	collision_mask = 2


## "veteran" = how many times the hero only got tougher (no clear counter).
## "traits" = champion traits (see champion_list.gd).
func setup(round_num: int, learned_counters: Dictionary, veteran: int = 0, hero_traits: Array = []) -> void:
	round_number = round_num
	traits = hero_traits.duplicate()
	var health_mult := 1.0 + VETERAN_BONUS * veteran
	var damage_mult := 1.0 + VETERAN_BONUS * veteran
	for t in traits:
		var info: Dictionary = ChampionList.TRAITS[t]
		health_mult += info.get("health", 0.0)
		damage_mult += info.get("damage", 0.0)
		move_speed *= 1.0 + info.get("speed", 0.0)
		attack_cooldown /= 1.0 + info.get("attack_speed", 0.0)
		cleave_half_angle = minf(cleave_half_angle * (1.0 + info.get("cleave", 0.0)), 170.0)
		cleave_reach *= 1.0 + info.get("cleave", 0.0) * 0.5
		regen_per_second += info.get("regen", 0.0)
		unstoppable = unstoppable or info.get("unstoppable", false)
	var class_info: Dictionary = ChampionList.CLASSES.get(hero_class, {})
	health_mult += class_info.get("health", 0.0)
	move_speed *= 1.0 + class_info.get("speed", 0.0)
	innate = class_info.get("innate", {})
	if round_num >= ChampionList.FINAL_ROUND:
		health_mult += ChampionList.FINAL_HERO_HEALTH
	max_health = (base_health + health_per_round * (round_num - 1)) * health_mult
	health = max_health
	damage = (base_damage + damage_per_round * (round_num - 1)) * damage_mult
	dodge_chance = minf(0.3 + 0.03 * (round_num - 1), 0.55)
	for t in traits:
		dodge_chance = minf(dodge_chance + ChampionList.TRAITS[t].get("dodge", 0.0), 0.7)
	counters = learned_counters.duplicate()
	if model and model.has_method("set_gear"):
		var gear := innate.duplicate()
		gear.merge(counters, true)
		model.set_gear(gear)
	if not traits.is_empty():
		scale = Vector2.ONE * (1.35 if round_num >= ChampionList.FINAL_ROUND else 1.2)
		modulate = Color(1.15, 1.05, 0.8)
	var boss := _get_boss()
	if boss:
		boss.slam_started.connect(_on_boss_slam_started)
	health_changed.emit(health, max_health)


func has_counter(counter: String) -> bool:
	return counters.get(counter, 0) > 0 or innate.has(counter)


func counter_level(counter: String) -> int:
	return maxi(counters.get(counter, 0), innate.get(counter, 0))


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_time += delta
	if regen_per_second > 0.0 and active:
		heal(max_health * regen_per_second * delta)
	update_status_effects(delta)
	if not active:
		return
	_attack_cooldown_left = maxf(_attack_cooldown_left - delta, 0.0)
	_dodge_cooldown_left = maxf(_dodge_cooldown_left - delta, 0.0)
	_spin_cooldown_left = maxf(_spin_cooldown_left - delta, 0.0)
	_bow_cooldown_left = maxf(_bow_cooldown_left - delta, 0.0)
	var speed_mult := 1.0 - slow_amount
	var px := Arena.PX

	if _fear_time_left > 0.0:
		_fear_time_left -= delta
		var away := (global_position - _fear_from).normalized()
		velocity = away * move_speed * speed_mult * px
		face_towards(global_position + away * px)
		move_and_slide()
		global_position = Arena.clamp_position(global_position, body_radius)
		return

	if _dodge_time_left > 0.0:
		_dodge_time_left -= delta
		velocity = _dodge_dir * dodge_speed * px
		move_and_slide()
		global_position = Arena.clamp_position(global_position, body_radius)
		return

	if _lunge_left > 0.0:
		_update_lunge(delta)
		return

	# Staggered (a brute hit him hard): he is pushed back and can't attack for a moment.
	if _stagger_left > 0.0:
		_stagger_left -= delta
		velocity = consume_knockback(delta)
		move_and_slide()
		global_position = Arena.clamp_position(global_position, body_radius)
		return

	if has_counter("bow"):
		_try_shoot_bow()
	_special_left -= delta
	if _special_left <= 0.0:
		_try_class_special()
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
	global_position = Arena.clamp_position(global_position, body_radius)


func _choose_target() -> Unit:
	var nearest: Unit = null
	var nearest_dist := 3.0
	var brute: Unit = null
	for node in get_tree().get_nodes_in_group("minions"):
		var minion := node as Minion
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


func _melee_attack(target: Unit) -> void:
	_attack_cooldown_left = attack_cooldown * (0.6 if is_berserk() else 1.0)
	target.take_damage(_sword_damage_against(target), "hero")
	play_attack_animation(0.12)
	Effects.spawn_slash(get_parent(), global_position, (target.global_position - global_position).normalized(), cleave_reach + body_radius, cleave_half_angle)
	Effects.spawn_sparks(get_parent(), target.global_position + Vector2(0, -0.8 * Arena.PX), Color(1.0, 0.85, 0.5))
	var dir := (target.global_position - global_position).normalized()
	var max_cos := cos(deg_to_rad(cleave_half_angle))
	for node in get_tree().get_nodes_in_group("minions") + get_tree().get_nodes_in_group("boss"):
		var unit := node as Unit
		if unit == target or unit.is_dead or edge_distance_to(unit) > cleave_reach:
			continue
		if unit is Boss and not (unit as Boss).in_arena:
			continue
		var to_unit := unit.global_position - global_position
		if to_unit.length() > 0.5 and dir.dot(to_unit.normalized()) < max_cos:
			continue
		unit.take_damage(_sword_damage_against(unit) * cleave_damage_fraction, "hero")


func _sword_damage_against(target: Unit) -> float:
	var berserk := 1.5 if is_berserk() else 1.0
	var dmg := damage * berserk
	if target is Minion:
		dmg *= damage_vs_troops
	if target.is_large and target is Minion and has_counter("hammer"):
		dmg *= 1.5 + 0.5 * counter_level("hammer")
	if target is Minion and (target as Minion).minion_type == "hellhound" and has_counter("spear"):
		dmg *= 1.5 + 0.5 * counter_level("spear")
	if target is Minion and (target as Minion).minion_type == "shade" and has_counter("lantern"):
		dmg *= 2.0
	if target.is_flying and not has_counter("bow"):
		dmg *= 0.5
	return dmg


func _try_spin_attack() -> void:
	if _spin_cooldown_left > 0.0:
		return
	var level := counter_level("holy_sword")
	var radius := 3.0 + 0.3 * (level - 1)
	var victims: Array[Unit] = []
	for node in get_tree().get_nodes_in_group("minions") + get_tree().get_nodes_in_group("boss"):
		var unit := node as Unit
		if unit is Boss and not (unit as Boss).in_arena:
			continue
		if not unit.is_dead and edge_distance_to(unit) < radius - body_radius:
			victims.append(unit)
	var boss_close := victims.any(func(u): return u is Boss)
	if victims.size() < 2 and not boss_close:
		return
	_spin_cooldown_left = 4.0 / (1.0 + 0.25 * (level - 1))
	for unit in victims:
		unit.take_damage(damage * (0.8 + 0.3 * (level - 1)) * (damage_vs_troops if unit is Minion else 1.0), "hero")
		if unit is Minion and not unit.is_large:
			unit.apply_knockback((unit.global_position - global_position).normalized() * 9.0)
	Effects.spawn_ring(get_parent(), global_position, radius, Color(1, 0.95, 0.4, 0.6), 0.35)
	Effects.spawn_text(get_parent(), global_position + Vector2(0, -2.5 * Arena.PX), "SPIN!", Color(1, 0.95, 0.5), 48)
	if model:
		model.create_tween().tween_property(model, "rotation", TAU, 0.3).from(0.0)


func _try_shoot_bow() -> void:
	if _bow_cooldown_left > 0.0:
		return
	var level := counter_level("bow")
	var best: Unit = null
	var best_dist := 11.0
	for node in get_tree().get_nodes_in_group("minions"):
		var minion := node as Minion
		if minion.is_dead or (not minion.is_flying and hero_class != "ranger"):
			continue
		var dist := Arena.meters(global_position, minion.global_position)
		if dist < best_dist:
			best = minion
			best_dist = dist
	if best == null:
		return
	_bow_cooldown_left = 1.2 / (1.0 + 0.3 * (level - 1))
	Arrow.shoot(get_parent(), global_position + Vector2(0, -1.0 * Arena.PX), best, damage * damage_vs_troops * (1.3 + 0.4 * (level - 1)))


func _modify_incoming_damage(amount: float, source: String, is_poison: bool) -> float:
	# Synergies: a poisoned (Pestilence) or staggered (Wrecking Crew) hero takes more damage.
	var the_boss := _get_boss()
	if the_boss and not is_poison:
		if is_poisoned():
			amount *= the_boss.mult("poisoned_vuln")
		if is_staggered():
			amount *= the_boss.mult("stagger_vuln")
	if source == "hellhound" and has_counter("spear"):
		amount *= maxf(0.6 - 0.12 * (counter_level("spear") - 1), 0.35)
	if source == "shade" and has_counter("lantern"):
		amount *= maxf(0.6 - 0.12 * (counter_level("lantern") - 1), 0.35)
	if (source == "spitter" or source == "bloater") and has_counter("fire_ward"):
		amount *= maxf(0.5 - 0.1 * (counter_level("fire_ward") - 1), 0.3)
	if is_poison and has_counter("antidote"):
		amount *= 0.25 / counter_level("antidote")
	if source == "boss" and has_counter("shield"):
		var level := counter_level("shield")
		var parry_chance := minf(0.2 + 0.08 * (level - 1), 0.5)
		if randf() < parry_chance:
			Effects.spawn_text(get_parent(), global_position + Vector2(0, -2.5 * Arena.PX), "PARRY!", Color(0.5, 0.7, 1.0))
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
	Effects.spawn_text(get_parent(), global_position + Vector2(0, -2.5 * Arena.PX), "FEAR!", Color(0.8, 0.5, 1.0), 56)


## Stops the hero from moving and attacking for "duration" seconds (brute hits).
func stagger(duration: float) -> void:
	if unstoppable:
		return
	if _stagger_left <= 0.0:
		Effects.spawn_text(get_parent(), global_position + Vector2(0, -2.3 * Arena.PX), "staggered", Color(1, 0.7, 0.3), 36)
	_stagger_left = maxf(_stagger_left, duration)


func _on_boss_slam_started(center: Vector2, radius: float) -> void:
	if is_dead or _dodge_cooldown_left > 0.0:
		return
	var away := global_position - center
	if away.length() / Arena.PX > radius + body_radius + 0.3:
		return
	if randf() > dodge_chance:
		return
	if away.length() < 5.0:
		away = Vector2(randf_range(-1, 1), randf_range(-1, 1))
	_dodge_dir = away.normalized()
	_dodge_time_left = dodge_duration
	_dodge_cooldown_left = dodge_cooldown
	Effects.spawn_text(get_parent(), global_position + Vector2(0, -2.3 * Arena.PX), "dodge", Color(0.8, 0.9, 1.0), 40)


func _get_boss() -> Boss:
	return get_tree().get_first_node_in_group("boss") as Boss


func _on_death() -> void:
	collision_layer = 0
	collision_mask = 0
	var tween := create_tween()
	if model:
		tween.tween_property(model, "rotation", PI / 2.0, 0.5)
	tween.tween_interval(0.8)
	tween.tween_property(self, "scale", Vector2(0.01, 0.01), 0.3)
	tween.tween_callback(queue_free)


## Juggernaut champions can't be pushed away.
func apply_knockback(push: Vector2) -> void:
	if not unstoppable:
		super(push)


func is_staggered() -> bool:
	return _stagger_left > 0.0


## True right after he swung his sword (a Brute Charge now is a COUNTER).
func is_swinging() -> bool:
	return _attack_cooldown_left > attack_cooldown * 0.7


# ---------------------------------------------------------------- Hero classes (see champion_list.gd)

func is_berserk() -> bool:
	return hero_class == "berserker" and health < max_health * 0.5


## The special attack of his class, every few seconds.
func _try_class_special() -> void:
	match hero_class:
		"knight":
			_try_lunge()
		"cleric":
			_holy_nova()
		"berserker":
			_special_left = 0.5
			if is_berserk() and modulate != Color(1.4, 0.6, 0.6):
				modulate = Color(1.4, 0.6, 0.6)
				Effects.spawn_text(get_parent(), global_position + Vector2(0, -2.8 * Arena.PX), "BERSERK!", Color(1, 0.2, 0.15), 64)
		_:
			_special_left = 999.0


## KNIGHT: dashes 6 m through the horde, cutting everything he passes.
func _try_lunge() -> void:
	var crowd := 0
	var center := Vector2.ZERO
	for node in get_tree().get_nodes_in_group("minions"):
		var m := node as Minion
		if not m.is_dead and Arena.meters(m.global_position, global_position) < 7.0:
			crowd += 1
			center += m.global_position
	if crowd < 6:
		_special_left = 0.5
		return
	_special_left = 6.0
	_lunge_dir = (center / crowd - global_position).normalized()
	_lunge_left = 0.35
	_lunge_hit.clear()
	Effects.spawn_text(get_parent(), global_position + Vector2(0, -2.5 * Arena.PX), "LUNGE!", Color(1, 0.9, 0.6), 48)


func _update_lunge(delta: float) -> void:
	_lunge_left -= delta
	velocity = _lunge_dir * 18.0 * Arena.PX
	move_and_slide()
	global_position = Arena.clamp_position(global_position, body_radius)
	face_towards(global_position + _lunge_dir * Arena.PX)
	Effects.spawn_ring(get_parent(), global_position, 0.7, Color(1, 0.95, 0.7, 0.35), 0.2)
	for node in get_tree().get_nodes_in_group("minions"):
		var m := node as Minion
		if m.is_dead or _lunge_hit.has(m) or edge_distance_to(m) > 1.0:
			continue
		_lunge_hit.append(m)
		m.take_damage(_sword_damage_against(m) * 1.5, "hero")
		m.apply_knockback(_lunge_dir.orthogonal() * (8.0 if randf() < 0.5 else -8.0))


## CLERIC: a burst of holy light that heals him and blasts demons away.
func _holy_nova() -> void:
	var near := 0
	for node in get_tree().get_nodes_in_group("minions"):
		if Arena.meters((node as Node2D).global_position, global_position) < 3.5:
			near += 1
	if near < 4:
		_special_left = 0.5
		return
	_special_left = 7.0
	heal(max_health * 0.03)
	Effects.spawn_ring(get_parent(), global_position, 3.5, Color(1, 0.95, 0.6, 0.55), 0.5)
	Effects.spawn_sparks(get_parent(), global_position, Color(1, 1, 0.7), 30, 7.0, 0.12)
	Effects.spawn_text(get_parent(), global_position + Vector2(0, -2.8 * Arena.PX), "HOLY NOVA", Color(1, 0.95, 0.6), 52)
	for node in get_tree().get_nodes_in_group("minions"):
		var m := node as Minion
		if m.is_dead or Arena.meters(m.global_position, global_position) > 3.5 + m.body_radius:
			continue
		m.take_damage(damage * damage_vs_troops * 1.2, "hero")
		m.apply_knockback((m.global_position - global_position).normalized() * 12.0)
