class_name Effects
## Very simple placeholder visual effects, made in code so they need no files.
## Positions are in pixels, sizes (radius, speed) in meters.
## Replace these later with real particles and sprites if you want.

## The normal game speed (1.0). The automatic test raises it to run faster.
## Hit-stop and slow motion always return to this speed.
static var base_time_scale: float = 1.0


## A coloured disc on the ground that fades out (slam, spin attack, landing...).
static func spawn_ring(parent: Node, pos: Vector2, radius: float, color: Color, duration: float = 0.4) -> void:
	var ring := GroundCircle.new()
	ring.radius = radius * Arena.PX
	ring.color = color
	ring.z_index = -1
	parent.add_child(ring)
	ring.global_position = pos
	var tween := ring.create_tween()
	tween.tween_property(ring, "modulate:a", 0.0, duration)
	tween.tween_callback(ring.queue_free)


## A floating text (like "PARRY!") that rises and fades.
static func spawn_text(parent: Node, pos: Vector2, text: String, color: Color = Color.WHITE, size: int = 64) -> void:
	var label := _make_label(text, color, int(size * 0.55))
	parent.add_child(label)
	label.global_position = pos - label.size / 2.0
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "global_position:y", label.global_position.y - 70.0, 0.9)
	tween.tween_property(label, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tween.chain().tween_callback(label.queue_free)


## A small number that pops up where damage was done.
static func spawn_damage_number(parent: Node, pos: Vector2, amount: float, color: Color) -> void:
	if not Settings.damage_numbers or amount < 0.5:
		return
	var label := _make_label(str(roundi(amount)), color, 20 if amount < 30.0 else 30)
	parent.add_child(label)
	var start := pos + Vector2(randf_range(-18, 18), 0) - label.size / 2.0
	label.global_position = start
	label.pivot_offset = label.size / 2.0
	label.scale = Vector2(0.4, 0.4)
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "global_position:y", start.y - 55.0, 0.7).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.3).set_delay(0.45)
	tween.chain().tween_callback(label.queue_free)


static func _make_label(text: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", maxi(font_size / 5, 4))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.z_index = 100
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size = label.get_minimum_size()
	return label


## Shakes the camera for a moment. "strength" is in meters.
static func shake_camera(viewport: Viewport, strength: float, duration: float) -> void:
	var camera := viewport.get_camera_2d()
	if camera == null or not Settings.screen_shake:
		return
	var tween := camera.create_tween()
	var steps := int(duration / 0.04)
	for i in steps:
		var fade := 1.0 - float(i) / steps
		var offset := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * Arena.PX * 0.5 * fade
		tween.tween_property(camera, "offset", offset, 0.04)
	tween.tween_property(camera, "offset", Vector2.ZERO, 0.04)


## A quick burst of glowing particles (hits, deaths, landings).
static func spawn_sparks(parent: Node, pos: Vector2, color: Color, amount: int = 10, speed: float = 4.0, size: float = 0.09) -> void:
	var particles := CPUParticles2D.new()
	particles.one_shot = true
	particles.emitting = false
	particles.amount = amount
	particles.lifetime = 0.45
	particles.explosiveness = 1.0
	particles.direction = Vector2.UP
	particles.spread = 80.0
	particles.initial_velocity_min = speed * 0.5 * Arena.PX * 0.6
	particles.initial_velocity_max = speed * Arena.PX * 0.6
	particles.gravity = Vector2(0, 9.0 * Arena.PX)
	particles.scale_amount_min = size * Arena.PX * 0.5
	particles.scale_amount_max = size * Arena.PX
	particles.color = color
	particles.z_index = 50
	parent.add_child(particles)
	particles.global_position = pos
	particles.emitting = true
	particles.finished.connect(particles.queue_free)


## A fireball that falls from the sky and bursts on the ground (Fire Rain spell).
static func spawn_fireball(parent: Node, ground_pos: Vector2) -> void:
	var ball := GroundCircle.new()
	ball.radius = 0.25 * Arena.PX
	ball.color = Color(1, 0.55, 0.15)
	ball.z_index = 60
	parent.add_child(ball)
	ball.global_position = ground_pos + Vector2(randf_range(-30, 30), -9.0 * Arena.PX)
	var tween := ball.create_tween()
	tween.tween_property(ball, "global_position", ground_pos, 0.35).set_ease(Tween.EASE_IN)
	tween.tween_callback(func():
		spawn_sparks(parent, ground_pos, Color(1, 0.5, 0.1), 8, 4.0, 0.12)
		ball.queue_free())


## White flash on a model (works for the placeholder sprites and for Sprite2D).
static func flash_model(model: CanvasItem, duration: float = 0.09) -> void:
	if model == null:
		return
	model.self_modulate = Color(3, 3, 3)
	await model.get_tree().create_timer(duration, true, false, true).timeout
	if is_instance_valid(model):
		model.self_modulate = Color.WHITE


## Freezes the game for a split second on a big hit ("hit-stop"). Makes hits feel heavy.
static func hit_stop(tree: SceneTree, duration: float) -> void:
	if Engine.time_scale < base_time_scale * 0.5:
		return  # Already in a hit-stop or slow motion.
	Engine.time_scale = base_time_scale * 0.05
	await tree.create_timer(duration, true, false, true).timeout
	Engine.time_scale = base_time_scale
