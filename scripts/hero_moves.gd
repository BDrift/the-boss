class_name HeroMoves
## THE HERO'S EXTRA DUEL ATTACKS (Knight phase 2, Archer, Priest).
## hero.gd starts and ends every attack; this file only does what is special
## for each one: its red warning, what happens when it lands, and its effects.
## All numbers are in data/duel_settings.tres. Which hero type uses which
## attack is in hero_types.gd.
##
## Every attack works the same way:
##   start()   -> the warning appears on the floor, he winds up
##   release() -> the attack happens, then hero._pattern_done() (combo / OPEN!)

const RED := Color(1.0, 0.15, 0.08)


## The windup time, shorter when he is ENRAGED.
static func wt(hero: Hero, base: float) -> float:
	if hero.duel_phase >= 3:
		return base * DuelSettings.current().enraged_windup_mult
	return base


## Damage scales with his round (like his sword).
static func dmg(hero: Hero, base: float) -> float:
	return base * hero.damage / maxf(hero.base_damage, 1.0)


## Starts one of the attacks in this file. Returns false if "kind" isn't one.
static func start(hero: Hero, kind: String, dir: Vector3) -> bool:
	var duel := DuelSettings.current()
	var parent := hero.get_parent()
	var pos := hero.global_position
	match kind:
		"chain_strike":
			hero._chain_step = 0
			_chain_windup(hero)
		"shield_charge":
			hero._windup_left = wt(hero, duel.charge_windup)
			Effects.spawn_telegraph_line(parent, pos, dir, duel.charge_length, duel.charge_width, hero._windup_left, RED)
			_crouch(hero)
		"shield_throw":
			hero._windup_left = wt(hero, duel.throw_windup)
			Effects.spawn_telegraph_line(parent, pos, dir, duel.throw_range, 1.5, hero._windup_left, RED)
			hero.play_attack_animation(hero._windup_left)
		"piercing_shot", "triple_shot":
			hero._windup_left = wt(hero, duel.shot_windup * (1.15 if kind == "triple_shot" else 1.0))
			hero._shot_dirs.clear()
			var spread := deg_to_rad(duel.triple_spread_degrees)
			for angle in ([0.0] if kind == "piercing_shot" else [-spread, 0.0, spread]):
				var shot_dir := dir.rotated(Vector3.UP, angle)
				hero._shot_dirs.append(shot_dir)
				Effects.spawn_telegraph_line(parent, pos, shot_dir, duel.shot_length, duel.shot_width, hero._windup_left, RED)
			hero.play_attack_animation(hero._windup_left)
		"disengage":
			hero._windup_left = wt(hero, duel.disengage_windup)
			hero._windup_center = pos
			Effects.spawn_telegraph_circle(parent, pos, duel.disengage_radius, hero._windup_left, RED)
			_crouch(hero)
		"arrow_rain", "light_rain":
			_start_rain(hero, kind)
		"holy_ring":
			hero._windup_left = wt(hero, duel.ring_windup)
			Effects.spawn_telegraph_circle(parent, pos, 2.6, hero._windup_left, RED)
			Effects.spawn_sparks(parent, pos + Vector3(0, 1.4, 0), Color(1.0, 0.9, 0.5), 20, 2.5, 0.1)
			_raise_arms(hero)
		"heal_sigil":
			hero._windup_left = wt(hero, 0.8)
			var away := -dir
			hero._windup_center = Arena.clamp_position(pos + away * 3.0, 1.5)
			Effects.spawn_telegraph_circle(parent, hero._windup_center, 1.6, hero._windup_left, Color(1.0, 0.85, 0.35))
			_raise_arms(hero)
		_:
			return false
	return true


## The attack lands. Returns false if "kind" isn't one of these.
static func release(hero: Hero, kind: String) -> bool:
	var duel := DuelSettings.current()
	var parent := hero.get_parent()
	var pos := hero.global_position
	var color: Color = HeroTypes.INFO[hero.hero_type]["color"]
	match kind:
		"chain_strike":
			var heavy := hero._chain_step >= 2
			var reach := duel.chain_range + (0.8 if heavy else 0.0)
			var arc := 150.0 if heavy else 100.0
			var amount := duel.chain_heavy_damage if heavy else duel.chain_damage
			var hits := 0
			for unit in units_in_cone(hero, pos, hero._windup_dir, reach, arc):
				hits += 1
				_hit(hero, unit, dmg(hero, amount), pos, 8.0 if heavy else 3.0)
			Effects.spawn_claw_slash(parent, pos + Vector3(0, 1.0, 0), atan2(hero._windup_dir.x, hero._windup_dir.z),
				reach, color.lightened(0.3), -1.0 if hero._chain_step == 1 else 1.0, arc)
			hero.play_attack_animation(0.05)
			if heavy:
				Effects.spawn_ground_cracks(parent, pos + hero._windup_dir * reach * 0.6, reach * 0.5, 6)
				Effects.add_trauma(hero.get_viewport(), 0.3)
				hero._pattern_done()
			else:
				hero._chain_step += 1
				_chain_windup(hero)
		"shield_charge":
			hero._dash_left = 0.38
			hero._dash_speed = duel.charge_length / 0.38
			hero._dash_damage = dmg(hero, duel.charge_damage)
			hero._dash_width = duel.charge_width
			hero._dash_pattern = true
			hero._dash_hit = false
			if hero.model:
				hero.model.scale = Vector3.ONE * hero.base_model_scale
			Effects.spawn_puff(parent, pos, Color(0.5, 0.45, 0.4, 0.55), 12, 1.1)
			Effects.add_trauma(hero.get_viewport(), 0.12)
		"shield_throw":
			var shield := Boomerang.new()
			shield.hero = hero
			shield.dir = hero._windup_dir
			parent.add_child(shield)
			shield.global_position = pos + Vector3(0, 1.1, 0)
			hero.shield_out = true
			Effects.spawn_text(parent, pos + Vector3(0, 3.2, 0), "NO SHIELD!", Color(1.0, 0.9, 0.4), 50)
			hero._pattern_done()
		"piercing_shot", "triple_shot":
			for shot_dir in hero._shot_dirs:
				_fire_arrow(hero, pos, shot_dir)
			hero.play_attack_animation(0.05)
			hero._pattern_done()
		"disengage":
			var center := hero._windup_center
			for unit in hero._units_in_circle(center, duel.disengage_radius):
				_hit(hero, unit, dmg(hero, duel.disengage_damage), center, 7.0, true)
			Effects.spawn_impact(parent, center + Vector3(0, 0.5, 0), Color(1.0, 0.55, 0.2), 1.3)
			Effects.spawn_ground_cracks(parent, center, duel.disengage_radius * 0.8, 6)
			var boss := hero._get_boss()
			var away := hero.global_position - (boss.global_position if boss else hero.global_position + hero._windup_dir)
			away.y = 0.0
			away = away.normalized() if away.length() > 0.1 else -hero._windup_dir
			hero._leap_from = pos
			hero._leap_to = Arena.clamp_position(pos + away * duel.disengage_distance, hero.body_radius)
			hero._leap_left = Hero.LEAP_TIME
			hero._leap_kind = "disengage"
			if hero.model:
				hero.model.scale = Vector3.ONE * hero.base_model_scale
		"arrow_rain", "light_rain":
			hero._pattern_done()
		"holy_ring":
			var ring := HolyRing.new()
			ring.hero = hero
			parent.add_child(ring)
			ring.global_position = Vector3(pos.x, 0.0, pos.z)
			Effects.spawn_light_flash(parent, pos + Vector3(0, 1.5, 0), Color(1.0, 0.9, 0.55), 6.0, 9.0, 0.5)
			Effects.spawn_light_beam(parent, pos, 1.0, Color(1.0, 0.9, 0.6, 0.6), 0.5, false)
			hero._pattern_done()
		"heal_sigil":
			var sigil := HealSigil.new()
			sigil.hero = hero
			parent.add_child(sigil)
			sigil.global_position = hero._windup_center
			hero._sigil = sigil
			hero._sigil_cooldown_left = duel.sigil_cooldown
			hero._pattern_done()
		_:
			return false
	return true


# ---------------------------------------------------------------- Helpers

static func _chain_windup(hero: Hero) -> void:
	var duel := DuelSettings.current()
	var heavy := hero._chain_step >= 2
	var boss := hero._get_boss()
	if boss:
		hero._windup_dir = hero._dir_to(boss)
		hero.face_towards(boss.global_position, true)
	hero._windup_kind = "chain_strike"
	hero._windup_left = wt(hero, duel.chain_heavy_windup if heavy else duel.chain_quick_windup)
	Effects.spawn_telegraph_cone(hero.get_parent(), hero.global_position, atan2(hero._windup_dir.x, hero._windup_dir.z),
		duel.chain_range + (0.8 if heavy else 0.0), 150.0 if heavy else 100.0, hero._windup_left,
		Color(0.85, 0.05, 0.05) if heavy else RED)
	if heavy:
		Effects.spawn_text(hero.get_parent(), hero.global_position + Vector3(0, 2.8, 0), "HEAVY!", Color(1.0, 0.3, 0.2), 50)
		_crouch(hero)
	hero.play_attack_animation(hero._windup_left)
	Effects.flash_model(hero.model, Color(1.0, 0.85, 0.4, 0.45), hero._windup_left)


## Light Rain / Arrow Rain: several circles around you that land one after another.
static func _start_rain(hero: Hero, kind: String) -> void:
	var duel := DuelSettings.current()
	var center := hero.aim_point()
	var points: Array[Vector3] = [center]
	var tries := 0
	while points.size() < duel.rain_circles and tries < 60:
		tries += 1
		var p := center + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(1.6, duel.rain_spread)
		p = Arena.clamp_position(p, duel.rain_radius)
		var free := true
		for q in points:
			if q.distance_to(p) < duel.rain_radius * 1.6:
				free = false
		if free:
			points.append(p)
	var windup := wt(hero, duel.rain_windup)
	var step := 0.13
	hero._windup_left = windup + step * (points.size() - 1)
	var parent := hero.get_parent()
	for i in points.size():
		var land_in := windup + step * i
		Effects.spawn_telegraph_circle(parent, points[i], duel.rain_radius, land_in, RED)
		hero.get_tree().create_timer(land_in, false).timeout.connect(_rain_land.bind(hero, points[i], kind))
	_raise_arms(hero)


static func _rain_land(hero: Hero, point: Vector3, kind: String) -> void:
	if not is_instance_valid(hero) or hero.is_dead:
		return
	var duel := DuelSettings.current()
	var parent := hero.get_parent()
	var holy := kind == "light_rain"
	var color := Color(1.0, 0.9, 0.55, 0.75) if holy else Color(0.75, 1.0, 0.6, 0.7)
	Effects.spawn_light_beam(parent, point, duel.rain_radius * 0.55, color, 0.3, true)
	Effects.spawn_shockwave(parent, point, duel.rain_radius * 1.3, Color(color, 0.9), 0.3)
	Effects.spawn_sparks(parent, point + Vector3(0, 0.3, 0), color, 12, 5.0, 0.09)
	Effects.spawn_light_flash(parent, point + Vector3(0, 1.0, 0), color, 3.0, 4.5, 0.25)
	if not holy:
		# Arrows sticking out of the floor for a moment.
		for k in 4:
			var start := point + Vector3(randf_range(-0.8, 0.8), 6.0, randf_range(-0.8, 0.8))
			Effects.spawn_streak(parent, start, start - Vector3(randf_range(-0.6, 0.6), 6.0, 0.3), Color(0.85, 1.0, 0.7, 0.8), 0.06, 0.25)
	for unit in hero._units_in_circle(point, duel.rain_radius):
		_hit(hero, unit, dmg(hero, duel.rain_damage), point, 3.0, true)


static func _fire_arrow(hero: Hero, pos: Vector3, dir: Vector3) -> void:
	var duel := DuelSettings.current()
	var parent := hero.get_parent()
	var start := pos + Vector3(0, 1.2, 0) + dir * 0.6
	var end := start + dir * duel.shot_length
	Effects.spawn_streak(parent, start, end, Color(0.7, 1.0, 0.55, 0.9), 0.14, 0.35)
	Effects.spawn_streak(parent, start, end, Color(1.0, 1.0, 1.0, 0.8), 0.04, 0.2)
	Effects.spawn_light_flash(parent, start, Color(0.7, 1.0, 0.55), 3.0, 4.0, 0.2)
	for unit in units_in_line(hero, pos, dir, duel.shot_length, duel.shot_width):
		_hit(hero, unit, dmg(hero, duel.shot_damage), pos, 4.0, true)


## Hits one unit: the boss gets the big effects, demons just get hurt.
## ranged = a dash/parry only DODGES it (no stun on the hero).
static func _hit(hero: Hero, unit: Unit, amount: float, from: Vector3, push: float, ranged: bool = false) -> void:
	hero.hit_is_ranged = ranged
	var health_before := unit.health
	unit.take_damage(amount, "hero")
	hero.hit_is_ranged = false
	var away := unit.global_position - from
	away.y = 0.0
	unit.apply_knockback(away.normalized() * push if away.length() > 0.1 else hero._windup_dir * push)
	if unit is Boss and unit.health < health_before:
		Effects.spawn_impact(hero.get_parent(), unit.global_position + Vector3(0, 1.6, 0), Color(1.0, 0.75, 0.4), 1.0)
		Effects.hit_stop(hero.get_tree(), 0.06)
		Effects.add_trauma(hero.get_viewport(), 0.22)


## Enemies (demons and the boss) in a cone in front of "pos".
static func units_in_cone(hero: Hero, pos: Vector3, dir: Vector3, reach: float, arc_degrees: float) -> Array[Unit]:
	var found: Array[Unit] = []
	for unit in hero._units_in_circle(pos, reach):
		var to := unit.global_position - pos
		to.y = 0.0
		if to.length() < hero.body_radius + unit.body_radius or rad_to_deg(dir.angle_to(to)) <= arc_degrees / 2.0:
			found.append(unit)
	return found


## Enemies in a strip from "pos" along "dir".
static func units_in_line(hero: Hero, pos: Vector3, dir: Vector3, length: float, width: float) -> Array[Unit]:
	var found: Array[Unit] = []
	var mid := pos + dir * length * 0.5
	for unit in hero._units_in_circle(mid, length * 0.5 + 1.0):
		var to := unit.global_position - pos
		to.y = 0.0
		var along := to.dot(dir)
		var side := (to - dir * along).length()
		if along > -unit.body_radius and along < length + unit.body_radius and side < width * 0.5 + unit.body_radius:
			found.append(unit)
	return found


static func _crouch(hero: Hero) -> void:
	if hero.model:
		var crouch := hero.model.create_tween()
		crouch.tween_property(hero.model, "scale", Vector3(1.12, 0.8, 1.12) * hero.base_model_scale, hero._windup_left * 0.8)


static func _raise_arms(hero: Hero) -> void:
	if hero.model:
		var grow := hero.model.create_tween()
		grow.tween_property(hero.model, "scale", Vector3(0.92, 1.12, 0.92) * hero.base_model_scale, hero._windup_left * 0.7)
		grow.tween_property(hero.model, "scale", Vector3.ONE * hero.base_model_scale, 0.12)


## The red areas right now, as [center, radius] pairs (the automatic test
## uses this to dodge). Lines are a row of circles.
static func danger_zones(hero: Hero) -> Array:
	var duel := DuelSettings.current()
	var zones: Array = []
	var pos := hero.global_position
	if hero._windup_left <= 0.0 and hero._leap_left <= 0.0 and hero._dash_left <= 0.0:
		return zones
	match hero._windup_kind:
		"sweep": zones.append([pos + hero._windup_dir * 1.6, duel.sweep_range * 0.75])
		"spin_pattern": zones.append([pos, duel.spin_radius])
		"leap": zones.append([hero._windup_center, duel.leap_radius])
		"chain_strike": zones.append([pos + hero._windup_dir * 1.4, duel.chain_range * 0.8])
		"disengage": zones.append([hero._windup_center, duel.disengage_radius])
		"holy_ring": zones.append([pos, 2.6])
		"arrow_rain", "light_rain":
			zones.append([hero.aim_point(), duel.rain_spread])
		"shield_charge", "shield_throw", "piercing_shot", "triple_shot":
			var dirs: Array = hero._shot_dirs if hero._windup_kind.ends_with("shot") else [hero._windup_dir]
			var length := duel.charge_length if hero._windup_kind == "shield_charge" else duel.shot_length
			for d in dirs:
				var k := 1.0
				while k < length:
					zones.append([pos + (d as Vector3) * k, 1.3])
					k += 1.5
	return zones


## Props for the hero types (until there are real models): a bow and a quiver
## for the archer, a glowing halo for the priest.
static func add_props(hero: Hero) -> void:
	if hero.model == null:
		return
	var color: Color = HeroTypes.INFO[hero.hero_type]["color"]
	if hero.hero_type == "archer":
		var bow := MeshInstance3D.new()
		bow.mesh = Effects._arc_mesh(0.75, 0.05, 150.0)
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color(0.45, 0.28, 0.12)
		wood.cull_mode = BaseMaterial3D.CULL_DISABLED
		wood.emission_enabled = true
		wood.emission = color * 0.35
		bow.material_override = wood
		bow.name = "BowProp"
		hero.model.add_child(bow)
		bow.position = Vector3(-0.45, 1.15, 0.15)
		bow.rotation = Vector3(0.0, 0.0, PI / 2.0)
		var quiver := MeshInstance3D.new()
		var tube := CylinderMesh.new()
		tube.top_radius = 0.12
		tube.bottom_radius = 0.1
		tube.height = 0.7
		quiver.mesh = tube
		var leather := StandardMaterial3D.new()
		leather.albedo_color = Color(0.3, 0.18, 0.1)
		quiver.material_override = leather
		hero.model.add_child(quiver)
		quiver.position = Vector3(0.15, 1.35, -0.3)
		quiver.rotation = Vector3(0.35, 0.0, 0.25)
	elif hero.hero_type == "priest":
		var halo := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.28
		torus.outer_radius = 0.34
		torus.rings = 32
		halo.mesh = torus
		halo.material_override = Effects.glow_material(Color(1.0, 0.85, 0.4, 0.9))
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.name = "HaloProp"
		hero.model.add_child(halo)
		halo.position = Vector3(0, 2.25, 0)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.85, 0.5)
		light.light_energy = 1.2
		light.omni_range = 3.0
		hero.model.add_child(light)
		light.position = Vector3(0, 2.2, 0)


# ================================================================ Moving things

## SHIELD THROW: the knight's shield flies out and comes back like a boomerang.
## It can hit you on the way out AND on the way back.
class Boomerang extends Node3D:
	var hero: Hero
	var dir: Vector3 = Vector3.FORWARD
	var _t: float = 0.0
	var _start: Vector3
	var _hit_out := false
	var _hit_back := false
	var _mesh: MeshInstance3D
	var _last: Vector3

	func _ready() -> void:
		_start = global_position
		_last = global_position
		_mesh = MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.5
		disc.bottom_radius = 0.5
		disc.height = 0.1
		_mesh.mesh = disc
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color(0.6, 0.65, 0.75)
		steel.metallic = 0.6
		steel.roughness = 0.3
		steel.emission_enabled = true
		steel.emission = Color(0.4, 0.6, 1.0)
		steel.emission_energy_multiplier = 0.8
		_mesh.material_override = steel
		add_child(_mesh)
		var light := OmniLight3D.new()
		light.light_color = Color(0.55, 0.75, 1.0)
		light.light_energy = 1.5
		light.omni_range = 3.0
		add_child(light)

	func _physics_process(delta: float) -> void:
		var duel := DuelSettings.current()
		var total := duel.throw_flight_seconds
		_t += delta
		if not is_instance_valid(hero) or hero.is_dead:
			queue_free()
			return
		var half := total * 0.5
		var far := _start + dir * duel.throw_range
		var back := _t > half
		if not back:
			var f := ease(_t / half, 0.5)
			global_position = _start.lerp(far, f)
		else:
			var f := ease(clampf((_t - half) / half, 0.0, 1.0), 2.0)
			global_position = far.lerp(hero.global_position + Vector3(0, 1.1, 0), f)
		_mesh.rotation.y += 22.0 * delta
		Effects.spawn_streak(get_parent(), _last, global_position, Color(0.55, 0.75, 1.0, 0.6), 0.35, 0.22)
		_last = global_position
		var boss := hero._get_boss()
		if boss and boss.is_targetable() and not (_hit_back if back else _hit_out):
			var flat := Vector2(boss.global_position.x - global_position.x, boss.global_position.z - global_position.z)
			if flat.length() < boss.body_radius + 0.6:
				if back:
					_hit_back = true
				else:
					_hit_out = true
				HeroMoves._hit(hero, boss, HeroMoves.dmg(hero, duel.throw_damage), global_position, 4.0, true)
		if _t >= total:
			hero.shield_out = false
			Effects.spawn_sparks(get_parent(), global_position, Color(0.6, 0.8, 1.0), 10, 3.0, 0.08)
			queue_free()


## HOLY RING: a ring of light grows out from the priest. It hits you when it
## passes you - unless you DASH through it at that moment.
class HolyRing extends Node3D:
	var hero: Hero
	var radius: float = 0.6
	var _done := false
	var _glow: MeshInstance3D
	var _danger: MeshInstance3D
	var _glow_mesh: TorusMesh
	var _danger_mesh: TorusMesh
	var _boss_was_outside := false

	func _ready() -> void:
		add_to_group("holy_ring")
		_glow_mesh = TorusMesh.new()
		_glow_mesh.rings = 64
		_glow_mesh.ring_segments = 8
		_glow = MeshInstance3D.new()
		_glow.mesh = _glow_mesh
		_glow.material_override = Effects.glow_material(Color(1.0, 0.88, 0.5, 0.85))
		_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_glow.scale = Vector3(1, 0.35, 1)
		_glow.position.y = 0.35
		add_child(_glow)
		_danger_mesh = TorusMesh.new()
		_danger_mesh.rings = 64
		_danger_mesh.ring_segments = 6
		_danger = MeshInstance3D.new()
		_danger.mesh = _danger_mesh
		# A see-through glowing band (not a solid red stripe): the floor shows through.
		_danger.material_override = Effects.glow_material(Color(1.4, 0.22, 0.08, 0.5))
		_danger.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_danger.scale = Vector3(1, 0.04, 1)
		_danger.position.y = 0.06
		add_child(_danger)
		_update_meshes()

	func _update_meshes() -> void:
		var w := DuelSettings.current().ring_width
		_glow_mesh.inner_radius = maxf(radius - w * 0.25, 0.05)
		_glow_mesh.outer_radius = radius + w * 0.25
		_danger_mesh.inner_radius = maxf(radius - w * 0.5, 0.05)
		_danger_mesh.outer_radius = radius + w * 0.5

	func _physics_process(delta: float) -> void:
		var duel := DuelSettings.current()
		if _done:
			return
		var before := radius
		radius += duel.ring_speed * delta
		_update_meshes()
		if randf() < 0.5:
			var a := randf() * TAU
			Effects.spawn_sparks(get_parent(), global_position + Vector3(sin(a), 0.3, cos(a)) * radius, Color(1.0, 0.9, 0.5), 3, 2.0, 0.07)
		var boss: Boss = null
		if is_instance_valid(hero):
			boss = hero._get_boss()
		if boss and boss.is_targetable():
			var d := Vector2(boss.global_position.x - global_position.x, boss.global_position.z - global_position.z).length()
			# The ring passes the boss right now.
			if before < d and radius >= d:
				if boss._dash_left > 0.0 or boss.is_parrying():
					Effects.spawn_text(get_parent(), boss.global_position + Vector3(0, 4.5, 0), "THROUGH!", Color(0.6, 0.9, 1.0), 56)
					Effects.spawn_sparks(get_parent(), boss.global_position + Vector3(0, 1.5, 0), Color(0.7, 0.9, 1.0), 16, 4.0, 0.1)
				elif is_instance_valid(hero) and not hero.is_dead:
					HeroMoves._hit(hero, boss, HeroMoves.dmg(hero, duel.ring_damage), global_position, 7.0, true)
		if radius >= duel.ring_max_radius:
			_done = true
			# Fade out by shrinking the band to nothing.
			var tween := create_tween()
			tween.tween_property(self, "scale", Vector3(1.06, 0.01, 1.06), 0.25)
			tween.tween_callback(queue_free)


## HEALING SIGIL: the priest's golden sigil on the floor. It heals him every
## second until you break it (hit it with your attacks). Breaking it STAGGERS
## him: punish!
class HealSigil extends Unit:
	var hero: Hero
	var _ring: MeshInstance3D
	var _beam: MeshInstance3D
	var _beam_box: BoxMesh
	var _spark_time: float = 0.0

	func _init() -> void:
		max_health = DuelSettings.current().sigil_health
		body_radius = 1.0
		collision_layer = 0
		collision_mask = 0
		damage_number_color = Color(1.0, 0.9, 0.5)

	func _ready() -> void:
		super()
		add_to_group("hero_side")
		add_to_group("hero_sigil")
		var gold := Color(1.0, 0.8, 0.3, 0.6)
		var disc := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.3
		cyl.bottom_radius = 1.3
		cyl.height = 0.02
		disc.mesh = cyl
		disc.material_override = Effects.glow_material(Color(1.0, 0.7, 0.25, 0.14))
		disc.position.y = 0.04
		add_child(disc)
		_ring = MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 1.05
		torus.outer_radius = 1.2
		torus.rings = 6
		torus.ring_segments = 4
		_ring.mesh = torus
		_ring.material_override = Effects.glow_material(gold)
		_ring.scale = Vector3(1, 0.1, 1)
		_ring.position.y = 0.08
		add_child(_ring)
		var inner := MeshInstance3D.new()
		var tri := TorusMesh.new()
		tri.inner_radius = 0.55
		tri.outer_radius = 0.65
		tri.rings = 3
		tri.ring_segments = 4
		inner.mesh = tri
		inner.material_override = Effects.glow_material(gold)
		inner.scale = Vector3(1, 0.1, 1)
		inner.position.y = 0.1
		_ring.add_child(inner)
		var pillar := MeshInstance3D.new()
		var col := CylinderMesh.new()
		col.top_radius = 0.15
		col.bottom_radius = 0.5
		col.height = 3.5
		col.cap_top = false
		col.cap_bottom = false
		pillar.mesh = col
		pillar.material_override = Effects.glow_material(Color(1.0, 0.9, 0.55, 0.12))
		pillar.position.y = 1.75
		add_child(pillar)
		_beam_box = BoxMesh.new()
		_beam_box.size = Vector3(0.12, 0.12, 1.0)
		_beam = MeshInstance3D.new()
		_beam.mesh = _beam_box
		_beam.material_override = Effects.glow_material(Color(1.0, 0.9, 0.5, 0.6))
		_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_beam)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.8, 0.4)
		light.light_energy = 2.0
		light.omni_range = 4.5
		light.position.y = 1.0
		add_child(light)
		Effects.spawn_light_beam(get_parent(), global_position, 1.2, Color(1.0, 0.9, 0.55, 0.7), 0.5, false)
		Effects.spawn_text(get_parent(), global_position + Vector3(0, 3.0, 0), "HEALING SIGIL - BREAK IT!", Color(1.0, 0.85, 0.4), 52)

	func _physics_process(delta: float) -> void:
		if is_dead:
			return
		_ring.rotation.y += 1.6 * delta
		if not is_instance_valid(hero) or hero.is_dead:
			die()
			return
		hero.heal(hero.max_health * DuelSettings.current().sigil_heal_per_second * delta)
		# A golden thread from the sigil to the priest.
		var from := global_position + Vector3(0, 1.0, 0)
		var to := hero.global_position + Vector3(0, 1.2, 0)
		var length := from.distance_to(to)
		_beam.visible = length > 0.3
		if _beam.visible:
			_beam_box.size = Vector3(0.1, 0.1, length)
			_beam.global_position = (from + to) / 2.0
			_beam.look_at(to, Vector3.UP)
		_spark_time -= delta
		if _spark_time <= 0.0:
			_spark_time = 0.25
			Effects.spawn_sparks(get_parent(), to, Color(0.6, 1.0, 0.6), 3, 1.5, 0.07)

	func _on_death() -> void:
		var parent := get_parent()
		Effects.spawn_impact(parent, global_position + Vector3(0, 0.6, 0), Color(1.0, 0.85, 0.4), 1.6)
		Effects.spawn_text(parent, global_position + Vector3(0, 3.2, 0), "SIGIL BROKEN!", Color(1.0, 0.9, 0.5), 62)
		if is_instance_valid(hero) and not hero.is_dead:
			hero.stagger(1.4)
			Effects.spawn_open_burst(parent, hero.global_position)
		queue_free()
