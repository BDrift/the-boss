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
static func shake_camera(viewport: Viewport, strength: float, duration: float) -> void:
	var camera := viewport.get_camera_3d()
	if camera == null or not Settings.screen_shake:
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
