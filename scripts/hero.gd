class_name Hero
extends Unit
## The hero: an AI that comes in through the door to kill the boss.
## - Walks towards the boss, but first fights minions that get in his way
##   (brutes "taunt" him, so he hits those first).
## - Sometimes dodges out of the boss's ground slam.
## - Gets stronger every round (see setup()).
## - Uses the counters he has learned (see hero_counters.gd for the list).

@export_group("Base stats (round 1)")
## The hero is VERY strong: a whole minute of demons only wears him down,
## and the boss has to finish him off himself.
@export var base_health: float = 2400.0
@export var base_damage: float = 26.0
@export var move_speed: float = 5.5
## Reach of his sword, measured from his edge to the target's edge.
@export var attack_range: float = 0.9
@export var attack_cooldown: float = 0.5
## His hits on the BOSS do only this much of his damage (0.45 = 45 %), so the
## boss fight lasts a while even though he shreds demons.
@export var damage_vs_boss: float = 0.45

@export_group("Cleave (his sword hits everything in front of him)")
## Half the angle of the swing, in degrees (75 = a 150 degree arc in front of him).
@export var cleave_half_angle: float = 75.0
## How far the swing reaches, from his edge to the enemy's edge.
@export var cleave_reach: float = 2.0
## Damage to the other enemies in the swing (0.75 = 75 % of a normal hit).
@export var cleave_damage_fraction: float = 1.0

@export_group("Scaling per round")
## Extra health for every round after the first (a fixed amount, not %,
## so late rounds don't explode). Round 5 = base_health + 4 * health_per_round.
@export var health_per_round: float = 450.0
## Extra damage for every round after the first.
@export var damage_per_round: float = 3.5

@export_group("Dodging")
@export var dodge_speed: float = 13.0
@export var dodge_duration: float = 0.25
@export var dodge_cooldown: float = 2.0

## Counter name -> level, e.g. {"holy_sword": 1, "shield": 2}.
var counters: Dictionary = {}
var damage: float = 11.0
var dodge_chance: float = 0.3
var round_number: int = 1
## False while the player is planning (the hero just waits at the door).
var active: bool = false

var _attack_cooldown_left: float = 0.0
var _dodge_cooldown_left: float = 0.0
var _dodge_time_left: float = 0.0
var _dodge_dir: Vector3 = Vector3.ZERO
var _spin_cooldown_left: float = 1.0
var _bow_cooldown_left: float = 0.5
var _time: float = 0.0
var _fear_time_left: float = 0.0
var _stagger_left: float = 0.0
var _fear_from: Vector3 = Vector3.ZERO

## Nodes inside the model that are shown when the hero has a counter
## (searched anywhere inside the model, e.g. "Model/ArmL/Shield").
## If your own Blender model has nodes with these names, they work the same way.
const GEAR_NODES := {
	"holy_sword": "HolySword",
	"antidote": "Amulet",
	"hammer": "Hammer",
	"bow": "Bow",
	"shield": "Shield",
}


func _ready() -> void:
	super()
	add_to_group("hero")
	damage_number_color = Color(1, 0.35, 0.3)


## Called by the game manager right after spawning the hero.
func setup(round_num: int, learned_counters: Dictionary) -> void:
	round_number = round_num
	max_health = base_health + health_per_round * (round_num - 1)
	health = max_health
	damage = base_damage + damage_per_round * (round_num - 1)
	dodge_chance = minf(0.3 + 0.04 * (round_num - 1), 0.6)
	counters = learned_counters.duplicate()
	_update_gear_visuals()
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

	# 0) Feared (the boss's Fear Roar): run away, no attacks.
	if _fear_time_left > 0.0:
		_fear_time_left -= delta
		var away := global_position - _fear_from
		away.y = 0.0
		velocity = away.normalized() * move_speed * speed_mult
		face_towards(global_position + away)
		move_and_slide()
		global_position = Arena.clamp_position(global_position, body_radius)
		return

	# 1) Dodging overrides everything else.
	if _dodge_time_left > 0.0:
		_dodge_time_left -= delta
		velocity = _dodge_dir * dodge_speed
		move_and_slide()
		global_position = Arena.clamp_position(global_position, body_radius)
		return

	# Staggered (a brute hit him hard): he is pushed back and can't attack for a moment.
	if _stagger_left > 0.0:
		_stagger_left -= delta
		velocity = consume_knockback(delta)
		move_and_slide()
		global_position = Arena.clamp_position(global_position, body_radius)
		return

	# 2) Counter abilities (they work on their own cooldowns).
	if has_counter("bow"):
		_try_shoot_bow()
	if has_counter("holy_sword"):
		_try_spin_attack()

	# 3) Pick who to hit with the normal sword, walk there and attack.
	var target := _choose_target()
	var desired := Vector3.ZERO
	if target:
		face_towards(target.global_position)
		var to_target := target.global_position - global_position
		to_target.y = 0.0
		if edge_distance_to(target) > attack_range:
			desired = to_target.normalized() * move_speed * speed_mult
		else:
			# In range: attack, and shuffle sideways a little so he is harder to hit.
			if _attack_cooldown_left <= 0.0:
				_melee_attack(target)
			var side := Vector3(-to_target.z, 0.0, to_target.x).normalized()
			desired = side * sin(_time * 2.0) * move_speed * 0.35
	else:
		# Nothing to fight: walk carefully towards the middle of the arena.
		var to_middle := Vector3(0, 0, -2) - global_position
		to_middle.y = 0.0
		if to_middle.length() > 1.0:
			face_towards(Vector3(0, 0, -2))
			desired = to_middle.normalized() * move_speed * 0.4

	velocity = desired + consume_knockback(delta)
	move_and_slide()
	global_position = Arena.clamp_position(global_position, body_radius)


# ---------------------------------------------------------------- Targeting

## Minions close to the hero are "in the way" and get attacked first.
## Brutes taunt: if one is close, he always goes for it.
func _choose_target() -> Unit:
	var nearest: Unit = null
	var nearest_dist := 3.0  # Only minions closer than this count as "in the way".
	var brute: Unit = null
	for node in get_tree().get_nodes_in_group("minions"):
		var minion := node as Minion
		if minion.is_dead:
			continue
		# Without a bow he ignores gargoyles unless they are right next to him.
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
	_attack_cooldown_left = attack_cooldown
	target.take_damage(_sword_damage_against(target), "hero")
	play_attack_animation(0.12)
	Effects.spawn_sparks(get_parent(), target.global_position + Vector3(0, 1.0, 0), Color(1.0, 0.85, 0.5))
	# Small troops get knocked back a bit by the sword (feels like a real hit).
	if target is Minion and not target.is_large:
		var push := target.global_position - global_position
		push.y = 0.0
		target.apply_knockback(push.normalized() * 4.0)
	# Cleave: the same swing also hits every other enemy in front of him.
	var facing := target.global_position - global_position
	facing.y = 0.0
	facing = facing.normalized()
	var max_cos := cos(deg_to_rad(cleave_half_angle))
	for node in get_tree().get_nodes_in_group("minions") + get_tree().get_nodes_in_group("boss"):
		var unit := node as Unit
		if unit == target or unit.is_dead or edge_distance_to(unit) > cleave_reach:
			continue
		if unit is Boss and not (unit as Boss).in_arena:
			continue
		var to_unit := unit.global_position - global_position
		to_unit.y = 0.0
		if to_unit.length() > 0.01 and facing.dot(to_unit.normalized()) < max_cos:
			continue
		unit.take_damage(_sword_damage_against(unit) * cleave_damage_fraction, "hero")


## Sword damage against one enemy (hammer bonus vs brutes, less vs flyers).
func _sword_damage_against(target: Unit) -> float:
	var dmg := damage
	# Hammer: bonus damage against large troops (brutes).
	if target.is_large and target is Minion and has_counter("hammer"):
		dmg *= 1.5 + 0.5 * counter_level("hammer")
	# Flying enemies are hard to reach with a sword.
	if target.is_flying and not has_counter("bow"):
		dmg *= 0.5
	if target is Boss:
		dmg *= damage_vs_boss
	return dmg


# ---------------------------------------------------------------- Counters

## Holy sword: spin attack that hits everything around him (minions AND the boss).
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
	# Only spin when it's worth it: two or more enemies, or the boss is close.
	var boss_close := victims.any(func(u): return u is Boss)
	if victims.size() < 2 and not boss_close:
		return
	_spin_cooldown_left = 4.0 / (1.0 + 0.25 * (level - 1))
	for unit in victims:
		unit.take_damage(damage * (0.8 + 0.3 * (level - 1)) * (damage_vs_boss if unit is Boss else 1.0), "hero")
		if unit is Minion and not unit.is_large:
			unit.apply_knockback((unit.global_position - global_position).normalized() * 9.0)
	Effects.spawn_ring(get_parent(), global_position, radius, Color(1, 0.95, 0.4, 0.6), 0.35)
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.5, 0), "SPIN!", Color(1, 0.95, 0.5), 48)
	if model:
		var tween := model.create_tween()
		tween.tween_property(model, "rotation:y", TAU, 0.3).from(0.0)


## Bow: shoots the nearest flying troop (gargoyle) from a distance.
func _try_shoot_bow() -> void:
	if _bow_cooldown_left > 0.0:
		return
	var level := counter_level("bow")
	var best: Unit = null
	var best_dist := 11.0  # bow range
	for node in get_tree().get_nodes_in_group("minions"):
		var minion := node as Minion
		if minion.is_dead or not minion.is_flying:
			continue
		var dist := global_position.distance_to(minion.global_position)
		if dist < best_dist:
			best = minion
			best_dist = dist
	if best == null:
		return
	_bow_cooldown_left = 1.2 / (1.0 + 0.3 * (level - 1))
	Arrow.shoot(get_parent(), global_position + Vector3(0, 1.3, 0), best, damage * (1.3 + 0.4 * (level - 1)))


## Antidote reduces poison, shield reduces (and sometimes parries) boss damage.
func _modify_incoming_damage(amount: float, source: String, is_poison: bool) -> float:
	if is_poison and has_counter("antidote"):
		amount *= 0.25 / counter_level("antidote")
	if source == "boss" and has_counter("shield"):
		var level := counter_level("shield")
		var parry_chance := minf(0.2 + 0.08 * (level - 1), 0.5)
		if randf() < parry_chance:
			Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.5, 0), "PARRY!", Color(0.5, 0.7, 1.0))
			var boss := _get_boss()
			if boss:
				boss.stun(0.8)
			return 0.0
		amount *= maxf(0.8 - 0.1 * (level - 1), 0.5)
	return amount


# ---------------------------------------------------------------- Fear

## Makes the hero run away from "from" for "duration" seconds.
func fear(from: Vector3, duration: float) -> void:
	_fear_from = from
	_fear_time_left = duration
	_dodge_time_left = 0.0
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.5, 0), "FEAR!", Color(0.8, 0.5, 1.0), 56)


# ---------------------------------------------------------------- Stagger

## Stops the hero from moving and attacking for "duration" seconds (brute hits).
func stagger(duration: float) -> void:
	if _stagger_left <= 0.0:
		Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.3, 0), "staggered", Color(1, 0.7, 0.3), 36)
	_stagger_left = maxf(_stagger_left, duration)


# ---------------------------------------------------------------- Dodging

func _on_boss_slam_started(center: Vector3, radius: float) -> void:
	if is_dead or _dodge_cooldown_left > 0.0:
		return
	var away := global_position - center
	away.y = 0.0
	if away.length() > radius + body_radius + 0.3:
		return  # Not in danger.
	if randf() > dodge_chance:
		return  # Didn't react in time.
	if away.length() < 0.1:
		away = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	_dodge_dir = away.normalized()
	_dodge_time_left = dodge_duration
	_dodge_cooldown_left = dodge_cooldown
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.3, 0), "dodge", Color(0.8, 0.9, 1.0), 40)


# ---------------------------------------------------------------- Helpers

func _get_boss() -> Boss:
	return get_tree().get_first_node_in_group("boss") as Boss


## Shows the gear for every counter the hero has (sword, amulet, hammer, bow, shield).
func _update_gear_visuals() -> void:
	if model == null:
		return
	for counter in GEAR_NODES:
		var gear := model.find_child(GEAR_NODES[counter]) as Node3D
		if gear:
			gear.visible = has_counter(counter)
	# The plain starting sword is hidden once he has the holy sword.
	var basic := model.find_child("BasicSword") as Node3D
	if basic:
		basic.visible = not has_counter("holy_sword")


func _on_death() -> void:
	collision_layer = 0
	collision_mask = 0
	var tween := create_tween()
	tween.tween_property(self, "rotation:x", PI / 2.0, 0.5)
	tween.tween_interval(0.8)
	tween.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), 0.3)
	tween.tween_callback(queue_free)
