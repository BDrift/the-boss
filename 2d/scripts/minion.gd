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
## Time from the start of a normal attack until the hit lands (0 = instant).
## Brutes use this so their big overhead smash is actually seen.
@export var attack_windup: float = 0.0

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

@export_group("Role: Charger (hellhound)")
## Seconds between charges (0 = no charges).
@export var charge_cooldown: float = 0.0
## A charge starts when the hero is closer than this (meters).
@export var charge_range: float = 7.0
@export var charge_speed: float = 17.0
## A charge hits this many times harder than a normal attack.
@export var charge_damage_mult: float = 2.0

@export_group("Role: Ranged (fire spitter)")
## Seconds between fireballs (0 = not ranged).
@export var shoot_cooldown: float = 0.0
## Keeps about this far away from the hero (meters).
@export var shoot_distance: float = 6.0

@export_group("Role: Bomber (bloater)")
## Explosion damage when it reaches the hero or dies (0 = not a bomber).
@export var explode_damage: float = 0.0
@export var explode_radius: float = 2.6

@export_group("Role: Blink (shade)")
## Seconds between teleports next to the hero (0 = no teleport).
@export var blink_cooldown: float = 0.0

@export_group("Look")
## Colour tint of the whole figure (the new demons reuse the other figures' pictures).
@export var tint: Color = Color.WHITE

## True for an imp that already rose again once (Brood synergy).
var reborn: bool = false
## True after the boss has jumped in: surviving troops fight harder (see rally()).
var rallied: bool = false

var _attack_cooldown_left: float = 0.0
var _dive_cooldown_left: float = 0.0
var _boss: Boss
var _circle_dir: float = 1.0
var _charge_left: float = 0.0
var _charging: float = 0.0
var _charge_dir: Vector2 = Vector2.ZERO
var _shoot_left: float = 0.0
var _blink_left: float = 0.0
var _exploded: bool = false
## The Inspector numbers of this demon, saved once, so a reused demon starts fresh.
var _defaults: Dictionary = {}
## Who to give this demon back to when its death animation is over (the boss).
var pool_owner: Node = null
## A boss order this demon is following ("swarm", "toxic", "charge", "dive"), and for how long.
var order: String = ""
var order_left: float = 0.0
var _order_hit: bool = false
var _windup_left: float = 0.0
## Changes every time this demon is reused, so an old wind-up never lands on a new life.
var _life_id: int = 0
## Duel test: imps are brief helpers, they fade after this many seconds.
const DUEL_IMP_LIFE := 9.0
var _age: float = 0.0


func _ready() -> void:
	super()
	add_to_group("minions")
	if _defaults.is_empty():
		_save_defaults()
	_randomize_timers()
	if tint != Color.WHITE:
		modulate = tint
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
	if charge_cooldown > 0.0:
		charge_cooldown *= maxf(1.0 - boss.bonus("charge_haste") / 100.0, 0.3)
	if shoot_cooldown > 0.0:
		shoot_cooldown *= maxf(1.0 - boss.bonus("shoot_haste") / 100.0, 0.3)
	if blink_cooldown > 0.0:
		blink_cooldown *= maxf(1.0 - boss.bonus("blink_haste") / 100.0, 0.3)
	explode_damage *= boss.mult("explode_power")
	_evolve_if_ready(boss)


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
	if Features.duel_test_mode:
		_age += delta
		if _age >= DUEL_IMP_LIFE:
			die()
			return
	_attack_cooldown_left = maxf(_attack_cooldown_left - delta, 0.0)
	_dive_cooldown_left = maxf(_dive_cooldown_left - delta, 0.0)
	_charge_left = maxf(_charge_left - delta, 0.0)
	_blink_left = maxf(_blink_left - delta, 0.0)
	if order_left > 0.0:
		order_left -= delta
		if order_left <= 0.0:
			_end_order()

	var hero := _pick_target()
	var desired := Vector2.ZERO  # meters per second
	if order == "charge" and hero != null and not hero.is_dead:
		desired = _charge_order(hero)
	elif hero != null and not hero.is_dead:
		face_towards(hero.global_position)
		if blink_cooldown > 0.0 and _blink_left <= 0.0 and edge_distance_to(hero) > 1.5:
			_blink_to(hero)
		if dive_cooldown > 0.0:
			desired = _diver_movement(hero)
		elif charge_cooldown > 0.0 and (_charging > 0.0 or _charge_left <= 0.0):
			desired = _charger_movement(hero, delta)
		elif shoot_cooldown > 0.0:
			desired = _ranged_movement(hero, delta)
		elif explode_damage > 0.0 and edge_distance_to(hero) <= attack_range:
			explode()
			return
		elif edge_distance_to(hero) > attack_range:
			desired = (hero.global_position - global_position).normalized() * move_speed * (1.0 - slow_amount)
		elif _attack_cooldown_left <= 0.0:
			_start_attack(hero)

	if _windup_left > 0.0:
		_windup_left -= delta
		desired = Vector2.ZERO
	desired *= _order_speed()
	# Smooth start/stop, except bursts (a charge) that must hit full speed at once.
	var walk := desired * Arena.PX if _charging > 0.0 else smooth_move(desired * Arena.PX, delta)
	velocity = walk + _separation_push() * 2.0 + consume_knockback(delta)
	move_and_slide()
	global_position = Arena.clamp_position(global_position, body_radius)


func _attack(hero: Unit, damage_mult: float = 1.0, animate: bool = true) -> void:
	_attack_cooldown_left = attack_cooldown
	hero.take_damage(damage * damage_mult * _swarm_multiplier() * _order_damage(), minion_type)
	if poison_dps > 0.0:
		hero.apply_poison(poison_dps * (2.5 if order == "toxic" else 1.0), poison_duration, minion_type, 1 + int(_boss.bonus("poison_stacks")) if _boss else 1)
	# Crippling Blows upgrade: brute hits slow the hero.
	if minion_type == "brute" and _boss and _boss.bonus("brute_slow") > 0.0:
		hero.apply_slow(_boss.bonus("brute_slow") / 100.0, 2.0)
	# Bruiser role: knock the hero away and stagger him.
	if hit_knockback > 0.0:
		hero.apply_knockback((hero.global_position - global_position).normalized() * hit_knockback)
		if hero is Hero and hit_stagger > 0.0:
			(hero as Hero).stagger(hit_stagger)
	if animate:
		play_attack_animation(0.15)


## Swarm role: +X % damage for every other imp close by.
func _swarm_multiplier() -> float:
	if swarm_bonus_per_ally <= 0.0:
		return 1.0
	var allies := 0
	for other in Minion.all_alive(get_tree()):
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
	for other in Minion.all_alive(get_tree()):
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
	for other in Minion.all_alive(get_tree()):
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
	if explode_damage > 0.0 and not _exploded:
		explode()
	# Inferno Horde synergy: every demon bursts into flames when it dies.
	if _boss and _boss.bonus("death_burst") > 0.0 and explode_damage <= 0.0:
		var hero := Minion.find_hero(get_tree())
		Effects.spawn_ring(get_parent(), global_position, 1.4, Color(1, 0.45, 0.1, 0.6), 0.25)
		if hero and not hero.is_dead and Arena.meters(global_position, hero.global_position) < 1.4 + hero.body_radius:
			hero.take_damage(_boss.bonus("death_burst"), minion_type)
	# Exploding Imps upgrade: imps blow up and hurt the hero if he is close.
	if minion_type == "imp" and _boss and _boss.bonus("imp_explode") > 0.0:
		Effects.spawn_ring(get_parent(), global_position, 2.0, Color(1, 0.5, 0.1, 0.7), 0.3)
		Effects.spawn_sparks(get_parent(), global_position, Color(1, 0.6, 0.1), 24, 6.0, 0.15)
		var hero := Minion.find_hero(get_tree())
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


# ---------------------------------------------------------------- New demon roles

## Charger role: run at the hero, then a fast straight charge that hits hard.
## Returns the wanted speed in meters per second.
func _charger_movement(hero: Unit, delta: float) -> Vector2:
	var to_hero := (hero.global_position - global_position) / Arena.PX
	if _charging <= 0.0:
		if to_hero.length() > charge_range:
			return to_hero.normalized() * move_speed * (1.0 - slow_amount)
		# Start a charge: a short dash in a straight line.
		_charging = 0.45
		_charge_dir = to_hero.normalized()
		Effects.spawn_ring(get_parent(), global_position, 0.8, Color(1, 0.4, 0.1, 0.6), 0.25)
	_charging -= delta
	if edge_distance_to(hero) <= attack_range + 0.3:
		_charging = 0.0
		_charge_left = charge_cooldown
		_attack(hero, charge_damage_mult)
		hero.apply_knockback(_charge_dir * 6.0)
		_stun_from_synergy(hero)
		Effects.spawn_sparks(get_parent(), hero.global_position, Color(1, 0.5, 0.2), 10, 5.0, 0.1)
		return Vector2.ZERO
	if _charging <= 0.0:
		_charge_left = charge_cooldown
	return _charge_dir * charge_speed


## Ranged role: keep shoot_distance away from the hero and throw fireballs.
func _ranged_movement(hero: Unit, delta: float) -> Vector2:
	var to_hero := (hero.global_position - global_position) / Arena.PX
	var dist := to_hero.length()
	_shoot_left -= delta
	if _shoot_left <= 0.0 and dist < shoot_distance + 4.0:
		_shoot_left = shoot_cooldown
		play_attack_animation(0.15)
		var burn := _boss.bonus("fire_burn") if _boss else 0.0
		DemonBolt.shoot(get_parent(), global_position + Vector2(0, -0.8 * Arena.PX), hero.global_position, damage, minion_type, burn)
	var keep := (dist - shoot_distance) * 0.9
	var side := to_hero.orthogonal().normalized() * _circle_dir * 0.6
	return (to_hero.normalized() * keep + side * move_speed).limit_length(move_speed) * (1.0 - slow_amount)


## Bomber role: blows up next to the hero (or when it dies).
func explode() -> void:
	if _exploded:
		return
	_exploded = true
	Effects.spawn_explosion(get_parent(), global_position, explode_radius, Color(0.7, 1.0, 0.3))
	Effects.shake_camera(get_viewport(), 0.25, 0.25)
	var hero := _pick_target()
	if hero and not hero.is_dead and Arena.meters(global_position, hero.global_position) <= explode_radius + hero.body_radius:
		hero.take_damage(explode_damage, minion_type)
		hero.apply_knockback((hero.global_position - global_position).normalized() * 9.0)
		if _boss and _boss.bonus("fire_burn") > 0.0:
			hero.apply_poison(_boss.bonus("fire_burn"), 3.0, minion_type)
	if not is_dead:
		die()


## Blink role: vanish and appear right next to the hero, then strike.
func _blink_to(hero: Unit) -> void:
	_blink_left = blink_cooldown
	Effects.spawn_sparks(get_parent(), global_position, Color(0.5, 0.2, 0.8), 14, 3.0, 0.12)
	var offset := Vector2.from_angle(randf() * TAU) * (hero.body_radius + body_radius + 0.3) * Arena.PX
	global_position = Arena.clamp_position(hero.global_position + offset)
	Effects.spawn_ring(get_parent(), global_position, 1.0, Color(0.6, 0.3, 1.0, 0.7), 0.3)
	_attack_cooldown_left = 0.0
	_attack(hero, 1.5)
	_stun_from_synergy(hero)


## Night Terror synergy: charges and blinks stagger the hero.
func _stun_from_synergy(hero: Unit) -> void:
	if _boss and _boss.bonus("beast_stun") > 0.0 and hero is Hero:
		(hero as Hero).stagger(_boss.bonus("beast_stun"))


# ---------------------------------------------------------------- Reuse (pooling)
# Demons are never deleted. When one dies it hides and waits in the boss's pool,
# and the next demon of that type that spawns is this same node, made fresh again.
# This is the same trick bullet-hell games use for bullets: making and deleting
# nodes is slow, reusing them is cheap, so the hordes can be much bigger.

func _randomize_timers() -> void:
	_attack_cooldown_left = randf_range(0.0, attack_cooldown)
	_dive_cooldown_left = randf_range(0.5, maxf(dive_cooldown, 0.5))
	_circle_dir = 1.0 if randf() < 0.5 else -1.0
	_charge_left = randf_range(0.5, maxf(charge_cooldown, 0.5))
	_shoot_left = randf_range(0.3, maxf(shoot_cooldown, 0.3))
	_blink_left = randf_range(1.0, maxf(blink_cooldown, 1.0))


func _save_defaults() -> void:
	for prop in get_property_list():
		if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and prop["usage"] & PROPERTY_USAGE_EDITOR:
			_defaults[prop["name"]] = get(prop["name"])


## Makes a dead (pooled) demon brand new again, as if it was just made.
func reset_for_reuse() -> void:
	for key in _defaults:
		set(key, _defaults[key])
	if _death_tween and _death_tween.is_valid():
		_death_tween.kill()
	health = max_health
	is_dead = false
	reborn = false
	rallied = false
	_exploded = false
	_end_order()
	_windup_left = 0.0
	_life_id += 1
	_age = 0.0
	_charging = 0.0
	_poison_dps = 0.0
	_poison_time_left = 0.0
	slow_amount = 0.0
	_slow_time_left = 0.0
	_knockback = Vector2.ZERO
	velocity = Vector2.ZERO
	scale = Vector2.ONE
	modulate = tint
	if model:
		model.rotation = 0.0
		model.scale = Vector2.ONE
		model.position = Vector2.ZERO
		model.modulate = Color.WHITE
	collision_layer = 8
	collision_mask = 0
	_randomize_timers()
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	add_to_group("minions")


## Death animation over: hide and wait in the pool instead of being deleted.
func _finish_death() -> void:
	if pool_owner and is_instance_valid(pool_owner) and pool_owner.has_method("return_to_pool"):
		pool_owner.return_to_pool(self)
	else:
		queue_free()


## Takes the demon out of the fight right away (end of round) and pools it.
func put_away() -> void:
	is_dead = true
	collision_layer = 0
	_finish_death()


## All demons, made once per frame and shared (much cheaper than asking the
## scene tree again for every demon, every frame).
static var _cached_list: Array = []
static var _cached_frame: int = -1

static func all_alive(tree: SceneTree) -> Array:
	var frame := Engine.get_physics_frames()
	if frame != _cached_frame:
		_cached_frame = frame
		_cached_list = tree.get_nodes_in_group("minions")
	return _cached_list


# ---------------------------------------------------------------- Boss orders
# During the horde the boss shouts orders to one demon type at a time
# (see horde_control.gd). Each order lasts a few seconds.

func give_order(kind: String, duration: float) -> void:
	if is_dead:
		return
	order = kind
	order_left = duration
	_order_hit = false
	if kind == "dive":
		_dive_cooldown_left = 0.0
	modulate = tint * Color(1.4, 0.9, 0.9)


func _end_order() -> void:
	order = ""
	order_left = 0.0
	modulate = tint


func _order_speed() -> float:
	match order:
		"swarm":
			return 1.6
		"toxic":
			return 1.3
	return 1.0


func _order_damage() -> float:
	match order:
		"swarm":
			return 1.4
		"dive":
			return 1.5
	return 1.0


## Brute Charge order: run straight at the hero and slam into him.
## Hitting him while he is swinging his sword is a COUNTER: double damage, longer stagger.
func _charge_order(hero: Unit) -> Vector2:
	var to_hero := hero.global_position - global_position
	if edge_distance_to(hero) <= attack_range + 0.3:
		if not _order_hit:
			_order_hit = true
			var counter := hero is Hero and (hero as Hero).is_swinging()
			_attack(hero, 4.0 if counter else 2.0)
			hero.apply_knockback(to_hero.normalized() * 10.0)
			if hero is Hero:
				(hero as Hero).stagger(1.2 if counter else 0.5)
			Effects.shake_camera(get_viewport(), 0.25, 0.2)
			if counter:
				Effects.spawn_text(get_parent(), hero.global_position + Vector2(0, -2.6 * Arena.PX), "COUNTER!", Color(1, 0.6, 0.2), 56)
		_end_order()
		return Vector2.ZERO
	face_towards(hero.global_position)
	return to_hero.normalized() * maxf(move_speed * 3.0, 11.0)


# ---------------------------------------------------------------- Targets

## The hero himself (not his companion).
static func find_hero(tree: SceneTree) -> Hero:
	for node in tree.get_nodes_in_group("hero"):
		if node is Hero:
			return node
	return null


## Who to attack: the hero, or his companion if it is closer (or a Dive order says so).
func _pick_target() -> Unit:
	var hero := Minion.find_hero(get_tree())
	var companion := get_tree().get_first_node_in_group("companion") as Unit
	if companion == null or companion.is_dead:
		return hero
	if hero == null or hero.is_dead or order == "dive":
		return companion
	if global_position.distance_squared_to(companion.global_position) < global_position.distance_squared_to(hero.global_position):
		return companion
	return hero


# ---------------------------------------------------------------- Evolution
## With EVOLVE_AT cards of a demon's family, that demon type EVOLVES:
## bigger, golden, and much stronger.
const EVOLVE_AT := 5
const EVOLVE_HEALTH := 0.5
const EVOLVE_DAMAGE := 0.4
const EVOLVE_SIZE := 1.25

var evolved: bool = false


static func is_evolved(boss: Boss, troop_type: String) -> bool:
	if not Features.EVOLUTIONS:
		return false
	var family: String = WaveManager.FAMILY_FOR_TROOP.get(troop_type, "")
	return family != "" and boss.tag_count(family) >= EVOLVE_AT


func _evolve_if_ready(boss: Boss) -> void:
	evolved = Minion.is_evolved(boss, minion_type)
	if not evolved:
		return
	max_health *= 1.0 + EVOLVE_HEALTH
	health = max_health
	damage *= 1.0 + EVOLVE_DAMAGE
	explode_damage *= 1.0 + EVOLVE_DAMAGE
	scale = Vector2.ONE * EVOLVE_SIZE
	tint = tint * Color(1.15, 1.0, 0.55)
	modulate = tint


# ---------------------------------------------------------------- Wind-up attacks (brutes)

## A normal attack. With attack_windup the demon stops, raises its weapon
## (the attack animation plays at its real speed) and the hit lands after the wind-up.
func _start_attack(hero: Unit) -> void:
	if attack_windup <= 0.0:
		_attack(hero)
		return
	if _windup_left > 0.0:
		return
	_attack_cooldown_left = attack_cooldown + attack_windup
	_windup_left = attack_windup
	play_attack_animation(attack_windup)
	var life := _life_id
	await get_tree().create_timer(attack_windup, false).timeout
	if life != _life_id or is_dead or not is_instance_valid(hero) or hero.is_dead:
		return
	var center := global_position + facing * (body_radius + 0.4) * Arena.PX
	Effects.spawn_ring(get_parent(), center, 1.3, Color(0.9, 0.6, 0.3, 0.55), 0.25)
	if is_large:
		Effects.shake_camera(get_viewport(), 0.1, 0.12)
	if edge_distance_to(hero) <= attack_range + 0.6:
		_attack(hero, 1.0, false)
