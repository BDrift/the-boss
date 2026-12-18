class_name Hero
extends Unit
## The hero: an AI that comes in through the door to kill the boss.
## - Walks towards the boss, but first fights troops that get in his way
##   (brutes "taunt" him, so he hits those first).
## - His sword hits everything in a wide arc in front of him (cleave).
## - Sometimes dodges out of the boss's ground slam, brute charges and bloaters.
## - Smart: picks the most dangerous demon, breaks out when surrounded,
##   avoids walls, and protects his companion (see _choose_target, _smart_steer).
## - Gets stronger every round (see setup()).
## - Uses the counters he has learned (see hero_counters.gd for the list).
## Distances and speeds are in meters.

## A demon hit put a MARK on him, or the boss's Reap used them up (see "Marks" below).
signal marks_changed(marks: float)
## One of his learned counters just did something (the memory sigil above him flashes).
signal counter_triggered(counter: String)
## A Reap pushed his health past a scar line (75 %, 50 %, 25 %).
signal scarred(index: int)

@export_group("Base stats (round 1)")
@export var base_health: float = 8400.0
@export var base_damage: float = 16.0
@export var move_speed: float = 5.5
@export var attack_range: float = 0.9
@export var attack_cooldown: float = 0.6
@export_group("Cleave")
@export var cleave_half_angle: float = 75.0
@export var cleave_reach: float = 1.6
@export var cleave_damage_fraction: float = 0.75
## The hero mows down the horde: his hits do this many times more damage to demons (not to the boss).
@export var damage_vs_troops: float = 3.0
@export_group("Scaling per round")
@export var health_per_round: float = 2800.0
## Extra health that grows with the round squared (round 5: +4x, round 12: +121x this).
@export var health_growth: float = 336.0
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
## Extra damage taken after his companion died this round (0.2 = +20 %).
var grief: float = 0.0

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
	# The marks ring at his feet and his memory sigils above his head.
	var view := HeroMemoryView.new()
	view.name = "MemoryView"
	add_child(view)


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
	# Later heroes grow faster (the boss collects more and more cards during a run).
	max_health = (base_health + health_per_round * (round_num - 1) + health_growth * pow(round_num - 1, 2)) * health_mult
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
	_heavy_cooldown_left = maxf(_heavy_cooldown_left - delta, 0.0)
	_update_marks(delta)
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

	if _heavy_windup_left > 0.0:
		_update_heavy_strike(delta)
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
			if target is Boss and _heavy_cooldown_left <= 0.0:
				_start_heavy_strike(target)
				return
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

	velocity = _smart_steer(desired, delta) + consume_knockback(delta)
	move_and_slide()
	global_position = Arena.clamp_position(global_position, body_radius)


## SMART TARGETING: every demon close by gets a score. Dangerous types
## (THREAT below), wounded ones (easy kills), and demons attacking his
## companion score higher; far away ones score lower. He fights the best one.
const THREAT := {"imp": 1.0, "minion": 1.4, "gargoyle": 1.2, "brute": 2.2, "hellhound": 1.8,
	"spitter": 2.4, "bloater": 0.6, "shade": 2.0}
## How far (meters) he looks for demons to fight. Ranged spitters count from further away.
const LOOK_RANGE := 4.5
## How much he wants to fight the boss (compare THREAT), and from how far (meters).
const BOSS_THREAT := 4.0
const BOSS_LOOK_RANGE := 9.0
## His sword hits the boss this much harder than his base damage (the boss is in the fight all round).
const DAMAGE_VS_BOSS := 1.5
const RANGED_LOOK_RANGE := 9.0


func _choose_target() -> Unit:
	var best: Unit = null
	var best_score := 0.0
	var buddy := get_tree().get_first_node_in_group("companion") as Unit
	if buddy and buddy.is_dead:
		buddy = null
	for node in Minion.all_alive(get_tree()):
		var minion := node as Minion
		if minion.is_dead or not minion.visible:
			continue
		var dist := edge_distance_to(minion)
		var look := RANGED_LOOK_RANGE if minion.shoot_cooldown > 0.0 else LOOK_RANGE
		if dist > look:
			continue
		if minion.is_flying and not has_counter("bow") and dist > 1.0:
			continue
		var score: float = THREAT.get(minion.minion_type, 1.0)
		score *= 1.6 - 0.6 * minion.health / maxf(minion.max_health, 1.0)  # finish wounded ones
		if minion.evolved:
			score *= 1.4
		if buddy and Arena.meters(minion.global_position, buddy.global_position) < 2.5:
			score *= 2.0  # protect the companion
		score /= 1.0 + dist * 0.5
		if score > best_score:
			best_score = score
			best = minion
	# The boss is in the arena the whole round, and he is the real enemy:
	# close by, the hero goes for him over most demons.
	var boss := _get_boss()
	if boss and not boss.is_dead and boss.in_arena:
		var boss_dist := edge_distance_to(boss)
		if boss_dist < BOSS_LOOK_RANGE:
			var boss_score := BOSS_THREAT / (1.0 + boss_dist * 0.35)
			if boss_score > best_score:
				return boss
		if best == null:
			return boss
	return best


## SMART MOVEMENT: called every frame with the wanted velocity (pixels/s).
## - Surrounded? Break out towards the side with the fewest demons.
## - A bloater close by? Step away from it (he hits it from a distance instead).
## - Near a wall or corner? Drift back towards the open middle.
func _smart_steer(desired: Vector2, delta: float) -> Vector2:
	_think_left -= delta
	if _think_left <= 0.0:
		_think_left = 0.15
		_plan_escape()
	var px := Arena.PX
	var speed := move_speed * (1.0 - slow_amount) * px
	if _escape_dir != Vector2.ZERO:
		desired = desired * 0.3 + _escape_dir * speed
	if _bloater_away != Vector2.ZERO:
		desired += _bloater_away * speed * 0.8
	var half := Arena.half_size()
	var edge := Vector2(
		maxf(absf(global_position.x) - (half.x - 3.0 * px), 0.0) * signf(global_position.x),
		maxf(absf(global_position.y) - (half.y - 3.0 * px), 0.0) * signf(global_position.y))
	if edge != Vector2.ZERO:
		desired -= edge.normalized() * speed * 0.5
	return desired.limit_length(speed * 1.1)


var _think_left: float = 0.0
var _escape_dir: Vector2 = Vector2.ZERO
var _bloater_away: Vector2 = Vector2.ZERO
var _was_surrounded: bool = false


func _plan_escape() -> void:
	_escape_dir = Vector2.ZERO
	_bloater_away = Vector2.ZERO
	# Count demons in 12 directions around him.
	var sectors: Array[int] = []
	sectors.resize(12)
	sectors.fill(0)
	var close := 0
	for node in Minion.all_alive(get_tree()):
		var m := node as Minion
		if m.is_dead or not m.visible:
			continue
		var offset := m.global_position - global_position
		var dist := offset.length() / Arena.PX
		if m.explode_damage > 0.0 and dist < m.explode_radius + 1.0:
			_bloater_away -= offset.normalized()
			_try_danger_dodge(-offset.normalized(), 0.5)
		if m.order == "charge" and dist < 5.0:
			_try_danger_dodge(offset.orthogonal().normalized() * (1.0 if randf() < 0.5 else -1.0), 0.6)
		if dist > 3.0:
			continue
		close += 1
		var sector := int(fposmod(offset.angle(), TAU) / TAU * 12.0) % 12
		sectors[sector] += 1
	if _bloater_away != Vector2.ZERO:
		_bloater_away = _bloater_away.normalized()
	# Surrounded: most directions are blocked. Find the emptiest side and go there.
	var blocked := 0
	for s in sectors:
		if s > 0:
			blocked += 1
	var surrounded := close >= 8 and blocked >= 8
	if surrounded:
		var best := 0
		for i in 12:
			var load_here: int = sectors[i] + sectors[(i + 1) % 12] + sectors[(i + 11) % 12]
			var load_best: int = sectors[best] + sectors[(best + 1) % 12] + sectors[(best + 11) % 12]
			if load_here < load_best:
				best = i
		_escape_dir = Vector2.from_angle((best + 0.5) / 12.0 * TAU)
		if not _was_surrounded:
			# Breaking out: a dodge roll through the gap if he has it.
			if _try_danger_dodge(_escape_dir, 1.0):
				Effects.spawn_text(get_parent(), global_position + Vector2(0, -2.5 * Arena.PX), "BREAK OUT!", Color(0.8, 0.9, 1.0), 40)
	_was_surrounded = surrounded


## Dodge roll in "dir" if it is ready, with "chance" x his dodge chance. Returns true if he rolled.
func _try_danger_dodge(dir: Vector2, chance: float) -> bool:
	if _dodge_cooldown_left > 0.0 or _dodge_time_left > 0.0 or _stagger_left > 0.0:
		return false
	if randf() > dodge_chance * chance * 2.0:
		return false
	_dodge_dir = dir.normalized()
	_dodge_time_left = dodge_duration
	_dodge_cooldown_left = dodge_cooldown
	return true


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
	elif target is Boss:
		dmg *= DAMAGE_VS_BOSS
	if target.is_large and target is Minion and has_counter("hammer"):
		dmg *= 1.5 + 0.5 * counter_level("hammer")
		_remember("hammer")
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
	_remember("holy_sword")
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
	if counters.has("bow"):
		_remember("bow")
	Arrow.shoot(get_parent(), global_position + Vector2(0, -1.0 * Arena.PX), best, damage * damage_vs_troops * (1.3 + 0.4 * (level - 1)))


func _modify_incoming_damage(amount: float, source: String, is_poison: bool) -> float:
	amount *= 1.0 + grief
	# Synergies: a poisoned (Pestilence) or staggered (Wrecking Crew) hero takes more damage.
	var the_boss := _get_boss()
	if the_boss and not is_poison:
		if is_poisoned():
			amount *= the_boss.mult("poisoned_vuln")
		if is_staggered():
			amount *= the_boss.mult("stagger_vuln")
	if source == "hellhound" and has_counter("spear"):
		amount *= maxf(0.6 - 0.12 * (counter_level("spear") - 1), 0.35)
		_remember("spear")
	if source == "shade" and has_counter("lantern"):
		amount *= maxf(0.6 - 0.12 * (counter_level("lantern") - 1), 0.35)
		_remember("lantern")
	if (source == "spitter" or source == "bloater") and has_counter("fire_ward"):
		amount *= maxf(0.5 - 0.1 * (counter_level("fire_ward") - 1), 0.3)
		_remember("fire_ward")
	if is_poison and has_counter("antidote"):
		amount *= 0.25 / counter_level("antidote")
		_remember("antidote")
	if source == "boss" and has_counter("shield"):
		var level := counter_level("shield")
		var parry_chance := minf(0.2 + 0.08 * (level - 1), 0.5)
		if randf() < parry_chance:
			Effects.spawn_text(get_parent(), global_position + Vector2(0, -2.5 * Arena.PX), "PARRY!", Color(0.5, 0.7, 1.0))
			_remember("shield")
			var boss := _get_boss()
			if boss:
				boss.stun(0.8)
			return 0.0
		amount *= maxf(0.8 - 0.1 * (level - 1), 0.5)
	return amount


func fear(from: Vector2, duration: float) -> void:
	_cancel_heavy_strike()
	_fear_from = from
	_fear_time_left = duration
	_dodge_time_left = 0.0
	Effects.spawn_text(get_parent(), global_position + Vector2(0, -2.5 * Arena.PX), "FEAR!", Color(0.8, 0.5, 1.0), 56)


## Stops the hero from moving and attacking for "duration" seconds (brute hits).
func stagger(duration: float) -> void:
	if unstoppable:
		return
	_cancel_heavy_strike()
	if _stagger_left <= 0.0:
		Effects.spawn_text(get_parent(), global_position + Vector2(0, -2.3 * Arena.PX), "staggered", Color(1, 0.7, 0.3), 36)
	_stagger_left = maxf(_stagger_left, duration)


func _on_boss_slam_started(center: Vector2, radius: float) -> void:
	if is_dead or _dodge_cooldown_left > 0.0 or _heavy_windup_left > 0.0 or _stagger_left > 0.0:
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
	# He saves it for a crowd, or uses it sooner when he is hurt.
	if near < 4 and not (near >= 2 and health < max_health * 0.6):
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


# ---------------------------------------------------------------- Marks (the new core fight)
## Every demon hit puts MARKS on the hero (a brute smash more than an imp scratch).
## Each mark fades MARK_LIFE seconds after it was put on him.
## The boss's REAP uses up all marks for bonus damage, and with EXECUTE_AT
## marks or more it becomes an EXECUTION (see boss.gd).
## So: the demons PRIME him, the boss DETONATES.

## How much one hit of each demon adds (imps hit often, so each hit adds less).
const MARK_WEIGHT := {"imp": 0.35, "minion": 0.6, "gargoyle": 1.2, "brute": 2.0, "hellhound": 1.0,
	"spitter": 0.6, "bloater": 2.0, "shade": 1.0}
const MARK_LIFE := 4.0
const MAX_MARKS := 10.0
const EXECUTE_AT := 6.0
## His health lines that leave a SCAR when a Reap breaks through them.
const SCAR_LINES := [0.75, 0.5, 0.25]

## Each mark: {"source": demon type, "w": weight, "t": seconds left}.
var _marks: Array = []
var _scars_taken: int = 0


func mark_count() -> float:
	var total := 0.0
	for m in _marks:
		total += m["w"]
	return minf(total, MAX_MARKS)


func can_be_executed() -> bool:
	return mark_count() >= EXECUTE_AT


func add_mark(source: String, weight: float) -> void:
	if is_dead or not active or weight <= 0.0:
		return
	_marks.append({"source": source, "w": weight, "t": MARK_LIFE})
	# Never more than MAX_MARKS: the oldest marks drop off.
	while mark_count() >= MAX_MARKS and _marks.size() > 1 and _sum_weights() - _marks[0]["w"] >= MAX_MARKS:
		_marks.pop_front()
	marks_changed.emit(mark_count())


func _sum_weights() -> float:
	var total := 0.0
	for m in _marks:
		total += m["w"]
	return total


func _update_marks(delta: float) -> void:
	if _marks.is_empty():
		return
	var before := _marks.size()
	for m in _marks:
		m["t"] -= delta
	_marks = _marks.filter(func(m): return m["t"] > 0.0)
	if _marks.size() != before:
		marks_changed.emit(mark_count())


## The Reap takes all marks. Returns {"count": marks, "by_source": {demon type: marks}}.
func consume_marks() -> Dictionary:
	var by_source := {}
	var count := mark_count()
	var total := _sum_weights()
	for m in _marks:
		by_source[m["source"]] = by_source.get(m["source"], 0.0) + m["w"] * count / maxf(total, 0.001)
	_marks.clear()
	marks_changed.emit(0.0)
	return {"count": count, "by_source": by_source}


## Demon hits add marks (poison ticks don't).
func take_damage(amount: float, source: String, is_poison: bool = false) -> void:
	super(amount, source, is_poison)
	if not is_poison and MARK_WEIGHT.has(source) and amount > 0.0:
		add_mark(source, MARK_WEIGHT[source])


## THE REAP lands on the hero. "base" is the boss's own part. "bonus_by_source" is the
## extra damage the marks gave, per demon type (so the hero learns from the demons
## that primed him, not only from the boss). Returns the damage dealt (0 = parried).
func take_reap(base: float, bonus_by_source: Dictionary, execution: bool) -> float:
	if is_dead:
		return 0.0
	var dealt_base := _modify_incoming_damage(base, "boss", false)
	if dealt_base <= 0.0:
		return 0.0  # Parried by the shield.
	var parts := {"boss": dealt_base}
	var vuln := (dealt_base / maxf(base, 0.001))
	for source in bonus_by_source:
		parts[source] = parts.get(source, 0.0) + float(bonus_by_source[source]) * vuln
	# A Reap during his heavy wind-up is a PUNISH: he is interrupted and takes extra.
	var punish := _heavy_windup_left > 0.0
	var total := 0.0
	for source in parts:
		if punish:
			parts[source] *= 1.5
		total += parts[source]
	var before := health / max_health
	health = maxf(health - total, 0.0)
	for source in parts:
		damaged.emit(parts[source], source)
	health_changed.emit(health, max_health)
	_hit_pop()
	Effects.flash_model(model)
	var color := Color(1.0, 0.78, 0.25) if execution else damage_number_color
	Effects.spawn_damage_number(get_parent(), global_position + Vector2(0, -(1.6 + body_radius * 1.6) * Arena.PX), total, color)
	if punish:
		_cancel_heavy_strike()
		stagger(1.0)
		Effects.spawn_text(get_parent(), global_position + Vector2(0, -3.0 * Arena.PX), "PUNISHED!", Color(1, 0.55, 0.2), 54)
	# Scar lines: a Reap that breaks through 75 / 50 / 25 % leaves a scar.
	var after := health / max_health
	while _scars_taken < SCAR_LINES.size() and before > SCAR_LINES[_scars_taken] and after <= SCAR_LINES[_scars_taken] and health > 0.0:
		scarred.emit(_scars_taken)
		_scars_taken += 1
	if health <= 0.0:
		die()
	return total


func scars_taken() -> int:
	return _scars_taken


# ---------------------------------------------------------------- The heavy strike (vs the boss)
## When the hero fights the BOSS, every few seconds he winds up a big two-handed
## strike. A red cone shows where it will land: DASH OUT of it. Reap him during the
## wind-up and he is PUNISHED (interrupted, +50 % damage).
const HEAVY_WINDUP := 0.7
const HEAVY_COOLDOWN := 4.5
const HEAVY_DAMAGE_MULT := 3.5
const HEAVY_REACH := 2.8
const HEAVY_HALF_ANGLE := 65.0

var _heavy_cooldown_left: float = 2.5
var _heavy_windup_left: float = 0.0
var _heavy_dir: Vector2 = Vector2.DOWN
var _telegraph: Node2D


func is_winding_up() -> bool:
	return _heavy_windup_left > 0.0


func _start_heavy_strike(target: Unit) -> void:
	_heavy_dir = (target.global_position - global_position).normalized()
	if _heavy_dir == Vector2.ZERO:
		_heavy_dir = facing
	_heavy_windup_left = HEAVY_WINDUP * (0.85 if round_number >= 8 else 1.0)
	_heavy_cooldown_left = maxf(HEAVY_COOLDOWN - 0.15 * (round_number - 1), 2.8)
	face_towards(global_position + _heavy_dir * Arena.PX)
	play_attack_animation(_heavy_windup_left)
	_telegraph = _Telegraph.new()
	_telegraph.dir = _heavy_dir
	_telegraph.reach = (HEAVY_REACH + body_radius) * Arena.PX
	_telegraph.half_angle = deg_to_rad(HEAVY_HALF_ANGLE)
	_telegraph.total = _heavy_windup_left
	_telegraph.position = global_position
	get_parent().add_child(_telegraph)


func _update_heavy_strike(delta: float) -> void:
	_heavy_windup_left -= delta
	velocity = consume_knockback(delta)
	move_and_slide()
	global_position = Arena.clamp_position(global_position, body_radius)
	if is_instance_valid(_telegraph):
		_telegraph.position = global_position
	if _heavy_windup_left > 0.0:
		return
	_heavy_windup_left = 0.0
	if is_instance_valid(_telegraph):
		_telegraph.queue_free()
	Effects.spawn_slash(get_parent(), global_position, _heavy_dir, HEAVY_REACH + body_radius, HEAVY_HALF_ANGLE, Color(1, 0.4, 0.3))
	Effects.shake_camera(get_viewport(), 0.15, 0.15)
	var boss := _get_boss()
	if boss == null or boss.is_dead or not boss.in_arena:
		return
	var to_boss := boss.global_position - global_position
	var in_reach := edge_distance_to(boss) <= HEAVY_REACH
	var in_cone := to_boss.length() < 5.0 or _heavy_dir.dot(to_boss.normalized()) >= cos(deg_to_rad(HEAVY_HALF_ANGLE))
	if in_reach and in_cone and not boss.is_dashing():
		boss.take_damage(damage * HEAVY_DAMAGE_MULT, "hero")
		boss.apply_knockback(to_boss.normalized() * 8.0)
		Effects.hit_stop(get_tree(), 0.08)
		Effects.spawn_text(get_parent(), boss.global_position + Vector2(0, -4.0 * Arena.PX), "CRUSHING BLOW", Color(1, 0.35, 0.3), 52)
	else:
		Effects.spawn_text(get_parent(), global_position + Vector2(0, -2.6 * Arena.PX), "missed", Color(0.75, 0.75, 0.8), 34)


func _cancel_heavy_strike() -> void:
	_heavy_windup_left = 0.0
	if is_instance_valid(_telegraph):
		_telegraph.queue_free()


## The red cone on the ground during the wind-up. It fills up as the strike comes.
class _Telegraph extends Node2D:
	var dir: Vector2 = Vector2.DOWN
	var reach: float = 100.0
	var half_angle: float = 1.0
	var total: float = 0.7
	var _t: float = 0.0

	func _ready() -> void:
		z_index = -1

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _cone(r: float) -> PackedVector2Array:
		var pts := PackedVector2Array([Vector2.ZERO])
		var a0 := dir.angle() - half_angle
		for i in 17:
			var a := a0 + 2.0 * half_angle * i / 16.0
			pts.append(Vector2.from_angle(a) * r)
		return pts

	func _draw() -> void:
		var p := clampf(_t / maxf(total, 0.01), 0.0, 1.0)
		draw_colored_polygon(_cone(reach), Color(0.85, 0.08, 0.1, 0.16))
		draw_colored_polygon(_cone(reach * p), Color(1.0, 0.15, 0.1, 0.32 + 0.25 * p))
		var outline := _cone(reach)
		outline.append(Vector2.ZERO)
		draw_polyline(outline, Color(1, 0.3, 0.2, 0.85), 2.0)


# ---------------------------------------------------------------- Memory (visible counters)
## Flashes the sigil of a counter that just did something (at most once a second each).
var _remember_cooldowns: Dictionary = {}


func _remember(counter: String) -> void:
	if not counters.has(counter) and not innate.has(counter):
		return
	var now := Time.get_ticks_msec()
	if now - int(_remember_cooldowns.get(counter, -10000)) < 1000:
		return
	_remember_cooldowns[counter] = now
	counter_triggered.emit(counter)
