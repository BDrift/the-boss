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
## "important" texts (Execution, guard broken, adaptations) always show.
static func spawn_text(parent: Node, pos: Vector2, text: String, color: Color = Color.WHITE, size: int = 64, important: bool = false) -> void:
	# Duel test: no floating-text spam over the fight, so the hero's telegraphs stay readable.
	# Small chatter is dropped, and big texts need some room in time and space.
	if Features.duel_test_mode and not important and not _text_allowed(pos, size):
		return
	var label := _make_label(text, color, int(size * 0.55))
	parent.add_child(label)
	# Stagger: texts that pop up close together step upward and sideways, so they never stack.
	var slot := _take_slot(pos)
	var offset := Vector2((22.0 if slot % 2 == 1 else -22.0) * float(slot > 0), -30.0 * slot)
	label.global_position = pos + offset - label.size / 2.0
	label.pivot_offset = label.size / 2.0
	label.scale = Vector2(0.7, 0.7)
	var life := 1.05 if important else 0.65
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "global_position:y", label.global_position.y - 48.0, life).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, life * 0.45).set_delay(life * 0.55)
	tween.chain().tween_callback(label.queue_free)


## Recent text spots: [time ms, position]. A new text near a recent one takes the next slot up.
static var _slots: Array = []


static func _take_slot(pos: Vector2) -> int:
	var now := Time.get_ticks_msec()
	_slots = _slots.filter(func(t): return now - int(t[0]) < 650)
	var used := {}
	for t in _slots:
		if (t[1] as Vector2).distance_to(pos) < 3.5 * Arena.PX:
			used[int(t[2])] = true
	var slot := 0
	while used.has(slot) and slot < 4:
		slot += 1
	_slots.append([now, pos, slot])
	return slot


static var _last_texts: Array = []


static func _text_allowed(pos: Vector2, size: int) -> bool:
	if size < 50:
		return false
	var now := Time.get_ticks_msec()
	_last_texts = _last_texts.filter(func(t): return now - int(t[0]) < 700)
	for t in _last_texts:
		if (t[1] as Vector2).distance_to(pos) < 4.0 * Arena.PX:
			return false
	_last_texts.append([now, pos])
	return true


## A small number that pops up where damage was done.
static func spawn_damage_number(parent: Node, pos: Vector2, amount: float, color: Color) -> void:
	if not Settings.damage_numbers or amount < 0.5:
		return
	# Duel test: only the numbers that matter (no imp scratches).
	if Features.duel_test_mode and amount < 15.0:
		return
	var label := _make_label(str(roundi(amount)), color, 20 if amount < 30.0 else 30)
	parent.add_child(label)
	# Radial scatter, so numbers from quick hits fan out instead of stacking.
	var start := pos + Vector2.from_angle(randf_range(-PI * 0.85, -PI * 0.15)) * randf_range(10.0, 26.0) - label.size / 2.0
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


# ---------------------------------------------------------------- Chaos and juice

## Max number of stains on the floor at once (old ones disappear first).
const MAX_DECALS := 220
static var _decals: Array = []


## A big explosion: flash, fire ring, smoke and sparks. "radius" in meters.
static func spawn_explosion(parent: Node, pos: Vector2, radius: float, color: Color = Color(1, 0.5, 0.1)) -> void:
	var flash := GroundCircle.new()
	flash.radius = radius * Arena.PX
	flash.color = Color(1, 1, 0.85, 0.9)
	flash.z_index = 45
	parent.add_child(flash)
	flash.global_position = pos
	flash.scale = Vector2(0.3, 0.3)
	var tween := flash.create_tween()
	tween.set_parallel(true)
	tween.tween_property(flash, "scale", Vector2.ONE, 0.12).set_ease(Tween.EASE_OUT)
	tween.tween_property(flash, "modulate", color * Color(1, 1, 1, 0.0), 0.3)
	tween.chain().tween_callback(flash.queue_free)
	spawn_ring(parent, pos, radius * 1.15, color * Color(1, 1, 1, 0.5), 0.45)
	spawn_sparks(parent, pos, color.lightened(0.3), 34, 9.0, 0.16)
	spawn_sparks(parent, pos, Color(0.25, 0.22, 0.2, 0.8), 14, 3.0, 0.3)
	spawn_decal(parent, pos, radius * 0.7, Color(0.08, 0.06, 0.05, 0.55))


## A stain on the floor (blood, scorch) that stays for a while, like in Brotato.
## "radius" in meters.
static func spawn_decal(parent: Node, pos: Vector2, radius: float, color: Color, life: float = 12.0) -> void:
	var stain := GroundCircle.new()
	stain.radius = radius * Arena.PX
	stain.color = color
	stain.z_index = -2
	stain.scale = Vector2(randf_range(0.8, 1.3), randf_range(0.5, 0.8))
	stain.rotation = randf() * TAU
	parent.add_child(stain)
	stain.global_position = pos
	_decals.append(stain)
	while _decals.size() > MAX_DECALS:
		var old = _decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var tween := stain.create_tween()
	tween.tween_interval(life)
	tween.tween_property(stain, "modulate:a", 0.0, 2.0)
	tween.tween_callback(func():
		_decals.erase(stain)
		stain.queue_free())


## A demon dies: a splash of its colour, a stain on the floor.
static func spawn_death(parent: Node, pos: Vector2, color: Color, size: float = 0.5) -> void:
	spawn_sparks(parent, pos + Vector2(0, -0.4 * Arena.PX), color, int(10 + size * 10), 4.5, 0.1)
	spawn_decal(parent, pos, size * randf_range(0.5, 0.8), Color(0.35, 0.02, 0.03, 0.5))


## A sword swing: a bright arc in front of the attacker. Angles in degrees, reach in meters.
static func spawn_slash(parent: Node, pos: Vector2, dir: Vector2, reach: float, half_angle: float, color: Color = Color(1, 0.95, 0.8)) -> void:
	var arc := SlashArc.new()
	arc.reach = reach * Arena.PX
	arc.half_angle = deg_to_rad(half_angle)
	arc.color = color
	arc.z_index = 45
	parent.add_child(arc)
	arc.global_position = pos + Vector2(0, -0.4 * Arena.PX)
	arc.rotation = dir.angle()


## Slow motion for a moment (the boss lands, the final hero falls...). "duration" in real seconds.
static func slow_motion(tree: SceneTree, scale: float, duration: float) -> void:
	if Engine.time_scale < base_time_scale * 0.5:
		return
	Engine.time_scale = base_time_scale * scale
	await tree.create_timer(duration, true, false, true).timeout
	Engine.time_scale = base_time_scale


## The camera zooms in quickly and back out (a "punch").
static func zoom_punch(viewport: Viewport, amount: float = 0.15, duration: float = 0.5) -> void:
	var camera := viewport.get_camera_2d()
	if camera == null or not Settings.screen_shake or camera.get("punch") == null:
		return
	var tween := camera.create_tween()
	tween.tween_property(camera, "punch", amount, duration * 0.25).set_ease(Tween.EASE_OUT)
	tween.tween_property(camera, "punch", 0.0, duration * 0.75).set_ease(Tween.EASE_IN_OUT)
