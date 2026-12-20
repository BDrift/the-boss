class_name Minion
extends Unit
## Shared behaviour for all four troop types (imp, minion, brute, gargoyle).
## Each minion scene in scenes/minions/ uses this script and just sets
## different numbers in the Inspector.
##
## Behaviour: walk (or fly) towards the hero, attack him when close enough.
## Minions push gently away from each other so they don't stack on one spot.
##
## Each troop type has its own ROLE (set with the "Role" numbers in the Inspector):
## - Imp:      SWARM - hits harder the more imps are around it.
## - Minion:   GUARD - troops near a minion take less damage.
## - Brute:    BRUISER - its hits knock the hero away and stagger him.
## - Gargoyle: DIVER - circles the hero in the air and dives in for big hits.
## A role is switched off when its numbers are 0.

## Must match a key in MinionData.INFO ("imp", "minion", "brute", "gargoyle").
## Damage the minion deals is reported to the hero under this name.
@export var minion_type: String = "imp"
@export var move_speed: float = 3.5
@export var damage: float = 5.0
## Attack reach, measured from the minion's edge to the hero's edge.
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

@export_group("Following the boss (horde phase)")
## While the boss (normal form) walks, demons inside his ring follow him at
## this speed (x their own speed). Imps rush after him, brutes hold their
## ground longer (they follow slowly).
@export var follow_speed: float = 1.2

@export_group("Role: Diver (gargoyle)")
## Seconds between dives (0 = no dives, attacks normally).
@export var dive_cooldown: float = 0.0
## A dive hits this many times harder than a normal attack.
@export var dive_damage_mult: float = 2.5
@export var dive_speed: float = 15.0
## How far from the hero it circles while waiting for the next dive.
@export var circle_distance: float = 4.5

## True after the boss has jumped in: surviving troops fight harder (see rally()).
var rallied: bool = false
## Elite demons are bigger and tougher, with a golden glow (see make_elite()).
var is_elite: bool = false
## All demons' damage is multiplied by this. The spawn director lowers it during
## the horde (horde_settings "demon_damage_in_horde") and sets it back to 1
## when the boss transforms.
static var horde_damage_mult: float = 1.0

## The numbers from the Inspector, saved once, so a re-used demon (DemonPool)
## starts fresh before the boss's upgrades are added again.
var _base_stats: Dictionary = {}
var _base_collision_layer: int = 0
var _model_hover: float = 0.0
var _base_collision_mask: int = 0
## The golden ring and glow of an elite, removed when the demon is re-used.
var _elite_fx: Array[Node] = []

# Orders from the boss (horde phase): see obey_order() and haste().
var _haste_left: float = 0.0
var _haste_bonus: float = 0.0
var _order_left: float = 0.0
var _order_speed: float = 1.0
var _order_damage: float = 1.0
var _charging: bool = false
var _next_dive_bonus: float = 1.0
var _wall_left: float = 0.0
var _wall_saved := Vector2.ZERO  # guard_radius and guard_damage_reduction before the shield wall

var _attack_cooldown_left: float = 0.0
var _dive_cooldown_left: float = 0.0
var _boss: Boss
var _circle_dir: float = 1.0
## Where this demon walks inside the boss's group (so they don't all stack on one spot).
var _follow_offset: Vector3 = Vector3.ZERO


func _ready() -> void:
	super()
	add_to_group("minions")
	for stat in ["max_health", "damage", "move_speed", "poison_dps", "poison_duration", "body_radius", "is_flying"]:
		_base_stats[stat] = get(stat)
	if model and "hover_height" in model:
		_model_hover = model.hover_height
	_base_collision_layer = collision_layer
	_base_collision_mask = collision_mask
	_attack_cooldown_left = randf_range(0.0, attack_cooldown)
	_dive_cooldown_left = randf_range(0.5, dive_cooldown)
	_circle_dir = 1.0 if randf() < 0.5 else -1.0
	var angle := randf() * TAU
	_follow_offset = Vector3(cos(angle), 0.0, sin(angle)) * randf_range(1.5, 4.0)
	# PERFORMANCE with 100+ demons on screen:
	# - demons cast no real shadow (the dark blob under their feet is enough;
	#   the sun's shadow had to draw every demon up to 4 extra times),
	# - their animations are updated every 2nd or 3rd frame when the arena is full.
	if model:
		for mesh in model.find_children("*", "GeometryInstance3D", true, false):
			(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if "anim_lod" in model:
			model.anim_lod = true


## Makes a dead demon like new again (DemonPool re-uses it).
func reset_for_reuse() -> void:
	for stat in _base_stats:
		set(stat, _base_stats[stat])
	health = max_health
	is_dead = false
	_move_velocity = Vector3.ZERO
	rallied = false
	is_elite = false
	for fx in _elite_fx:
		if is_instance_valid(fx):
			fx.queue_free()
	_elite_fx.clear()
	base_model_scale = 1.0
	damage_number_color = Color(1, 0.95, 0.8)
	collision_layer = _base_collision_layer
	collision_mask = _base_collision_mask
	scale = Vector3.ONE
	rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	if model:
		model.scale = Vector3.ONE
		model.position = Vector3.ZERO
		if "hover_height" in model:
			model.hover_height = _model_hover
	clear_status_effects()
	_clear_orders()
	_attack_cooldown_left = randf_range(0.0, attack_cooldown)
	_dive_cooldown_left = randf_range(0.5, dive_cooldown)


func _finish_death() -> void:
	DemonPool.give_back(self)


# ---------------------------------------------------------------- Orders

## The boss's War Roar: faster for a while ("bonus" 0.4 = 40 % faster).
func haste(bonus: float, seconds: float) -> void:
	if is_dead:
		return
	_haste_bonus = bonus
	_haste_left = seconds
	Effects.spawn_sparks(get_parent(), global_position + Vector3(0, 0.6, 0), Color(1, 0.3, 0.2), 5, 3.0, 0.1)


## A short order from the boss (horde phase, keys 1-4). Each type does its own thing:
## - Imps SWARM: faster and fiercer for 5 seconds.
## - Minions SHIELD WALL: their guard aura gets twice as big and twice as strong for 6 seconds.
## - Brutes CHARGE: storm at the hero at triple speed; the first hit sends him flying.
## - Gargoyles DIVE: all dive at once, with extra hard hits.
func obey_order() -> void:
	if is_dead:
		return
	match minion_type:
		"imp":
			_order_left = 5.0
			_order_speed = 1.6
			_order_damage = 1.3
		"minion":
			if _wall_left <= 0.0:
				_wall_saved = Vector2(guard_radius, guard_damage_reduction)
			_wall_left = 6.0
			guard_radius = maxf(_wall_saved.x, 2.0) * 2.0
			guard_damage_reduction = minf(_wall_saved.y * 2.0, 0.6)
		"brute":
			_order_left = 2.5
			_order_speed = 3.0
			_charging = true
		"gargoyle":
			_dive_cooldown_left = 0.0
			_next_dive_bonus = 1.5
	cheer(randf() * 0.1)


## War Drums (boss, R): every demon storms the hero, faster and fiercer.
## Gargoyles dive at once. Brutes hit like a charge.
func storm(seconds: float) -> void:
	if is_dead:
		return
	_order_left = maxf(_order_left, seconds)
	_order_speed = maxf(_order_speed, 2.0)
	_order_damage = maxf(_order_damage, 1.3)
	if minion_type == "brute":
		_charging = true
	if dive_cooldown > 0.0:
		_dive_cooldown_left = 0.0
	cheer(randf() * 0.15)


func _update_orders(delta: float) -> void:
	if _haste_left > 0.0:
		_haste_left -= delta
		if _haste_left <= 0.0:
			_haste_bonus = 0.0
	if _order_left > 0.0:
		_order_left -= delta
		if _order_left <= 0.0:
			_order_speed = 1.0
			_order_damage = 1.0
			_charging = false
	if _wall_left > 0.0:
		_wall_left -= delta
		if _wall_left <= 0.0:
			guard_radius = _wall_saved.x
			guard_damage_reduction = _wall_saved.y


func _clear_orders() -> void:
	_haste_left = 0.0
	_haste_bonus = 0.0
	_order_left = 0.0
	_order_speed = 1.0
	_order_damage = 1.0
	_charging = false
	_next_dive_bonus = 1.0
	if _wall_left > 0.0:
		guard_radius = _wall_saved.x
		guard_damage_reduction = _wall_saved.y
	_wall_left = 0.0


## Speed after slows, War Roar and orders.
func _speed_mult() -> float:
	return (1.0 - slow_amount) * (1.0 + _haste_bonus) * _order_speed


## All living demons in the arena. Asked for hundreds of times per frame
## (every demon looks at its neighbours), so the list is made once per frame.
static var _alive_cache: Array[Minion] = []
static var _alive_cache_frame: int = -1

static func all_alive(tree: SceneTree) -> Array[Minion]:
	var frame := Engine.get_physics_frames()
	if frame != _alive_cache_frame:
		_alive_cache_frame = frame
		_alive_cache.clear()
		_grid.clear()
		_guards.clear()
		for node in tree.get_nodes_in_group("minions"):
			var m := node as Minion
			if m and not m.is_dead:
				_alive_cache.append(m)
				# Also sort every demon into a grid of 2 x 2 m cells, so a demon
				# only has to look at the few demons in the cells around it.
				var cell := Vector2i(floori(m.global_position.x / GRID_CELL), floori(m.global_position.z / GRID_CELL))
				if _grid.has(cell):
					_grid[cell].append(m)
				else:
					_grid[cell] = [m]
				if m.guard_radius > 0.0:
					_guards.append(m)
	return _alive_cache


## PERFORMANCE: the grid. Looking at EVERY other demon from every demon is
## 140 x 140 = 19600 checks per frame; with the grid it is a few dozen.
const GRID_CELL := 2.0
static var _grid: Dictionary = {}
static var _guards: Array[Minion] = []


## Living demons within "radius" meters of "pos" (fast, uses the grid).
static func near(tree: SceneTree, pos: Vector3, radius: float) -> Array[Minion]:
	all_alive(tree)
	var found: Array[Minion] = []
	var reach := ceili(radius / GRID_CELL)
	var center := Vector2i(floori(pos.x / GRID_CELL), floori(pos.z / GRID_CELL))
	var radius_sq := radius * radius
	for x in range(center.x - reach, center.x + reach + 1):
		for z in range(center.y - reach, center.y + reach + 1):
			var cell = _grid.get(Vector2i(x, z))
			if cell == null:
				continue
			for m in cell:
				var dx: float = m.global_position.x - pos.x
				var dz: float = m.global_position.z - pos.z
				if dx * dx + dz * dz <= radius_sq:
					found.append(m)
	return found


## Called by the boss right after summoning, to apply upgrades the boss has picked.
func apply_boss_bonuses(boss: Boss) -> void:
	_boss = boss
	max_health *= 1.0 + (boss.bonus("troop_health") + boss.bonus(minion_type + "_health")) / 100.0
	health = max_health
	damage *= 1.0 + (boss.bonus("troop_damage") + boss.bonus(minion_type + "_damage")) / 100.0
	move_speed *= boss.mult("troop_speed")
	poison_dps *= boss.mult("minion_poison")
	# Rule-breakers and evolutions (upgrade_list.gd):
	if boss.bonus(minion_type + "_poison") > 0.0:
		poison_dps += boss.bonus(minion_type + "_poison")
		poison_duration = maxf(poison_duration, 3.0)
	if boss.bonus(minion_type + "_wings") > 0.0 and not is_flying:
		is_flying = true
		if model and "hover_height" in model:
			model.hover_height = maxf(model.hover_height, 0.9)
	if boss.bonus(minion_type + "_evolved") > 0.0:
		_make_evolved()


## Evolved demons (an evolution card) are bigger and glow in their own colour.
const EVOLVED_GLOW := {"imp": Color(1.0, 0.45, 0.1), "minion": Color(0.4, 1.0, 0.3), "brute": Color(1.0, 0.25, 0.15), "gargoyle": Color(0.5, 0.55, 1.0)}

func _make_evolved() -> void:
	base_model_scale *= 1.18
	if model:
		model.scale = Vector3.ONE * base_model_scale
	var glow := OmniLight3D.new()
	glow.light_color = EVOLVED_GLOW.get(minion_type, Color(1, 0.5, 0.2))
	glow.light_energy = 1.2
	glow.omni_range = 2.0 + body_radius
	glow.position.y = 1.0
	add_child(glow)
	_elite_fx.append(glow)


## Called when the boss lands: the troops that are still alive cheer and fight harder.
func rally(damage_bonus: float, speed_bonus: float) -> void:
	if rallied or is_dead:
		return
	rallied = true
	damage *= 1.0 + damage_bonus
	move_speed *= 1.0 + speed_bonus
	if model:
		var tween := model.create_tween()
		tween.tween_property(model, "scale", Vector3(1.2, 1.2, 1.2) * base_model_scale, 0.12)
		tween.tween_property(model, "scale", Vector3.ONE * base_model_scale, 0.2)


## The demons cheer for their boss (rage full, boss lands): two quick hops.
func cheer(delay: float = 0.0) -> void:
	if model == null or is_dead:
		return
	var tween := model.create_tween()
	tween.tween_interval(delay)
	for i in 2:
		tween.tween_property(model, "position:y", 0.55, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(model, "position:y", 0.0, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Turns this demon into an ELITE: more health and damage, bigger, golden glow.
func make_elite(health_mult: float, damage_mult: float, size: float) -> void:
	if is_elite or is_dead:
		return
	is_elite = true
	max_health *= health_mult
	health = max_health
	damage *= damage_mult
	body_radius *= size
	base_model_scale *= size
	damage_number_color = Color(1, 0.85, 0.3)
	if model:
		model.scale = Vector3.ONE * base_model_scale
	# Golden ring at the feet and a warm glow.
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.75
	torus.outer_radius = 0.9
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.78, 0.25)
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.scale = Vector3(body_radius * 1.4, 0.05, body_radius * 1.4)
	ring.position.y = 0.05
	add_child(ring)
	_elite_fx.append(ring)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.7, 0.25)
	glow.light_energy = 1.5
	glow.omni_range = 2.5 + body_radius
	glow.position.y = 1.2
	add_child(glow)
	_elite_fx.append(glow)
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.5 + body_radius, 0), "ELITE", Color(1, 0.8, 0.3), 40)


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	update_status_effects(delta)
	_update_orders(delta)
	_attack_cooldown_left = maxf(_attack_cooldown_left - delta, 0.0)

	_dive_cooldown_left = maxf(_dive_cooldown_left - delta, 0.0)

	var hero := _pick_target()
	var desired := Vector3.ZERO
	if _is_following(hero):
		desired = _follow_boss()
	elif is_large and DuelSettings.enabled() and hero != null and not hero.is_dead:
		# DUEL TEST: a brute is a moving obstacle. It lumbers to a spot on the
		# hero's flank, plants itself, glares, then moves again. Steer the fight
		# into its ring and it smashes the hero (that opens him up for you).
		face_towards(hero.global_position)
		desired = _duel_brute_move(hero, delta)
		_show_brute_zone()
		if edge_distance_to(hero) <= DuelSettings.current().brute_reach and _attack_cooldown_left <= 0.0:
			_attack(hero)
			# After a smash it stays planted a moment (no sliding away mid-swing).
			_brute_walking = false
			_brute_phase_left = maxf(_brute_phase_left, 1.0)
	elif hero != null and not hero.is_dead:
		face_towards(hero.global_position)
		if dive_cooldown > 0.0:
			desired = _diver_movement(hero)
		elif edge_distance_to(hero) > attack_range:
			desired = (hero.global_position - global_position)
			desired.y = 0.0
			desired = desired.normalized() * move_speed * _speed_mult()
		elif _attack_cooldown_left <= 0.0:
			_attack(hero)

	velocity = smooth_move(desired, delta, 8.0) + _separation_push() * 2.0 + consume_knockback(delta)
	move_and_slide()
	global_position = Arena.clamp_position(global_position, body_radius)


## DUEL brute: walking or planted, and for how long still.
var _brute_walking: bool = false
var _brute_phase_left: float = 0.0
var _brute_spot: Vector3 = Vector3.ZERO
var _brute_side: float = 1.0
var _brute_glare_done: bool = false


## Walk a short way to a new spot near the hero, then plant and glare.
## Returns the velocity it wants this frame.
func _duel_brute_move(hero: Unit, delta: float) -> Vector3:
	var duel := DuelSettings.current()
	_brute_phase_left -= delta
	if _brute_phase_left <= 0.0:
		_brute_walking = not _brute_walking
		if _brute_walking:
			_brute_phase_left = randf_range(duel.brute_walk_seconds.x, duel.brute_walk_seconds.y)
			# A spot on the hero's left or right flank, a bit outside its reach,
			# so the hero ends up between the brute and the boss more often.
			if randf() < 0.4:
				_brute_side = -_brute_side
			var from_hero := global_position - hero.global_position
			from_hero.y = 0.0
			if from_hero.length() < 0.1:
				from_hero = Vector3.FORWARD
			var flank := from_hero.normalized().rotated(Vector3.UP, _brute_side * randf_range(0.5, 1.1))
			_brute_spot = Arena.clamp_position(hero.global_position + flank
				* (duel.brute_stand_distance + body_radius + hero.body_radius), body_radius + 0.5)
		else:
			_brute_phase_left = randf_range(duel.brute_plant_seconds.x, duel.brute_plant_seconds.y)
			_brute_glare_done = false
			# Plants itself: a heavy stomp with dust and a small thud.
			Effects.spawn_puff(get_parent(), global_position + Vector3(0, 0.2, 0), Color(0.42, 0.36, 0.33, 0.5), 10, 1.0)
			Effects.spawn_shockwave(get_parent(), Vector3(global_position.x, 0.05, global_position.z), 1.8,
				Color(1.0, 0.6, 0.25, 0.6), 0.3)
			Effects.add_trauma(get_viewport(), 0.06)
	if not _brute_walking:
		# While planted it swells up and glows once: a "come here" glare.
		if not _brute_glare_done and _brute_phase_left < 1.2 and model != null:
			_brute_glare_done = true
			var pump := model.create_tween()
			pump.tween_property(model, "scale", Vector3.ONE * base_model_scale * 1.1, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			pump.tween_property(model, "scale", Vector3.ONE * base_model_scale, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
			Effects.flash_model(model, Color(1.0, 0.45, 0.15, 0.5), 0.25)
		return Vector3.ZERO
	var to_spot := _brute_spot - global_position
	to_spot.y = 0.0
	if to_spot.length() < 0.4:
		_brute_phase_left = 0.0
		return Vector3.ZERO
	return to_spot.normalized() * move_speed * duel.brute_walk_speed * _speed_mult()


## DUEL TEST: a faint ring on the floor shows how far a brute reaches.
## It glows brightest while the brute is planted.
var _brute_zone: MeshInstance3D
func _show_brute_zone() -> void:
	if _brute_zone == null:
		_brute_zone = MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.94
		torus.outer_radius = 1.0
		torus.rings = 40
		_brute_zone.mesh = torus
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.6, 0.2, 0.35)
		_brute_zone.material_override = mat
		_brute_zone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_brute_zone)
	var reach := DuelSettings.current().brute_reach + body_radius + 0.4
	_brute_zone.scale = Vector3(reach, 0.05, reach)
	_brute_zone.position.y = 0.06
	_brute_zone.visible = true
	var mat := _brute_zone.material_override as StandardMaterial3D
	var target_alpha := 0.2 if _brute_walking else 0.45
	mat.albedo_color.a = lerpf(mat.albedo_color.a, target_alpha, 0.1)


## True while this demon follows the boss: he is walking (normal form), it is
## inside his ring, and it is not already fighting (close to the hero).
## Orders (charge, swarm...) and dives always go for the hero.
func _is_following(hero: Unit) -> bool:
	if _boss == null or not _boss.is_leading() or _charging or _order_left > 0.0:
		return false
	if global_position.distance_to(_boss.global_position) > _boss.follow_radius:
		return false
	return hero == null or hero.is_dead or edge_distance_to(hero) > 2.5


## Walk with the boss: to a spot a little ahead of him, each demon its own spot.
func _follow_boss() -> Vector3:
	var ahead := _boss.velocity
	ahead.y = 0.0
	var goal := _boss.global_position + ahead * 0.5 + _follow_offset
	var to_goal := goal - global_position
	to_goal.y = 0.0
	if to_goal.length() < 0.4:
		return Vector3.ZERO
	face_towards(goal)
	var speed := move_speed * follow_speed * _speed_mult()
	return to_goal.normalized() * speed * minf(to_goal.length() / 1.5, 1.0)


## Who to go for: the hero, unless his companion (elite rounds) is closer
## AND within a few meters - then she gets torn apart first.
func _pick_target() -> Unit:
	var hero := get_tree().get_first_node_in_group("hero") as Unit
	for companion in get_tree().get_nodes_in_group("companions"):
		var c := companion as Unit
		if c.is_dead:
			continue
		var d := global_position.distance_to(c.global_position)
		if d < 4.0 and (hero == null or hero.is_dead or d < global_position.distance_to(hero.global_position)):
			return c
	return hero


func _attack(hero: Unit, damage_mult: float = 1.0) -> void:
	_attack_cooldown_left = attack_cooldown
	var as_hero := hero as Hero
	if as_hero:
		as_hero.incoming_from = global_position
		# Habit "Brute Wary": he may sidestep a brute's blow.
		if is_large and as_hero.try_sidestep(global_position):
			play_attack_animation(0.15)
			return
		# COMBO: a gargoyle diving on a POISONED hero hits twice as hard.
		if dive_cooldown > 0.0 and damage_mult > 1.0 and as_hero.is_poisoned():
			damage_mult *= 2.0
			as_hero.combo_text("TOXIC DIVE!", Color(0.5, 1.0, 0.4))
	hero.take_damage(damage * damage_mult * _order_damage * _swarm_multiplier() * horde_damage_mult, minion_type)
	if poison_dps > 0.0:
		hero.apply_poison(poison_dps * horde_damage_mult, poison_duration, minion_type)
	# Crippling Blows upgrade: brute hits slow the hero.
	if minion_type == "brute" and _boss and _boss.bonus("brute_slow") > 0.0:
		hero.apply_slow(_boss.bonus("brute_slow") / 100.0, 2.0)
	# Bruiser role: knock the hero away and stagger him.
	if hit_knockback > 0.0:
		var away := hero.global_position - global_position
		away.y = 0.0
		# A charging brute (the boss's order) hits twice as hard and stops charging.
		var charge_mult := 2.2 if _charging else 1.0
		hero.apply_knockback(away.normalized() * hit_knockback * charge_mult)
		# COMBO: brutes knock the hero DOWN - and imps punish a hero on the ground.
		if as_hero and hit_stagger > 0.0:
			if DuelSettings.enabled():
				as_hero.brute_hit()
			else:
				as_hero.knock_down()
		if _charging:
			_charging = false
			_order_left = 0.0
			_order_speed = 1.0
			Effects.spawn_shockwave(get_parent(), hero.global_position, 2.5, Color(1, 0.6, 0.3, 0.8), 0.3)
			Effects.add_trauma(get_viewport(), 0.25)
	play_attack_animation(0.15)


## Swarm role: +X % damage for every other imp close by.
func _swarm_multiplier() -> float:
	if swarm_bonus_per_ally <= 0.0:
		return 1.0
	var allies := 0
	for m in near(get_tree(), global_position, swarm_radius):
		if m != self and m.minion_type == minion_type:
			allies += 1
	return 1.0 + minf(allies * swarm_bonus_per_ally, swarm_bonus_max)


## Diver role: circle the hero at a distance, then dive straight at him.
func _diver_movement(hero: Unit) -> Vector3:
	var to_hero := hero.global_position - global_position
	to_hero.y = 0.0
	var dist := to_hero.length()
	var dir := to_hero / maxf(dist, 0.01)
	if _dive_cooldown_left <= 0.0:
		# Diving: fast, straight at the hero. Hit him, then fly back up.
		if edge_distance_to(hero) <= attack_range + 0.2:
			_attack(hero, dive_damage_mult * _next_dive_bonus)
			_next_dive_bonus = 1.0
			_dive_cooldown_left = dive_cooldown
			apply_knockback(-dir * 8.0)
			return Vector3.ZERO
		return dir * dive_speed * _speed_mult()
	# Waiting: circle around him, keeping circle_distance away.
	var side := Vector3(-dir.z, 0.0, dir.x) * _circle_dir
	var keep := (dist - circle_distance) * 0.8
	return (side * move_speed * 0.8 + dir * keep).limit_length(move_speed)


## Guard role: troops close to a living guard (a Minion) take less damage.
func _modify_incoming_damage(amount: float, _source: String, _is_poison: bool) -> float:
	all_alive(get_tree())
	for guard in _guards:
		if guard == self or guard.is_dead or guard.guard_radius <= 0.0:
			continue
		if guard.global_position.distance_to(global_position) < guard.guard_radius:
			return amount * (1.0 - guard.guard_damage_reduction)
	return amount


## Pushes away from other minions that are too close (flyers only avoid flyers).
func _separation_push() -> Vector3:
	var push := Vector3.ZERO
	# Only demons in the cells around us can be close enough to push.
	for m in near(get_tree(), global_position, body_radius + 1.6):
		if m == self or m.is_flying != is_flying:
			continue
		var away := global_position - m.global_position
		away.y = 0.0
		var min_dist := body_radius + m.body_radius
		var dist := away.length()
		if dist < min_dist and dist > 0.001:
			push += away / dist * (min_dist - dist)
		elif dist <= 0.001:
			push += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	return push


func _on_death() -> void:
	# Exploding demons (Exploding Imps, Living Bombs): blow up and hurt the hero if he is close.
	if _boss and _boss.bonus(minion_type + "_explode") > 0.0:
		Effects.spawn_ring(get_parent(), global_position, 2.0, Color(1, 0.5, 0.1, 0.7), 0.3)
		Effects.spawn_sparks(get_parent(), global_position + Vector3(0, 0.5, 0), Color(1, 0.6, 0.1), 24, 6.0, 0.15)
		var hero := get_tree().get_first_node_in_group("hero") as Unit
		if hero and not hero.is_dead and global_position.distance_to(hero.global_position) < 2.0 + hero.body_radius:
			hero.take_damage(_boss.bonus(minion_type + "_explode"), minion_type)
	super()
