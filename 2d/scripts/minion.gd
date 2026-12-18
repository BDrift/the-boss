class_name Minion
extends Unit
## Shared behaviour for all four troop types (imp, minion, brute, gargoyle).
## Each troop scene in scenes/minions/ uses this script and just sets
## different numbers in the Inspector. Distances and speeds are in meters.
##
## Behaviour: walk (or fly) towards the hero, attack him when close enough.
## Troops push gently away from each other so they don't stack on one spot.
##
## Each troop type has its own ROLE (set with the "Role" numbers in the Inspector):
## - Imp:      SWARM - hits harder the more imps are around it.
## - Minion:   GUARD - troops near a minion take less damage.
## - Brute:    BRUISER - its hits knock the hero away and stagger him.
## - Gargoyle: DIVER - circles the hero in the air and dives in for big hits.
## A role is switched off when its numbers are 0.

## Must match a key in MinionData.INFO ("imp", "minion", "brute", "gargoyle").
@export var minion_type: String = "imp"
@export var move_speed: float = 3.5
@export var damage: float = 5.0
## Attack reach, measured from the troop's edge to the hero's edge.
@export var attack_range: float = 0.6
@export var attack_cooldown: float = 1.0

@export_group("Poison (minion)")
## Poison damage per second put on the hero (0 = no poison).
@export var poison_dps: float = 0.0
@export var poison_duration: float = 0.0

@export_group("Role: Swarm (imp)")
## Extra damage for every other imp close by (0.12 = +12 % per imp).
@export var swarm_bonus_per_ally: float = 0.0
## The swarm bonus never goes above this (1.0 = +100 %, double damage).
@export var swarm_bonus_max: float = 1.0
@export var swarm_radius: float = 2.5

@export_group("Role: Guard (minion)")
## Troops within this distance of a guard take less damage (0 = not a guard).
@export var guard_radius: float = 0.0
## How much less damage the protected troops take (0.25 = 25 % less).
@export var guard_damage_reduction: float = 0.25

@export_group("Role: Bruiser (brute)")
## How hard each hit pushes the hero away (0 = no push).
@export var hit_knockback: float = 0.0
## How long the hero can't attack after being hit (seconds).
@export var hit_stagger: float = 0.0

@export_group("Role: Diver (gargoyle)")
## Seconds between dives (0 = no dives, attacks normally).
@export var dive_cooldown: float = 0.0
## A dive hits this many times harder than a normal attack.
@export var dive_damage_mult: float = 2.5
@export var dive_speed: float = 15.0
## How far from the hero it circles while waiting for the next dive.
@export var circle_distance: float = 4.5

## True for an imp that already rose again once (Brood synergy).
var reborn: bool = false
## True after the boss has jumped in: surviving troops fight harder (see rally()).
var rallied: bool = false

var _attack_cooldown_left: float = 0.0
var _dive_cooldown_left: float = 0.0
var _boss: Boss
var _circle_dir: float = 1.0


func _ready() -> void:
	super()
	add_to_group("minions")
	_attack_cooldown_left = randf_range(0.0, attack_cooldown)
	_dive_cooldown_left = randf_range(0.5, maxf(dive_cooldown, 0.5))
	_circle_dir = 1.0 if randf() < 0.5 else -1.0
	collision_layer = 8
	collision_mask = 0


## Called by the boss right after summoning, to apply upgrades the boss has picked.
func apply_boss_bonuses(boss: Boss) -> void:
	_boss = boss
	max_health *= 1.0 + (boss.bonus("troop_health") + boss.bonus(minion_type + "_health")) / 100.0
	health = max_health
	damage *= 1.0 + (boss.bonus("troop_damage") + boss.bonus(minion_type + "_damage")) / 100.0
	move_speed *= boss.mult("troop_speed")
	poison_dps *= boss.mult("minion_poison")
	# Poison from upgrades and pacts (Toxic Bite: imps, Plague Lord: everyone).
	var extra_poison := boss.bonus("troop_poison") + (boss.bonus("imp_poison") if minion_type == "imp" else 0.0)
	if extra_poison > 0.0:
		poison_dps += extra_poison
		poison_duration = maxf(poison_duration, 3.0)
	swarm_bonus_max *= boss.mult("swarm_cap")
	if dive_cooldown > 0.0:
		dive_cooldown *= maxf(1.0 - boss.bonus("dive_haste") / 100.0, 0.3)


## Called when the boss lands: the troops that are still alive cheer and fight harder.
func rally(damage_bonus: float, speed_bonus: float) -> void:
	if rallied or is_dead:
		return
	rallied = true
	damage *= 1.0 + damage_bonus
	move_speed *= 1.0 + speed_bonus
	if model:
		var tween := model.create_tween()
		tween.tween_property(model, "scale", Vector2(1.2, 1.2), 0.12)
		tween.tween_property(model, "scale", Vector2.ONE, 0.2)


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	update_status_effects(delta)
	_attack_cooldown_left = maxf(_attack_cooldown_left - delta, 0.0)
	_dive_cooldown_left = maxf(_dive_cooldown_left - delta, 0.0)

	var hero := get_tree().get_first_node_in_group("hero") as Unit
	var desired := Vector2.ZERO  # meters per second
	if hero != null and not hero.is_dead:
		face_towards(hero.global_position)
		if dive_cooldown > 0.0:
			desired = _diver_movement(hero)
		elif edge_distance_to(hero) > attack_range:
			desired = (hero.global_position - global_position).normalized() * move_speed * (1.0 - slow_amount)
		elif _attack_cooldown_left <= 0.0:
			_attack(hero)

	velocity = desired * Arena.PX + _separation_push() * 2.0 + consume_knockback(delta)
	move_and_slide()
	global_position = Arena.clamp_position(global_position, body_radius)


func _attack(hero: Unit, damage_mult: float = 1.0) -> void:
	_attack_cooldown_left = attack_cooldown
	hero.take_damage(damage * damage_mult * _swarm_multiplier(), minion_type)
	if poison_dps > 0.0:
		hero.apply_poison(poison_dps, poison_duration, minion_type, 1 + int(_boss.bonus("poison_stacks")) if _boss else 1)
	# Crippling Blows upgrade: brute hits slow the hero.
	if minion_type == "brute" and _boss and _boss.bonus("brute_slow") > 0.0:
		hero.apply_slow(_boss.bonus("brute_slow") / 100.0, 2.0)
	# Bruiser role: knock the hero away and stagger him.
	if hit_knockback > 0.0:
		hero.apply_knockback((hero.global_position - global_position).normalized() * hit_knockback)
		if hero is Hero and hit_stagger > 0.0:
			(hero as Hero).stagger(hit_stagger)
	play_attack_animation(0.15)


## Swarm role: +X % damage for every other imp close by.
func _swarm_multiplier() -> float:
	if swarm_bonus_per_ally <= 0.0:
		return 1.0
	var allies := 0
	for other in get_tree().get_nodes_in_group("minions"):
		var m := other as Minion
		if m != self and not m.is_dead and m.minion_type == minion_type \
				and Arena.meters(m.global_position, global_position) < swarm_radius:
			allies += 1
	return 1.0 + minf(allies * swarm_bonus_per_ally, swarm_bonus_max)


## Diver role: circle the hero at a distance, then dive straight at him.
## Returns the wanted speed in meters per second.
func _diver_movement(hero: Unit) -> Vector2:
	var to_hero := (hero.global_position - global_position) / Arena.PX
	var dist := to_hero.length()
	var dir := to_hero / maxf(dist, 0.01)
	if _dive_cooldown_left <= 0.0:
		# Diving: fast, straight at the hero. Hit him, then fly back up.
		if edge_distance_to(hero) <= attack_range + 0.2:
			_attack(hero, dive_damage_mult)
			if _boss and _boss.bonus("dive_slow") > 0.0:
				hero.apply_slow(_boss.bonus("dive_slow") / 100.0, 1.5)
			if _boss and _boss.bonus("dive_stun") > 0.0 and hero is Hero:
				(hero as Hero).stagger(_boss.bonus("dive_stun"))
			_dive_cooldown_left = dive_cooldown
			apply_knockback(-dir * 8.0)
			return Vector2.ZERO
		return dir * dive_speed
	# Waiting: circle around him, keeping circle_distance away.
	var side := dir.orthogonal() * _circle_dir
	var keep := (dist - circle_distance) * 0.8
	return (side * move_speed * 0.8 + dir * keep).limit_length(move_speed)


## Guard role: troops close to a living guard take less damage.
func _modify_incoming_damage(amount: float, _source: String, _is_poison: bool) -> float:
	if is_large and _boss and _boss.bonus("brute_armor") > 0.0:
		amount *= maxf(1.0 - _boss.bonus("brute_armor") / 100.0, 0.2)
	for other in get_tree().get_nodes_in_group("minions"):
		var guard := other as Minion
		if guard == self or guard.is_dead or guard.guard_radius <= 0.0:
			continue
		if Arena.meters(guard.global_position, global_position) < guard.guard_radius:
			return amount * (1.0 - guard.guard_damage_reduction)
	return amount


## Pushes away from other troops that are too close (flyers only avoid flyers).
## Returns pixels per second.
func _separation_push() -> Vector2:
	var push := Vector2.ZERO
	for other in get_tree().get_nodes_in_group("minions"):
		if other == self:
			continue
		var m := other as Minion
		if m.is_dead or m.is_flying != is_flying:
			continue
		var away := global_position - m.global_position
		var min_dist := (body_radius + m.body_radius) * Arena.PX
		var dist := away.length()
		if dist < min_dist and dist > 0.01:
			push += away / dist * (min_dist - dist)
		elif dist <= 0.01:
			push += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * Arena.PX
	return push


func _on_death() -> void:
	# Exploding Imps upgrade: imps blow up and hurt the hero if he is close.
	if minion_type == "imp" and _boss and _boss.bonus("imp_explode") > 0.0:
		Effects.spawn_ring(get_parent(), global_position, 2.0, Color(1, 0.5, 0.1, 0.7), 0.3)
		Effects.spawn_sparks(get_parent(), global_position, Color(1, 0.6, 0.1), 24, 6.0, 0.15)
		var hero := get_tree().get_first_node_in_group("hero") as Unit
		if hero and not hero.is_dead and Arena.meters(global_position, hero.global_position) < 2.0 + hero.body_radius:
			hero.take_damage(_boss.bonus("imp_explode"), "imp")
	# Brood synergy: a dying imp may rise again (only once).
	if minion_type == "imp" and _boss and not reborn and randf() * 100.0 < _boss.bonus("imp_rebirth"):
		var pos := global_position
		var boss := _boss
		boss.get_tree().create_timer(0.5, false).timeout.connect(func():
			if is_instance_valid(boss) and not boss.is_dead and not boss.get_tree().get_nodes_in_group("hero").is_empty():
				var imp := boss.spawn_one("imp", pos)
				imp.reborn = true
				Effects.spawn_ring(imp.get_parent(), pos, 0.8, Color(1, 0.3, 0.2, 0.7), 0.4))
	super()
