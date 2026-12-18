class_name Hero
extends Unit
## The hero: an AI that comes in through the door to kill the boss.
## He is meant to feel smart:
## - He picks his targets: demons he can kill in one hit, guards (their aura
##   protects others), poisoners and elites first; brutes close by "taunt" him.
## - When too many demons surround him he fights his way OUT of the crowd
##   (unless his holy sword spin is ready: then he wants them close).
## - Against the boss he uses TELEGRAPHED attacks (a warning on the floor shows
##   where they land): a heavy strike, and a long lunge from a distance.
##   Between attacks he circles the boss instead of standing still.
## - He dodges the boss's slam and claws now and then (not while winding up:
##   that is your chance to punish him).
## - Once per round he drinks a potion when his health gets low.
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

@export_group("Attacks on the boss (telegraphed)")
## The heavy strike: a circle in front of him fills up, then the blow lands.
@export var strike_windup: float = 0.45
@export var strike_damage_mult: float = 2.4
@export var strike_radius: float = 1.7
@export var strike_cooldown: float = 1.0
## He starts a strike when the boss is this close (edge to edge).
@export var strike_start_distance: float = 1.5
## The lunge: a strip on the floor fills up, then he dashes along it.
@export var lunge_windup: float = 0.55
@export var lunge_distance: float = 7.0
@export var lunge_width: float = 1.6
@export var lunge_damage_mult: float = 3.0
@export var lunge_cooldown: float = 5.0

@export_group("Smart moves")
## With this many demons around him (within 3.5 m) he tries to get out of the crowd.
@export var crowd_limit: int = 6
## Once per round, below this much health, he drinks a potion...
@export var potion_at_health: float = 0.3
## ...that heals this much of his max health.
@export var potion_heal: float = 0.12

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
# Telegraphed attacks on the boss.
var _windup_left: float = 0.0
var _windup_kind: String = ""
var _windup_dir: Vector3 = Vector3.FORWARD
var _windup_center: Vector3 = Vector3.ZERO
var _lunge_cooldown_left: float = 2.0
var _dash_left: float = 0.0
var _dash_hit: bool = false
const LUNGE_DASH_TIME := 0.2
var _potions_left: int = 1
## True for the hero of the last round (ProgressionList.RUN_ROUNDS): the Champion.
var is_champion: bool = false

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
	# "hero_side" = the hero and his companion (the boss's attacks hit both).
	add_to_group("hero_side")
	damage_number_color = Color(1, 0.35, 0.3)


## Called by the game manager right after spawning the hero.
func setup(round_num: int, learned_counters: Dictionary) -> void:
	round_number = round_num
	max_health = base_health + health_per_round * (round_num - 1)
	damage = base_damage + damage_per_round * (round_num - 1)
	# The Hero's Oath (harder runs, chosen in the main menu).
	max_health *= 1.0 + Progress.oath_value("hero_health") / 100.0
	damage *= 1.0 + Progress.oath_value("hero_damage") / 100.0
	_potions_left = 1 + int(Progress.oath_value("hero_potions"))
	# The last round: the Champion. Bigger, tougher, golden.
	is_champion = round_num >= ProgressionList.RUN_ROUNDS
	if is_champion:
		max_health *= 1.3
		damage *= 1.15
		base_model_scale = 1.15
		if model:
			model.scale = Vector3.ONE * base_model_scale
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.85, 0.4)
		glow.light_energy = 2.0
		glow.omni_range = 4.0
		glow.position.y = 1.6
		add_child(glow)
	health = max_health
	dodge_chance = minf(0.3 + 0.04 * (round_num - 1), 0.6)
	counters = learned_counters.duplicate()
	_update_gear_visuals()
	var boss := _get_boss()
	if boss:
		boss.slam_started.connect(_on_boss_slam_started)
		boss.claw_started.connect(_on_boss_claw_started)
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
	_lunge_cooldown_left = maxf(_lunge_cooldown_left - delta, 0.0)
	_try_potion()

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

	# Winding up a telegraphed attack: he stands his ground, then it lands.
	if _windup_left > 0.0:
		_windup_left -= delta
		velocity = consume_knockback(delta)
		move_and_slide()
		global_position = Arena.clamp_position(global_position, body_radius)
		if _windup_left <= 0.0:
			_release_windup()
		return
	# Lunging: a fast dash along the strip.
	if _dash_left > 0.0:
		_dash_left -= delta
		velocity = _windup_dir * lunge_distance / LUNGE_DASH_TIME
		move_and_slide()
		global_position = Arena.clamp_position(global_position, body_radius)
		_check_lunge_hit()
		return

	# 2) Counter abilities (they work on their own cooldowns).
	if has_counter("bow"):
		_try_shoot_bow()
	if has_counter("holy_sword"):
		_try_spin_attack()

	# 3) Pick who to hit with the normal sword, walk there and attack.
	var target := _choose_target()
	var desired := Vector3.ZERO
	if target is Boss:
		desired = _fight_boss(target as Boss, speed_mult)
	elif target:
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
		# Too many demons around him: fight his way out of the crowd.
		desired += _crowd_escape() * move_speed * 0.6 * speed_mult
	else:
		# Nothing to fight: walk carefully towards the middle of the arena.
		var to_middle := Vector3(0, 0, -2) - global_position
		to_middle.y = 0.0
		if to_middle.length() > 1.0:
			face_towards(Vector3(0, 0, -2))
			desired = to_middle.normalized() * move_speed * 0.4

	velocity = smooth_move(desired, delta, 9.0) + consume_knockback(delta)
	move_and_slide()
	global_position = Arena.clamp_position(global_position, body_radius)


# ---------------------------------------------------------------- Targeting

## Picks the best demon to hit, with a score: close ones first, but he
## prefers demons he can kill in one blow, guards (their aura protects the
## others), poisoners (unless he has the antidote) and elites. A brute close
## by "taunts" him. In the boss fight only demons right in his way count;
## otherwise he goes for the boss.
func _choose_target() -> Unit:
	var boss := _get_boss()
	var boss_here := boss != null and not boss.is_dead and boss.in_arena
	var search := 3.0 if boss_here else 14.0
	var best: Unit = null
	var best_score := 0.0
	for minion in Minion.all_alive(get_tree()):
		var dist := edge_distance_to(minion)
		if dist > search:
			continue
		# Without a bow he ignores gargoyles unless they are right next to him.
		if minion.is_flying and not has_counter("bow") and dist > 1.0:
			continue
		var score := 1.0 / (dist + 0.6)
		if minion.is_large and dist < 3.5:
			score *= 3.0
		if minion.health <= _sword_damage_against(minion):
			score *= 1.8
		if minion.guard_radius > 0.0:
			score *= 1.5
		if minion.poison_dps > 0.0 and not has_counter("antidote"):
			score *= 1.4
		if minion.is_elite:
			score *= 1.3
		if score > best_score:
			best = minion
			best_score = score
	if best:
		return best
	if boss_here:
		return boss
	return null


## A push away from the crowd when he is surrounded (zero when he isn't).
func _crowd_escape() -> Vector3:
	# With his holy sword spin almost ready, a crowd is exactly what he wants.
	if has_counter("holy_sword") and _spin_cooldown_left < 0.6:
		return Vector3.ZERO
	var push := Vector3.ZERO
	var count := 0
	for minion in Minion.all_alive(get_tree()):
		var away := global_position - minion.global_position
		away.y = 0.0
		var d := away.length()
		if d < 3.5 and d > 0.01:
			push += away / d * (3.5 - d)
			count += 1
	var limit := crowd_limit if health > max_health * 0.4 else crowd_limit - 2
	if count < limit or push.length() < 0.01:
		return Vector3.ZERO
	# Don't back into a wall: steer towards the middle when close to one.
	var to_middle := -global_position
	to_middle.y = 0.0
	var edge := absf(global_position.x) > Arena.ARENA_HALF_SIZE.x - 4.0 or absf(global_position.z) > Arena.ARENA_HALF_SIZE.y - 4.0
	if edge:
		push += to_middle.normalized() * push.length()
	return push.normalized()


# ---------------------------------------------------------------- Boss fight

## Fighting the boss: strike when close, lunge from mid range, and circle
## around him between attacks. Returns how he wants to move.
func _fight_boss(boss: Boss, speed_mult: float) -> Vector3:
	face_towards(boss.global_position)
	var to_boss := boss.global_position - global_position
	to_boss.y = 0.0
	var dir := to_boss.normalized()
	var dist := edge_distance_to(boss)
	# Lunge from a distance when it is ready.
	if _lunge_cooldown_left <= 0.0 and dist > 2.5 and dist < lunge_distance - 1.5:
		_start_windup("lunge", dir)
		return Vector3.ZERO
	if dist <= strike_start_distance and _attack_cooldown_left <= 0.0:
		_start_windup("strike", dir)
		return Vector3.ZERO
	if dist > strike_start_distance:
		return dir * move_speed * speed_mult
	# Waiting for the next attack: circle around the boss, keep a little distance.
	var side := Vector3(-dir.z, 0.0, dir.x) * (1.0 if sin(_time * 0.7) > 0.0 else -1.0)
	var keep := (strike_start_distance * 0.8 - dist)
	return (side * 0.7 - dir * keep).limit_length(1.0) * move_speed * 0.7 * speed_mult


## Starts a telegraphed attack: the warning appears on the floor now, the
## attack happens when the windup is over.
func _start_windup(kind: String, dir: Vector3) -> void:
	_windup_kind = kind
	_windup_dir = dir
	if kind == "strike":
		_windup_left = strike_windup
		_windup_center = global_position + dir * (body_radius + strike_radius * 0.8)
		Effects.spawn_telegraph_circle(get_parent(), _windup_center, strike_radius, strike_windup)
		play_attack_animation(strike_windup)
	else:
		_windup_left = lunge_windup
		_lunge_cooldown_left = lunge_cooldown
		Effects.spawn_telegraph_line(get_parent(), global_position, dir, lunge_distance + 1.0, lunge_width, lunge_windup)
	# He glows while charging up.
	Effects.flash_model(model, Color(1.0, 0.85, 0.4, 0.45), _windup_left)


func _release_windup() -> void:
	if _windup_kind == "spin":
		_do_spin()
		return
	if _windup_kind == "lunge":
		_dash_left = LUNGE_DASH_TIME
		_dash_hit = false
		play_attack_animation(0.05)
		Effects.spawn_puff(get_parent(), global_position, Color(0.5, 0.45, 0.4, 0.5), 8, 0.8)
		return
	_attack_cooldown_left = strike_cooldown
	var hit_boss := false
	for unit in _units_in_circle(_windup_center, strike_radius):
		var dmg := _sword_damage_against(unit) * (strike_damage_mult if unit is Boss else 1.0)
		unit.take_damage(dmg, "hero")
		if unit is Boss:
			hit_boss = true
	Effects.spawn_shockwave(get_parent(), _windup_center, strike_radius * 1.2, Color(1, 0.9, 0.5, 0.8), 0.25)
	Effects.spawn_sparks(get_parent(), _windup_center + Vector3(0, 0.8, 0), Color(1.0, 0.85, 0.5), 18, 6.0, 0.12)
	if hit_boss:
		Effects.hit_stop(get_tree(), 0.06)


func _check_lunge_hit() -> void:
	if _dash_hit:
		return
	var boss := _get_boss()
	if boss and boss.in_arena and not boss.is_dead and edge_distance_to(boss) < lunge_width * 0.5:
		_dash_hit = true
		_dash_left = 0.0
		boss.take_damage(_sword_damage_against(boss) * lunge_damage_mult, "hero")
		Effects.spawn_sparks(get_parent(), boss.global_position + Vector3(0, 1.5, 0), Color(1.0, 0.85, 0.5), 24, 7.0, 0.14)
		Effects.hit_stop(get_tree(), 0.08)


## Every enemy (demons and the boss in the arena) inside a circle.
func _units_in_circle(center: Vector3, radius: float) -> Array[Unit]:
	var found: Array[Unit] = []
	for minion in Minion.all_alive(get_tree()):
		if Vector2(minion.global_position.x - center.x, minion.global_position.z - center.z).length() <= radius + minion.body_radius:
			found.append(minion)
	var boss := _get_boss()
	if boss and boss.in_arena and not boss.is_dead:
		if Vector2(boss.global_position.x - center.x, boss.global_position.z - center.z).length() <= radius + boss.body_radius:
			found.append(boss)
	return found


## Once per round (more with the Hero's Oath), when his health gets low,
## he drinks a potion.
func _try_potion() -> void:
	if _potions_left <= 0 or health > max_health * potion_at_health:
		return
	_potions_left -= 1
	heal(max_health * potion_heal)
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.6, 0), "POTION!", Color(0.4, 1.0, 0.5), 52)
	Effects.spawn_sparks(get_parent(), global_position + Vector3(0, 1.0, 0), Color(0.4, 1.0, 0.5), 20, 4.0, 0.12)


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
	# Against the boss the spin is telegraphed too (a ring around him fills up).
	if boss_close and _windup_left <= 0.0:
		_windup_kind = "spin"
		_windup_left = 0.4
		_windup_center = global_position
		Effects.spawn_telegraph_circle(get_parent(), global_position, radius, 0.4, Color(1.0, 0.95, 0.5))
		Effects.flash_model(model, Color(1.0, 0.95, 0.5, 0.45), 0.4)
		return
	_do_spin()


## The holy sword spin: hits everything around him.
func _do_spin() -> void:
	var level := counter_level("holy_sword")
	var radius := 3.0 + 0.3 * (level - 1)
	var victims := _units_in_circle(global_position, radius)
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

## The boss swipes his claws: sometimes he jumps back out of reach.
func _on_boss_claw_started(from: Vector3, reach: float) -> void:
	if is_dead or _dodge_cooldown_left > 0.0 or _windup_left > 0.0 or _dash_left > 0.0:
		return
	var away := global_position - from
	away.y = 0.0
	if away.length() > reach + body_radius or randf() > dodge_chance * 0.5:
		return
	_dodge_dir = away.normalized() if away.length() > 0.1 else Vector3.BACK
	_dodge_time_left = dodge_duration
	_dodge_cooldown_left = dodge_cooldown
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.3, 0), "dodge", Color(0.8, 0.9, 1.0), 40)


func _on_boss_slam_started(center: Vector3, radius: float) -> void:
	# While winding up an attack he is committed: no dodging (punish him!).
	if is_dead or _dodge_cooldown_left > 0.0 or _windup_left > 0.0 or _dash_left > 0.0:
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
