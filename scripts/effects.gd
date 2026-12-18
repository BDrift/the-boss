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
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.material_override = mat
	parent.add_child(ring)
	ring.global_position = pos + Vector3(0, 0.05, 0)
	var tween := ring.create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, duration)
	tween.tween_callback(ring.queue_free)


## A floating text (like "PARRY!" or a damage number) that rises and fades.
static func spawn_text(parent: Node, pos: Vector3, text: String, color: Color = Color.WHITE, size: int = 64) -> void:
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
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.0
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = mat
	particles.mesh = quad
	parent.add_child(particles)
	particles.global_position = pos
	particles.emitting = true
	particles.finished.connect(particles.queue_free)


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
static func spawn_damage_number(parent: Node, pos: Vector3, amount: float, color: Color) -> void:
	if not Settings.damage_numbers or amount < 0.5:
		return
	var label := Label3D.new()
	label.text = str(roundi(amount))
	label.modulate = color
	label.font_size = 40 if amount < 30.0 else 58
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


## White flash on every mesh inside a model (works for placeholders AND imported .glb models).
static func flash_model(model: Node3D, color: Color = Color(1, 1, 1, 0.75), duration: float = 0.09) -> void:
	if model == null:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	var meshes := model.find_children("*", "GeometryInstance3D", true, false)
	for mesh in meshes:
		if mesh.name != "ShadowBlob":
			(mesh as GeometryInstance3D).material_overlay = mat
	await model.get_tree().create_timer(duration, true, false, true).timeout
	for mesh in meshes:
		if is_instance_valid(mesh):
			(mesh as GeometryInstance3D).material_overlay = null


# ---------------------------------------------------------------- Game juice

## A ring that grows outwards and fades (landings, slams, deaths of big units).
static func spawn_shockwave(parent: Node, pos: Vector3, radius: float, color: Color, duration: float = 0.45) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.82
	mesh.outer_radius = 1.0
	mesh.rings = 32
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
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
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = mat
	particles.mesh = quad
	parent.add_child(particles)
	particles.global_position = pos + Vector3(0, 0.3, 0)
	particles.emitting = true
	particles.finished.connect(particles.queue_free)


## Splats left on the floor where troops died. Old ones fade away so there
## are never more than MAX_SPLATS at once.
const MAX_SPLATS := 70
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
	tween.tween_interval(6.0)
	tween.tween_property(mat, "albedo_color:a", 0.0, 2.0)
	tween.tween_callback(splat.queue_free)
	_splats = _splats.filter(func(n): return is_instance_valid(n))
	_splats.append(splat)
	if _splats.size() > MAX_SPLATS:
		var oldest: Node3D = _splats.pop_front()
		oldest.queue_free()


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
##   hit, hero_hurt, troop_die, brute_die, troop_spawn, slam, boss_land,
##   rage_full, hero_slain, ui_hover, ui_click, upgrade_pick, buy, sell, card_deal, no_mana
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
