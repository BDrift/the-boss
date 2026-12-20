class_name Effects

## The normal game speed (1.0). The automatic test raises it to run faster.
## Hit-stop and slow motion always return to this speed.
static var base_time_scale: float = 1.0
## Very simple placeholder visual effects, made from code so they need no files.
## Replace these later with real particles if you want.


## A flat coloured disc on the ground that fades out. Used for the ground slam,
## the hero's spin attack, and so on.
static func spawn_ring(parent: Node, pos: Vector3, radius: float, color: Color, duration: float = 0.4) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.05
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	# The inside is see-through; a bright edge shows exactly where it reaches.
	mat.albedo_color = Color(color, color.a * 0.16)
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	ring.global_position = pos + Vector3(0, 0.05, 0)
	var edge_mesh := TorusMesh.new()
	edge_mesh.inner_radius = radius * 0.93
	edge_mesh.outer_radius = radius
	edge_mesh.rings = 48
	var edge_mat := mat.duplicate() as StandardMaterial3D
	edge_mat.albedo_color = Color(color.lightened(0.25), minf(color.a * 2.2, 1.0))
	edge_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var edge := MeshInstance3D.new()
	edge.mesh = edge_mesh
	edge.material_override = edge_mat
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	edge.scale = Vector3(1, 0.05, 1)
	ring.add_child(edge)
	var tween := ring.create_tween().set_parallel(true)
	tween.tween_property(mat, "albedo_color:a", 0.0, duration)
	tween.tween_property(edge_mat, "albedo_color:a", 0.0, duration)
	tween.chain().tween_callback(ring.queue_free)


## A floating text (like "PARRY!" or a damage number) that rises and fades.
## In the game it becomes a screen "callout" (see callouts.gd): no pile-ups,
## colour by meaning, never on top of the hero.
static func spawn_text(parent: Node, pos: Vector3, text: String, color: Color = Color.WHITE, size: int = 64) -> void:
	if Callouts.show_text(pos, text, color, size):
		return
	var label := Label3D.new()
	label.text = text
	label.modulate = color
	label.font_size = size
	label.outline_size = 12
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	parent.add_child(label)
	label.global_position = pos
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "global_position", pos + Vector3(0, 1.5, 0), 0.9)
	tween.tween_property(label, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tween.chain().tween_callback(label.queue_free)


## Shakes the active camera for a moment (big hits feel heavier).
## strength 0.1 = small bump, 0.5 = big slam.
static func shake_camera(viewport: Viewport, strength: float, duration: float) -> void:
	var camera := viewport.get_camera_3d()
	if camera == null or not Settings.screen_shake:
		return
	# The game camera (camera_rig.gd) has a smooth shake that adds up.
	if camera.has_method("add_trauma"):
		camera.add_trauma(clampf(strength * 0.9 + duration * 0.4, 0.0, 1.0))
		return
	var tween := camera.create_tween()
	var steps := int(duration / 0.04)
	for i in steps:
		var fade := 1.0 - float(i) / steps
		var offset := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * fade
		tween.tween_property(camera, "h_offset", offset.x, 0.04)
		tween.parallel().tween_property(camera, "v_offset", offset.y, 0.04)
	tween.tween_property(camera, "h_offset", 0.0, 0.04)
	tween.parallel().tween_property(camera, "v_offset", 0.0, 0.04)


## A quick burst of glowing particles (hits, deaths, landings).
static func spawn_sparks(parent: Node, pos: Vector3, color: Color, amount: int = 10, speed: float = 4.0, size: float = 0.09) -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.emitting = false
	particles.amount = amount
	particles.lifetime = 0.5
	particles.explosiveness = 1.0
	particles.direction = Vector3.UP
	particles.spread = 80.0
	particles.initial_velocity_min = speed * 0.5
	particles.initial_velocity_max = speed
	particles.gravity = Vector3(0, -9, 0)
	particles.scale_amount_min = 0.5
	particles.scale_amount_max = 1.0
	particles.mesh = _spark_mesh(color, size)
	parent.add_child(particles)
	particles.global_position = pos
	particles.emitting = true
	particles.finished.connect(particles.queue_free)


## PERFORMANCE: one spark mesh + material per colour and size, shared by all
## sparks (instead of a new one for every hit).
static var _spark_meshes: Dictionary = {}


static func _spark_mesh(color: Color, size: float) -> QuadMesh:
	var key := "%s_%.3f" % [color.to_html(), size]
	if _spark_meshes.has(key):
		return _spark_meshes[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	# Round, soft and glowing (not little squares).
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = soft_circle_texture()
	mat.albedo_color = Color(color.r * 2.2, color.g * 2.2, color.b * 2.2, color.a)
	var quad := QuadMesh.new()
	# A soft dot looks smaller than a square: a little bigger to make up for it.
	size *= 1.6
	quad.size = Vector2(size, size)
	quad.material = mat
	_spark_meshes[key] = quad
	return quad


## A fireball that falls from the sky and bursts on the ground (Fire Rain spell).
static func spawn_fireball(parent: Node, ground_pos: Vector3) -> void:
	var ball := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.25
	mesh.height = 0.5
	ball.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 0.55, 0.15)
	mat.emission_enabled = true
	mat.emission = Color(1, 0.45, 0.1)
	mat.emission_energy_multiplier = 4.0
	ball.material_override = mat
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ball)
	ball.global_position = ground_pos + Vector3(randf_range(-1, 1), 9.0, randf_range(-1, 1))
	var tween := ball.create_tween()
	tween.tween_property(ball, "global_position", ground_pos, 0.35).set_ease(Tween.EASE_IN)
	tween.tween_callback(func():
		spawn_sparks(parent, ground_pos + Vector3(0, 0.2, 0), Color(1, 0.5, 0.1), 8, 4.0, 0.12)
		ball.queue_free())


## Freezes the game for a split second on a big hit ("hit-stop"). Makes hits feel heavy.
static func hit_stop(tree: SceneTree, duration: float) -> void:
	if Engine.time_scale < base_time_scale * 0.5:
		return  # Already in a hit-stop or slow motion.
	Engine.time_scale = base_time_scale * 0.05
	await tree.create_timer(duration, true, false, true).timeout
	Engine.time_scale = base_time_scale



## A small number that pops up where damage was done.
## "size" makes it bigger (the boss's hits use 1.7). Returns the label, so a
## unit can add more damage to the same number (see Unit.take_damage).
static func spawn_damage_number(parent: Node, pos: Vector3, amount: float, color: Color, size: float = 1.0) -> Label3D:
	if not Settings.damage_numbers or amount < 0.5:
		return null
	var label := Label3D.new()
	label.text = str(roundi(amount))
	label.modulate = color
	label.font_size = roundi((40 if amount < 30.0 else 58) * size)
	label.outline_size = 10
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = false
	parent.add_child(label)
	var start := pos + Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.2, 0.2))
	label.global_position = start
	label.scale = Vector3(0.4, 0.4, 0.4)
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "global_position", start + Vector3(0, 1.2, 0), 0.7).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.3).set_delay(0.45)
	tween.chain().tween_callback(label.queue_free)
	return label


## Adds more damage to a number that is still on screen: new total, and a small "punch".
static func bump_damage_number(label: Label3D, total: float) -> void:
	label.text = str(roundi(total))
	if total >= 30.0 and label.font_size < 58:
		label.font_size = 58
	label.scale = Vector3.ONE * 1.35
	label.create_tween().tween_property(label, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Adds screen shake straight to the camera's "trauma" (0 - 1).
## Good starting values: hero's sword on the boss 0.1-0.2, slam 0.6, landing 1.0.
static func add_trauma(viewport: Viewport, amount: float) -> void:
	var camera := viewport.get_camera_3d()
	if camera and Settings.screen_shake and camera.has_method("add_trauma"):
		camera.add_trauma(amount)


## Slows the whole game down for a moment ("scale" 0.3 = 30 % speed) for
## "real_seconds" of real time, then goes back to normal speed.
static func slow_motion(tree: SceneTree, scale: float, real_seconds: float) -> void:
	if Engine.time_scale < base_time_scale * 0.5:
		return  # Already in a hit-stop or slow motion.
	Engine.time_scale = base_time_scale * scale
	await tree.create_timer(real_seconds / maxf(base_time_scale, 0.01), true, false, true).timeout
	Engine.time_scale = base_time_scale


## Zooms the game camera in for a moment (0.15 = 15 % closer), then back out.
static func punch_zoom(viewport: Viewport, amount: float) -> void:
	var camera := viewport.get_camera_3d()
	if camera and camera.has_method("punch_zoom"):
		camera.punch_zoom(amount)


static var _flash_materials: Dictionary = {}


## White flash on every mesh inside a model (works for placeholders AND imported .glb models).
static func flash_model(model: Node3D, color: Color = Color(1, 1, 1, 0.75), duration: float = 0.09) -> void:
	if model == null:
		return
	# One shared flash material per colour (PERFORMANCE: no new material per hit).
	var key := color.to_html()
	if not _flash_materials.has(key):
		var new_mat := StandardMaterial3D.new()
		new_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		new_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		new_mat.albedo_color = color
		_flash_materials[key] = new_mat
	var mat: StandardMaterial3D = _flash_materials[key]
	# A newer flash takes over; only the newest one puts the normal look back.
	var token: int = model.get_meta("flash_token", 0) + 1
	model.set_meta("flash_token", token)
	var meshes := model.find_children("*", "GeometryInstance3D", true, false)
	for mesh in meshes:
		if mesh.name != "ShadowBlob":
			(mesh as GeometryInstance3D).material_overlay = mat
	await model.get_tree().create_timer(duration, true, false, true).timeout
	if not is_instance_valid(model) or model.get_meta("flash_token", 0) != token:
		return
	for mesh in meshes:
		if is_instance_valid(mesh):
			# Back to its normal overlay (e.g. a hero type's glow), or none.
			(mesh as GeometryInstance3D).material_overlay = mesh.get_meta("base_overlay") if mesh.has_meta("base_overlay") else null


## A heavy impact: a white flash for a split second, then a hot orange glow.
static func impact_flash(model: Node3D, hot: Color = Color(1.0, 0.5, 0.12, 0.8)) -> void:
	if model == null:
		return
	flash_model(model, Color(1, 1, 1, 0.9), 0.05)
	await model.get_tree().create_timer(0.05, true, false, true).timeout
	if is_instance_valid(model):
		flash_model(model, hot, 0.11)


## Jolts the camera in a direction (a hit that pushes the hero to the right
## kicks the view to the right too), then it springs back. amount 0.1 - 0.4.
static func kick_camera(viewport: Viewport, direction: Vector3, amount: float) -> void:
	var camera := viewport.get_camera_3d()
	if camera and Settings.screen_shake and camera.has_method("kick"):
		camera.kick(direction, amount)


# ---------------------------------------------------------------- Game juice

## A ring that grows outwards and fades (landings, slams, deaths of big units).
static func spawn_shockwave(parent: Node, pos: Vector3, radius: float, color: Color, duration: float = 0.45) -> void:
	var mesh := TorusMesh.new()
	# A thin glowing ring (not a thick flat band).
	mesh.inner_radius = 0.93
	mesh.outer_radius = 1.0
	mesh.rings = 48
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	ring.global_position = pos + Vector3(0, 0.1, 0)
	ring.scale = Vector3(0.2, 0.05, 0.2)
	var tween := ring.create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(radius, 0.05, radius), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, duration).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(ring.queue_free)


## A soft cloud of dust (troops appearing, landings).
static func spawn_puff(parent: Node, pos: Vector3, color: Color = Color(0.45, 0.38, 0.36, 0.55), amount: int = 10, size: float = 0.7) -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.emitting = false
	particles.amount = amount
	particles.lifetime = 0.7
	particles.explosiveness = 0.9
	particles.direction = Vector3.UP
	particles.spread = 90.0
	particles.initial_velocity_min = 1.0
	particles.initial_velocity_max = 2.6
	particles.gravity = Vector3(0, 0.6, 0)
	particles.damping_min = 2.0
	particles.damping_max = 3.0
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 1.3))
	particles.scale_amount_curve = curve
	var gradient := Gradient.new()
	gradient.set_color(0, color)
	gradient.set_color(1, Color(color, 0.0))
	particles.color_ramp = gradient
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = soft_circle_texture()
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = mat
	particles.mesh = quad
	parent.add_child(particles)
	particles.global_position = pos + Vector3(0, 0.3, 0)
	particles.emitting = true
	particles.finished.connect(particles.queue_free)


## Splats left on the floor where troops died. They stay for the whole round,
## so the arena shows how hard the fight was (clear_splats() at a new round).
## If there are more than MAX_SPLATS, the oldest fade away.
const MAX_SPLATS := 160
static var _splats: Array[Node3D] = []

static func spawn_splat(parent: Node, pos: Vector3, color: Color, radius: float = 0.6) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.01
	mesh.radial_segments = 12
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	var splat := MeshInstance3D.new()
	splat.mesh = mesh
	splat.material_override = mat
	splat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(splat)
	splat.global_position = Vector3(pos.x, 0.02 + randf() * 0.01, pos.z)
	splat.scale = Vector3(0.3, 1, 0.3)
	splat.rotation.y = randf() * TAU
	var stretch := randf_range(0.7, 1.3)
	var tween := splat.create_tween()
	tween.tween_property(splat, "scale", Vector3(stretch, 1, 1.0 / stretch), 0.12).set_ease(Tween.EASE_OUT)
	_splats = _splats.filter(func(n): return is_instance_valid(n))
	_splats.append(splat)
	if _splats.size() > MAX_SPLATS:
		_fade_out(_splats.pop_front(), 1.0)


## Removes all splats (a new round starts on a clean floor).
static func clear_splats() -> void:
	for splat in _splats:
		if is_instance_valid(splat):
			_fade_out(splat, 0.4)
	_splats.clear()


static func _fade_out(node: Node3D, duration: float) -> void:
	if not is_instance_valid(node):
		return
	var mesh := node as MeshInstance3D
	var tween := node.create_tween()
	if mesh and mesh.material_override is StandardMaterial3D:
		tween.tween_property(mesh.material_override, "albedo_color:a", 0.0, duration)
	tween.tween_callback(node.queue_free)


## A full-screen flash of colour (hero slain, rage full, boss landing).
static func screen_flash(tree: SceneTree, color: Color, duration: float = 0.35) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 3
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)
	tree.root.add_child(layer)
	var tween := rect.create_tween()
	tween.tween_property(rect, "color:a", 0.0, duration).set_ease(Tween.EASE_OUT)
	tween.tween_callback(layer.queue_free)


## SOUND HOOKS. The game calls play_sound("name") at every important moment.
## Nothing plays until you add a sound file with that name to assets/sounds/,
## e.g. assets/sounds/troop_die.wav (or .ogg / .mp3). Names used in the game:
##   hit, swing, roar, slam, hero_hurt, hero_slain, troop_die, brute_die,
##   troop_spawn, boss_land, rage_full, ui_hover, ui_click, upgrade_pick, buy,
##   card_deal, no_mana
## (The duel's moves and bought attacks use hit / swing / roar / slam too.)
const SOUND_FOLDER := "res://assets/sounds/"
static var _sound_cache: Dictionary = {}

static var _sound_last_ms: Dictionary = {}

static func play_sound(parent: Node, sound_name: String, volume_db: float = 0.0, pitch_spread: float = 0.1) -> void:
	# The same sound at most every 50 ms, so 40 imps dying at once don't deafen you.
	var now := Time.get_ticks_msec()
	if now - int(_sound_last_ms.get(sound_name, -1000)) < 50:
		return
	_sound_last_ms[sound_name] = now
	if not _sound_cache.has(sound_name):
		_sound_cache[sound_name] = null
		for ext in [".wav", ".ogg", ".mp3"]:
			if ResourceLoader.exists(SOUND_FOLDER + sound_name + ext):
				_sound_cache[sound_name] = load(SOUND_FOLDER + sound_name + ext)
				break
	var stream: AudioStream = _sound_cache[sound_name]
	if stream == null or parent == null or not parent.is_inside_tree():
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + randf_range(-pitch_spread, pitch_spread)
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(player)
	player.play()
	player.finished.connect(player.queue_free)


# ---------------------------------------------------------------- Boss attacks

## Three glowing claw marks that sweep through the air in front of a unit.
## "yaw" is the direction the unit faces (its rotation.y), "reach" how far the
## claws go, "side" 1 = a swipe from the right, -1 = from the left.
static func spawn_claw_slash(parent: Node, pos: Vector3, yaw: float, reach: float, color: Color, side: float = 1.0, arc_degrees: float = 120.0) -> void:
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_position = pos
	# Tilt the swipe a little so it looks like a diagonal slash, not a flat disc.
	holder.rotation = Vector3(0.0, yaw - side * deg_to_rad(18.0), side * deg_to_rad(16.0))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = color
	for claw in 3:
		var radius := reach * (0.72 + 0.13 * claw)
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.mesh = _arc_mesh(radius, 0.2 + 0.05 * (2 - claw), arc_degrees)
		mesh_instance.material_override = mat
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_instance.position.y = 0.22 * (claw - 1)
		holder.add_child(mesh_instance)
	holder.scale = Vector3(0.75, 1.0, 0.75)
	var tween := holder.create_tween().set_parallel(true)
	tween.tween_property(holder, "rotation:y", holder.rotation.y + side * deg_to_rad(36.0), 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(holder, "scale", Vector3(1.08, 1.0, 1.08), 0.16).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.26).set_delay(0.06)
	tween.chain().tween_callback(holder.queue_free)


## A thin flat band shaped like part of a circle (used by spawn_claw_slash).
## It is thickest in the middle and pointy at both ends, like a claw mark.
static func _arc_mesh(radius: float, width: float, arc_degrees: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 18
	var half := deg_to_rad(arc_degrees) / 2.0
	var points: Array[Vector3] = []
	var colors: Array[Color] = []
	for i in steps + 1:
		var f := i / float(steps)
		var angle := lerpf(-half, half, f)
		var thick := sin(f * PI) * width
		var dir := Vector3(sin(angle), 0.0, cos(angle))
		points.append(dir * (radius - thick))
		points.append(dir * (radius + thick))
		# Brighter in the middle and at the leading edge.
		var glow := sin(f * PI) * (0.5 + 0.5 * f)
		colors.append(Color(1, 1, 1, glow))
		colors.append(Color(1, 1, 1, glow))
	for i in steps:
		var a := i * 2
		for index in [a, a + 1, a + 2, a + 1, a + 3, a + 2]:
			st.set_color(colors[index])
			st.add_vertex(points[index])
	return st.commit()


## LAVA CRACKS: jagged, branching cracks race out over the floor from a heavy
## impact. They glow white-hot, flicker like flowing lava, cool down to orange
## and deep red, spit embers, light up the floor and leave a dark burn mark.
## Look: scripts/fx/lava_crack.gdshader.
static var _crack_shader: Shader

static func spawn_ground_cracks(parent: Node, pos: Vector3, radius: float, count: int = 9) -> void:
	if _crack_shader == null:
		_crack_shader = load("res://scripts/fx/lava_crack.gdshader")
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_position = Vector3(pos.x, 0.035, pos.z)
	# The crack lines: a few main cracks, each a bent random walk with branches.
	var lines: Array = []   # each: [points (Array[Vector3]), start_along, end_along, width]
	for i in count:
		var angle := TAU * i / count + randf_range(-0.3, 0.3)
		var length := radius * randf_range(0.6, 1.1)
		var points := _crack_walk(Vector3.ZERO, angle, length, 6)
		lines.append([points, 0.0, length / radius, randf_range(0.3, 0.42)])
		# One or two thin branches from the middle part.
		for b in randi_range(1, 2):
			var at := randi_range(2, 4)
			var branch_angle := angle + (0.6 if randf() < 0.5 else -0.6) * randf_range(0.7, 1.3)
			var branch_length := length * randf_range(0.25, 0.45)
			var start_along := length / radius * float(at) / 6.0
			lines.append([_crack_walk(points[at], branch_angle, branch_length, 4), start_along,
				start_along + branch_length / radius, randf_range(0.15, 0.22)])
	var scorch_mat := ShaderMaterial.new()
	scorch_mat.shader = _crack_shader
	scorch_mat.set_shader_parameter("scorch", true)
	scorch_mat.set_shader_parameter("reveal", 0.0)
	var lava_mat := ShaderMaterial.new()
	lava_mat.shader = _crack_shader
	lava_mat.set_shader_parameter("reveal", 0.0)
	lava_mat.set_shader_parameter("seed", randf() * 100.0)
	var scorch := MeshInstance3D.new()
	scorch.mesh = _crack_mesh(lines, 2.6)
	scorch.material_override = scorch_mat
	scorch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(scorch)
	var lava := MeshInstance3D.new()
	lava.mesh = _crack_mesh(lines, 1.0)
	lava.material_override = lava_mat
	lava.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lava.position.y = 0.006
	holder.add_child(lava)
	# A soft orange glow around the lava, so the cracks light the stone.
	var glow_mat := ShaderMaterial.new()
	glow_mat.shader = _crack_shader
	glow_mat.set_shader_parameter("glow", true)
	glow_mat.set_shader_parameter("reveal", 0.0)
	var glow := MeshInstance3D.new()
	glow.mesh = _crack_mesh(lines, 4.5)
	glow.material_override = glow_mat
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position.y = 0.003
	holder.add_child(glow)
	# Embers that jump out of the cracks.
	var spots := PackedVector3Array()
	for line in lines:
		for p in line[0]:
			spots.append(p)
	var embers := CPUParticles3D.new()
	embers.amount = clampi(count * 5, 20, 70)
	embers.lifetime = 0.9
	embers.explosiveness = 0.35
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	embers.emission_points = spots
	embers.direction = Vector3.UP
	embers.spread = 25.0
	embers.initial_velocity_min = 2.0
	embers.initial_velocity_max = 5.0
	embers.gravity = Vector3(0, -3.0, 0)
	embers.scale_amount_min = 0.05
	embers.scale_amount_max = 0.12
	var ember_ramp := Gradient.new()
	ember_ramp.set_color(0, Color(1.0, 0.85, 0.4, 1.0))
	ember_ramp.set_color(1, Color(0.8, 0.12, 0.02, 0.0))
	embers.color_ramp = ember_ramp
	var ember_quad := QuadMesh.new()
	ember_quad.size = Vector2(0.22, 0.22)
	ember_quad.material = _flame_material(BaseMaterial3D.BLEND_MODE_ADD)
	embers.mesh = ember_quad
	embers.one_shot = true
	holder.add_child(embers)
	embers.emitting = true
	# The floor lights up orange for a moment.
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.12)
	light.light_energy = 3.5
	light.omni_range = radius * 1.6 + 1.0
	light.shadow_enabled = false
	holder.add_child(light)
	light.position.y = 0.6
	# Timeline: race out, stay white-hot, cool down, burn mark fades last.
	var tween := holder.create_tween()
	var all_mats := [lava_mat, scorch_mat, glow_mat]
	tween.tween_method(_set_crack_param.bind(all_mats, "reveal"), 0.0, 1.25, 0.16).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.3)
	tween.tween_method(_set_crack_param.bind([lava_mat, glow_mat], "heat"), 1.0, 0.0, 1.5)
	tween.parallel().tween_property(light, "light_energy", 0.0, 1.1)
	tween.tween_method(_set_crack_param.bind(all_mats, "fade"), 1.0, 0.0, 1.2)
	tween.tween_callback(holder.queue_free)


static func _set_crack_param(value: float, mats: Array, param: String) -> void:
	for mat in mats:
		mat.set_shader_parameter(param, value)


## A jagged line on the floor: "steps" pieces, each bent a little.
static func _crack_walk(start: Vector3, angle: float, length: float, steps: int) -> Array:
	var points: Array = [start]
	var a := angle
	var p := start
	for i in steps:
		a += randf_range(-0.45, 0.45)
		p += Vector3(sin(a), 0.0, cos(a)) * (length / steps) * randf_range(0.8, 1.2)
		points.append(p)
	return points


## Flat ribbons along the crack lines. UV.x = across, UV.y = distance out.
static func _crack_mesh(lines: Array, width_mult: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for line in lines:
		var points: Array = line[0]
		var n := points.size()
		for i in n - 1:
			var a: Vector3 = points[i]
			var b: Vector3 = points[i + 1]
			var dir := (b - a).normalized()
			var side := Vector3(dir.z, 0.0, -dir.x)
			var ta := float(i) / (n - 1)
			var tb := float(i + 1) / (n - 1)
			# Tapers to a point at the tip.
			var wa: float = line[3] * width_mult * (1.0 - ta * 0.85) * 0.5
			var wb: float = line[3] * width_mult * (1.0 - tb * 0.85) * 0.5
			var va: float = lerpf(line[1], line[2], ta)
			var vb: float = lerpf(line[1], line[2], tb)
			var quad := [
				[a - side * wa, Vector2(0, va)], [a + side * wa, Vector2(1, va)],
				[b + side * wb, Vector2(1, vb)], [b - side * wb, Vector2(0, vb)]]
			for index in [0, 1, 2, 0, 2, 3]:
				st.set_uv(quad[index][1])
				st.add_vertex(quad[index][0])
	return st.commit()


## Chunks of rock that fly up from a heavy impact and fall back down.
static func spawn_debris(parent: Node, pos: Vector3, amount: int = 18, speed: float = 7.0) -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.emitting = false
	particles.amount = amount
	particles.lifetime = 1.1
	particles.explosiveness = 0.95
	particles.direction = Vector3.UP
	particles.spread = 55.0
	particles.initial_velocity_min = speed * 0.5
	particles.initial_velocity_max = speed
	particles.gravity = Vector3(0, -22, 0)
	particles.angular_velocity_min = -400.0
	particles.angular_velocity_max = 400.0
	particles.scale_amount_min = 0.5
	particles.scale_amount_max = 1.3
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.8
	particles.color = Color(0.32, 0.27, 0.25)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	var box := BoxMesh.new()
	box.size = Vector3(0.22, 0.16, 0.2)
	box.material = mat
	particles.mesh = box
	parent.add_child(particles)
	particles.global_position = pos + Vector3(0, 0.3, 0)
	particles.emitting = true
	particles.finished.connect(particles.queue_free)


# ---------------------------------------------------------------- Telegraphs (hero attacks)

## True during the boss fight: the demons' small effects are toned down, so the
## hero's attack warnings are always easy to see (main.gd sets it).
static var boss_fight: bool = false


static func _telegraph_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	# Drawn on top of everything, so demons and effects never hide the warning.
	mat.no_depth_test = true
	mat.render_priority = 10
	return mat


## Ground warnings ("telegraphs") use one shader: a see-through rune shape with
## a glowing edge and a TIMING RING that grows outwards. When the ring reaches
## the edge, the blow lands. Embers drift up from the edge. The floor and the
## figures stay visible (the inside is mostly see-through, figures stand in front).
const TELEGRAPH_SHADER := preload("res://scripts/fx/telegraph.gdshader")
## Height above the floor (a little up, so the floor never hides it).
const TELEGRAPH_HEIGHT := 0.07


static func _telegraph(parent: Node, pos: Vector3, yaw: float, mesh_size: Vector2, mesh_center: Vector3,
		params: Dictionary, duration: float, color: Color) -> Node3D:
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_position = Vector3(pos.x, TELEGRAPH_HEIGHT, pos.z)
	holder.rotation.y = yaw
	var plane := PlaneMesh.new()
	plane.size = mesh_size
	var mat := ShaderMaterial.new()
	mat.shader = TELEGRAPH_SHADER
	mat.render_priority = 2
	for key in params:
		mat.set_shader_parameter(key, params[key])
	mat.set_shader_parameter("origin_offset", Vector2(mesh_center.x, mesh_center.z))
	mat.set_shader_parameter("color", Color(color, 1.0))
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("fade", 0.0)
	var quad := MeshInstance3D.new()
	quad.mesh = plane
	quad.material_override = mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.position = mesh_center
	holder.add_child(quad)
	var tween := holder.create_tween()
	# Fade in fast, timing ring grows evenly (easy to read the timing).
	tween.tween_method(func(v: float): mat.set_shader_parameter("fade", v), 0.0, 1.0, minf(0.08, duration * 0.3))
	tween.parallel().tween_method(func(v: float): mat.set_shader_parameter("progress", v), 0.0, 1.0, duration)
	# The blow lands: a short bright pulse, then it fades away.
	tween.tween_method(func(v: float): mat.set_shader_parameter("flash", v), 1.0, 0.0, 0.14)
	tween.parallel().tween_method(func(v: float): mat.set_shader_parameter("fade", v), 1.0, 0.0, 0.18)
	tween.tween_callback(holder.queue_free)
	return holder


## Embers that drift up from a telegraph's edge (kept light: few particles).
static func _telegraph_embers(holder: Node3D, color: Color, duration: float, shape: String, a: float, b: float) -> void:
	if duration < 0.25:
		return
	var embers := CPUParticles3D.new()
	embers.amount = clampi(int(a * 4.0), 6, 22)
	embers.lifetime = 0.9
	embers.direction = Vector3.UP
	embers.spread = 25.0
	embers.initial_velocity_min = 0.5
	embers.initial_velocity_max = 1.6
	embers.gravity = Vector3(0, 0.6, 0)
	embers.scale_amount_min = 0.5
	embers.scale_amount_max = 1.2
	embers.mesh = _spark_mesh(Color(color.lightened(0.35), 1.0), 0.07)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	embers.color_ramp = ramp
	match shape:
		"circle":
			embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
			embers.emission_ring_axis = Vector3.UP
			embers.emission_ring_radius = a
			embers.emission_ring_inner_radius = a * 0.9
			embers.emission_ring_height = 0.05
		"cone":
			var points := PackedVector3Array()
			for i in 16:
				var angle := lerpf(-b, b, i / 15.0)
				points.append(Vector3(sin(angle), 0.0, cos(angle)) * a)
			embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
			embers.emission_points = points
		_:
			embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			embers.emission_box_extents = Vector3(b * 0.5, 0.05, a * 0.5)
			embers.position.z = a * 0.5
	holder.add_child(embers)
	embers.emitting = true


## A warning circle (leaps, spins, quakes, the boss's Heavy Break).
static func spawn_telegraph_circle(parent: Node, pos: Vector3, radius: float, duration: float,
		color: Color = Color(1.0, 0.85, 0.3)) -> void:
	var size := (radius + 0.3) * 2.0
	var holder := _telegraph(parent, pos, 0.0, Vector2(size, size), Vector3.ZERO,
		{"shape": 0, "radius": radius}, duration, color)
	_telegraph_embers(holder, color, duration, "circle", radius, 0.0)


## A warning fan (cone) on the floor, e.g. the boss's Fast Slash or the hero's sweep.
static func spawn_telegraph_cone(parent: Node, pos: Vector3, yaw: float, reach: float, arc_degrees: float,
		duration: float, color: Color = Color(1.0, 0.55, 0.2)) -> void:
	var size := (reach + 0.3) * 2.0
	var half := deg_to_rad(clampf(arc_degrees, 1.0, 359.0)) / 2.0
	var holder := _telegraph(parent, pos, yaw, Vector2(size, size), Vector3.ZERO,
		{"shape": 1, "radius": reach, "half_angle": half}, duration, color)
	_telegraph_embers(holder, color, duration, "cone", reach, half)


## A warning strip for a charging attack: from "start" in direction "dir",
## "length" long and "width" wide. The timing ring runs from start to end.
static func spawn_telegraph_line(parent: Node, start: Vector3, dir: Vector3, length: float, width: float,
		duration: float, color: Color = Color(1.0, 0.6, 0.2)) -> void:
	var holder := _telegraph(parent, start, atan2(dir.x, dir.z), Vector2(width + 0.6, length + 0.6),
		Vector3(0, 0, length / 2.0), {"shape": 2, "line_size": Vector2(width, length)}, duration, color)
	_telegraph_embers(holder, color, duration, "line", length, width)


# ---------------------------------------------------------------- Duel effects (v3)

static var _soft_circle: GradientTexture2D
static var _fade_up: GradientTexture2D


## A soft round dot (white in the middle, see-through at the edge). Particles
## with it look like smoke and flames instead of squares.
static func soft_circle_texture() -> GradientTexture2D:
	if _soft_circle == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		gradient.add_point(0.45, Color(1, 1, 1, 0.55))
		_soft_circle = GradientTexture2D.new()
		_soft_circle.gradient = gradient
		_soft_circle.fill = GradientTexture2D.FILL_RADIAL
		_soft_circle.fill_from = Vector2(0.5, 0.5)
		_soft_circle.fill_to = Vector2(1.0, 0.5)
		_soft_circle.width = 64
		_soft_circle.height = 64
	return _soft_circle


## Fades from clear at the top to solid at the bottom (light beams).
static func fade_up_texture() -> GradientTexture2D:
	if _fade_up == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 0))
		gradient.set_color(1, Color(1, 1, 1, 1))
		_fade_up = GradientTexture2D.new()
		_fade_up.gradient = gradient
		_fade_up.fill_from = Vector2(0, 0)
		_fade_up.fill_to = Vector2(0, 1)
		_fade_up.width = 4
		_fade_up.height = 64
	return _fade_up
# Prettier hits, openings, trails and spells. All made from code: no files needed.

static var _glow_materials: Dictionary = {}


## A shared glowing (additive) material per colour: bright, see-through, unlit.
static func glow_material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if _glow_materials.has(key):
		return _glow_materials[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	_glow_materials[key] = mat
	return mat


## A short burst of real light (lights up the floor and the figures around it).
static func spawn_light_flash(parent: Node, pos: Vector3, color: Color, energy: float = 4.0,
		light_range: float = 6.0, duration: float = 0.3) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.shadow_enabled = false
	parent.add_child(light)
	light.global_position = pos
	var tween := light.create_tween()
	tween.tween_property(light, "light_energy", 0.0, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(light.queue_free)


## A glowing streak from "from" to "to" that thins out and fades (trails
## behind leaps, charges and dashes, and arrows flying).
static func spawn_streak(parent: Node, from: Vector3, to: Vector3, color: Color, width: float = 0.5,
		duration: float = 0.3) -> void:
	var dir := to - from
	if dir.length() < 0.05:
		return
	var box := BoxMesh.new()
	box.size = Vector3(width, 0.04, dir.length())
	var mat := glow_material(color).duplicate() as StandardMaterial3D
	var streak := MeshInstance3D.new()
	streak.mesh = box
	streak.material_override = mat
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(streak)
	streak.global_position = (from + to) / 2.0
	streak.look_at(to, Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.RIGHT)
	var tween := streak.create_tween().set_parallel(true)
	tween.tween_property(streak, "scale:x", 0.05, duration).set_ease(Tween.EASE_IN)
	tween.tween_property(mat, "albedo_color:a", 0.0, duration)
	tween.chain().tween_callback(streak.queue_free)


## The hero is OPEN: a white flash, a golden ring, rising sparks and a light.
static func spawn_open_burst(parent: Node, pos: Vector3) -> void:
	spawn_shockwave(parent, pos, 3.2, Color(1.0, 1.0, 1.0, 0.95), 0.35)
	spawn_shockwave(parent, pos, 2.2, Color(1.0, 0.85, 0.35, 0.9), 0.5)
	spawn_sparks(parent, pos + Vector3(0, 1.0, 0), Color(1.0, 0.9, 0.45), 26, 6.0, 0.12)
	spawn_light_flash(parent, pos + Vector3(0, 1.5, 0), Color(1.0, 0.92, 0.6), 6.0, 7.0, 0.45)


## A column of light: "falling" = it slams down from the sky (Light Rain),
## otherwise it shoots up from the ground (openings, sigils).
static func spawn_light_beam(parent: Node, pos: Vector3, radius: float, color: Color,
		duration: float = 0.35, falling: bool = true) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * (1.25 if falling else 0.4)
	mesh.bottom_radius = radius
	mesh.height = 5.0
	mesh.radial_segments = 20
	mesh.cap_top = false
	mesh.cap_bottom = false
	var mat := glow_material(color).duplicate() as StandardMaterial3D
	mat.albedo_texture = fade_up_texture()
	var beam := MeshInstance3D.new()
	beam.mesh = mesh
	beam.material_override = mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(beam)
	beam.global_position = pos + Vector3(0, 2.5, 0)
	var tween := beam.create_tween().set_parallel(true)
	if falling:
		beam.scale = Vector3(0.3, 1.0, 0.3)
		tween.tween_property(beam, "scale", Vector3(1.0, 1.0, 1.0), 0.08)
		tween.tween_property(beam, "scale:x", 0.05, duration).set_delay(0.08)
		tween.tween_property(beam, "scale:z", 0.05, duration).set_delay(0.08)
	else:
		beam.scale = Vector3(1.0, 0.05, 1.0)
		beam.position.y = 0.2
		tween.tween_property(beam, "scale:y", 1.0, duration * 0.5).set_ease(Tween.EASE_OUT)
		tween.tween_property(beam, "position:y", pos.y + 2.5, duration * 0.5).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, duration).set_delay(0.06)
	tween.chain().tween_callback(beam.queue_free)


## A blocked hit: a cold blue-white clang on his shield.
static func spawn_block_flash(parent: Node, pos: Vector3) -> void:
	spawn_sparks(parent, pos, Color(0.75, 0.88, 1.0), 16, 6.5, 0.08)
	spawn_shockwave(parent, pos - Vector3(0, pos.y - 0.05, 0), 1.4, Color(0.7, 0.85, 1.0, 0.8), 0.2)
	spawn_light_flash(parent, pos, Color(0.7, 0.85, 1.0), 2.5, 4.0, 0.18)


## A heavy hit that lands: big sparks, a flash of light and a small shockwave.
static func spawn_impact(parent: Node, pos: Vector3, color: Color, power: float = 1.0) -> void:
	spawn_sparks(parent, pos, color, int(18 * power), 6.0 + 2.0 * power, 0.11)
	spawn_sparks(parent, pos, Color(1, 1, 1), int(8 * power), 4.0, 0.06)
	spawn_shockwave(parent, Vector3(pos.x, 0.0, pos.z), 1.6 * power, Color(color, 0.85), 0.25)
	spawn_light_flash(parent, pos, color, 3.0 * power, 5.0, 0.22)


## A stream of fire in a cone (the boss's Fire Breath). Runs for "duration".
static func spawn_flame_stream(parent: Node, pos: Vector3, yaw: float, reach: float, arc_degrees: float,
		duration: float) -> void:
	var particles := CPUParticles3D.new()
	particles.amount = 70
	particles.lifetime = 0.55
	particles.one_shot = false
	particles.direction = Vector3(0, 0.05, 1)
	particles.spread = arc_degrees * 0.5
	particles.flatness = 0.75
	particles.initial_velocity_min = reach * 1.6
	particles.initial_velocity_max = reach * 2.0
	particles.damping_min = reach * 0.8
	particles.damping_max = reach * 1.2
	particles.gravity = Vector3(0, 2.5, 0)
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.35))
	curve.add_point(Vector2(0.5, 1.2))
	curve.add_point(Vector2(1, 2.0))
	particles.scale_amount_curve = curve
	# Deep orange, low alpha: many puffs ADD up, so bright yellow here turned
	# the whole cloud white. The hot yellow is only in the small core below.
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.5, 0.12, 0.26))
	gradient.set_color(1, Color(0.18, 0.03, 0.01, 0.0))
	gradient.add_point(0.25, Color(1.0, 0.3, 0.05, 0.3))
	gradient.add_point(0.6, Color(0.6, 0.09, 0.02, 0.2))
	particles.color_ramp = gradient
	particles.amount = 55
	var mat := _flame_material(BaseMaterial3D.BLEND_MODE_ADD)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.1, 1.1)
	quad.material = mat
	particles.mesh = quad
	parent.add_child(particles)
	particles.global_position = pos
	particles.rotation.y = yaw
	particles.emitting = true
	# A small hot core (yellow-white) near the mouth...
	var core := particles.duplicate() as CPUParticles3D
	core.amount = 24
	core.lifetime = 0.25
	core.scale_amount_min = 0.35
	core.scale_amount_max = 0.6
	var core_ramp := Gradient.new()
	core_ramp.set_color(0, Color(1.0, 0.72, 0.3, 0.38))
	core_ramp.set_color(1, Color(1.0, 0.35, 0.05, 0.0))
	core.color_ramp = core_ramp
	core.transform = Transform3D.IDENTITY
	particles.add_child(core)
	core.emitting = true
	# ...and dark smoke at the far end (normal blend, so it darkens the fire's edge).
	var smoke := particles.duplicate() as CPUParticles3D
	smoke.amount = 22
	smoke.lifetime = 0.8
	smoke.scale_amount_min = 1.0
	smoke.scale_amount_max = 1.6
	var smoke_ramp := Gradient.new()
	smoke_ramp.set_color(0, Color(0.1, 0.05, 0.04, 0.0))
	smoke_ramp.set_color(1, Color(0.05, 0.03, 0.03, 0.0))
	smoke_ramp.add_point(0.55, Color(0.12, 0.06, 0.05, 0.35))
	smoke.color_ramp = smoke_ramp
	var smoke_quad := QuadMesh.new()
	smoke_quad.size = Vector2(1.2, 1.2)
	smoke_quad.material = _flame_material(BaseMaterial3D.BLEND_MODE_MIX)
	smoke.mesh = smoke_quad
	smoke.transform = Transform3D.IDENTITY
	particles.add_child(smoke)
	smoke.emitting = true
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.15)
	light.light_energy = 4.0
	light.omni_range = reach + 2.0
	particles.add_child(light)
	light.position = Vector3(0, 0.5, reach * 0.4)
	var tween := particles.create_tween()
	tween.tween_interval(duration)
	tween.tween_callback(func():
		particles.emitting = false
		core.emitting = false
		smoke.emitting = false)
	tween.tween_property(light, "light_energy", 0.0, 0.4)
	tween.tween_interval(0.6)
	tween.tween_callback(particles.queue_free)


## Soft round particle material for fire (ADD) and smoke (MIX). It ignores the
## arena fog, which otherwise washes the fire out to a pale haze.
static func _flame_material(blend: BaseMaterial3D.BlendMode) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = blend
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = soft_circle_texture()
	mat.disable_fog = true
	return mat


## A gust of wind in a cone (the boss's Wing Gust): white streaks blowing out.
static func spawn_wind(parent: Node, pos: Vector3, yaw: float, reach: float, arc_degrees: float) -> void:
	var dir0 := Vector3(sin(yaw), 0.0, cos(yaw))
	for i in 14:
		var angle := yaw + deg_to_rad(randf_range(-arc_degrees, arc_degrees) * 0.5)
		var dir := Vector3(sin(angle), 0.0, cos(angle))
		var start := pos + dir * randf_range(0.5, 1.5) + Vector3(0, randf_range(0.4, 2.2), 0)
		var end := start + dir * reach * randf_range(0.7, 1.1)
		spawn_streak(parent, start, end, Color(0.8, 0.95, 1.0, 0.55), randf_range(0.08, 0.18), randf_range(0.25, 0.4))
	spawn_puff(parent, pos + dir0 * reach * 0.5, Color(0.8, 0.85, 0.9, 0.35), 12, 1.4)


const RIM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform vec4 rim_color : source_color = vec4(0.5, 0.75, 1.0, 1.0);
uniform float strength = 1.0;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = rim_color.rgb * rim * strength;
	ALPHA = rim * strength;
}
"""
static var _rim_shader: Shader


## A soft coloured glow around the edges of a model (the hero types' colours,
## the ENRAGED red). Hit flashes still work on top of it. Returns the material
## so the strength/colour can be changed later.
static func apply_rim_glow(model: Node3D, color: Color, strength: float = 0.9) -> ShaderMaterial:
	if model == null:
		return null
	if _rim_shader == null:
		_rim_shader = Shader.new()
		_rim_shader.code = RIM_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _rim_shader
	mat.set_shader_parameter("rim_color", color)
	mat.set_shader_parameter("strength", strength)
	for mesh in model.find_children("*", "GeometryInstance3D", true, false):
		if mesh.name != "ShadowBlob":
			(mesh as GeometryInstance3D).material_overlay = mat
			mesh.set_meta("base_overlay", mat)
	return mat
