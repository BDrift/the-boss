extends Node2D
## THE MAIN MENU (the first scene when you press F5).
## A living diorama: the hero stands alone on cracked stone with glowing scars,
## while demon shadows circle him in the fog. Embers rise. The view drifts a
## little with the mouse (parallax). The menu is a quiet stack of words on the left.
## Play floods the screen with blood ink and starts the game (scenes/main.tscn).

const GAME_SCENE := "res://scenes/main.tscn"
## Where the hero stands (pixels) and how the demon shadows circle him.
const HERO_POS := Vector2(0, 40)
const CIRCLE := Vector2(380, 165)
const SHADOWS := ["imp", "brute", "gargoyle", "imp", "minion", "imp", "brute"]

@onready var camera: Camera2D = $Camera2D
@onready var world: Node2D = $World
@onready var ui: CanvasLayer = $UI

var _time := 0.0
var _menu: VBoxContainer
var _drawer: CenterContainer
var _settings: Control
var _altar: Control
var _codex: Control
var _souls_box: HBoxContainer
var _shadows: Array = []
var _fog: Array = []
var _items: Array = []
var _title_block: Control


func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = Effects.base_time_scale
	# The automatic test skips the menu and starts the game directly.
	var args := OS.get_cmdline_user_args()
	if "--autotest" in args:
		get_tree().change_scene_to_file.call_deferred(GAME_SCENE)
		return
	_build_world()
	_build_ui()
	_close_panels()
	_intro()
	# Developer option: "-- --shot=file.png" saves a screenshot of the menu and quits
	# ("--shot_panel=altar|codex|settings" opens a panel first).
	for arg in args:
		if arg.begins_with("--shot_panel="):
			match arg.trim_prefix("--shot_panel="):
				"altar": _open(_altar)
				"codex": _open(_codex)
				"settings": _open(_settings)
	for arg in args:
		if arg.begins_with("--play_shot="):
			# Developer option: press Play, and save a screenshot of the game 4 s later.
			Transition.debug_shot(arg.trim_prefix("--play_shot="), 4.0)
			await get_tree().create_timer(0.8).timeout
			_play()
			return
	for arg in args:
		if arg.begins_with("--shot="):
			await get_tree().create_timer(2.5).timeout
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot="))
			get_tree().quit()


# ---------------------------------------------------------------- The diorama

func _build_world() -> void:
	# A pool of cold light on the stone where the hero stands.
	var pool := Sprite2D.new()
	pool.texture = _radial(512, Color(0.95, 0.85, 0.7, 0.55), Color(0.95, 0.85, 0.7, 0.0))
	pool.position = HERO_POS + Vector2(0, -10)
	pool.scale = Vector2(1.5, 0.85)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	pool.material = add
	world.add_child(pool)
	# Cracks and old blood on the floor around him.
	world.add_child(_Cracks.new())
	# The hero.
	var hero_body := Node2D.new()
	hero_body.position = HERO_POS
	hero_body.scale = Vector2.ONE * 1.9
	world.add_child(hero_body)
	var hero_model := SpriteModel.new()
	hero_model.kind = "hero"
	hero_model.radius_px = 24.0
	hero_body.add_child(hero_model)
	hero_model.set_facing(Vector2(0.3, 1.0))
	var scars := _Scars.new()
	hero_body.add_child(scars)
	# Demon shadows circling him.
	for i in SHADOWS.size():
		var body := CharacterBody2D.new()
		body.collision_layer = 0
		body.collision_mask = 0
		var model := SpriteModel.new()
		model.kind = SHADOWS[i]
		model.radius_px = 30.0 if SHADOWS[i] == "brute" else 18.0
		model.figure_scale = 1.15
		body.add_child(model)
		body.modulate = Color(0.08, 0.05, 0.08, 0.78)
		body.set_meta("angle", TAU * i / SHADOWS.size())
		body.set_meta("speed", 0.11 + 0.03 * (i % 3))
		world.add_child(body)
		_shadows.append(body)
	# Fog banks drifting over everything.
	var fog_tex := _radial(256, Color(0.55, 0.5, 0.6, 0.22), Color(0.55, 0.5, 0.6, 0.0))
	for i in 9:
		var fog := Sprite2D.new()
		fog.texture = fog_tex
		fog.scale = Vector2(randf_range(3.5, 6.0), randf_range(1.2, 2.0))
		fog.position = HERO_POS + Vector2(randf_range(-900, 900), randf_range(-120, 260))
		fog.set_meta("speed", randf_range(8.0, 22.0) * (1 if i % 2 == 0 else -1))
		fog.z_index = 5
		world.add_child(fog)
		_fog.append(fog)


static func _radial(size: int, inner: Color, outer: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, inner)
	g.set_color(1, outer)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = size
	tex.height = size
	return tex


func _process(delta: float) -> void:
	_time += delta
	# Parallax: the view leans a little towards the mouse.
	var vp := get_viewport().get_visible_rect().size
	var m := (get_viewport().get_mouse_position() - vp / 2.0) / maxf(vp.x, 1.0)
	var goal := Vector2(sin(_time * 0.12) * 30.0, cos(_time * 0.09) * 14.0) + m * 60.0
	camera.offset = camera.offset.lerp(goal, 1.0 - exp(-2.0 * delta))
	for body in _shadows:
		var a: float = body.get_meta("angle") + _time * body.get_meta("speed")
		var pos := HERO_POS + Vector2(cos(a) * CIRCLE.x, sin(a) * CIRCLE.y)
		var vel: Vector2 = (pos - body.position) / maxf(delta, 0.001)
		body.position = pos
		body.velocity = vel * 0.6
		var model := body.get_child(0) as SpriteModel
		if model and vel.length() > 1.0:
			model.set_facing(vel)
		# Shadows behind the hero are drawn behind him.
		body.z_index = 1 if pos.y > HERO_POS.y else -1
	for fog in _fog:
		fog.position.x += fog.get_meta("speed") * delta
		fog.position += -m * 20.0 * delta
		if fog.position.x > HERO_POS.x + 1100:
			fog.position.x = HERO_POS.x - 1100
		elif fog.position.x < HERO_POS.x - 1100:
			fog.position.x = HERO_POS.x + 1100


# ---------------------------------------------------------------- The menu

func _build_ui() -> void:
	var vp := Vector2(1600, 900)
	ui.add_child(UiStyle.vignette(0.92))
	# A dark band behind the text on the left, so the words always read well.
	var band := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(UiStyle.ABYSS, 0.85))
	g.set_color(1, Color(UiStyle.ABYSS, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	gt.width = 64
	gt.height = 8
	band.texture = gt
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.anchor_bottom = 1.0
	band.offset_right = 760
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(band)
	var embers := UiWidgets.embers(vp, 70)
	ui.add_child(embers)

	_title_block = VBoxContainer.new()
	_title_block.position = Vector2(96, 90)
	_title_block.add_theme_constant_override("separation", 0)
	ui.add_child(_title_block)
	_title_block.add_child(UiStyle.overline("You are the final boss", UiStyle.BLOOD_BRIGHT))
	var title := UiStyle.title("A HERO\nREMEMBERS", 86, UiStyle.BONE_BRIGHT)
	title.add_theme_constant_override("line_spacing", -18)
	_title_block.add_child(title)
	var tag := UiStyle.body("Every hero you kill comes back. And he remembers everything.", 18, UiStyle.MUTED)
	_title_block.add_child(tag)

	_menu = VBoxContainer.new()
	_menu.position = Vector2(90, 430)
	_menu.add_theme_constant_override("separation", 6)
	ui.add_child(_menu)
	_add_item("Play", _play)
	_add_item("Dark Altar", func(): _open(_altar))
	_add_item("Codex", func(): _open(_codex))
	_add_item("Settings", func(): _open(_settings))
	_add_item("Quit", func(): get_tree().quit())

	# Souls (top right).
	var top_right := VBoxContainer.new()
	top_right.anchor_left = 1.0
	top_right.anchor_right = 1.0
	top_right.offset_left = -320
	top_right.offset_right = -48
	top_right.offset_top = 40
	top_right.alignment = BoxContainer.ALIGNMENT_END
	ui.add_child(top_right)
	var souls_title := UiStyle.overline("Souls", UiStyle.SOUL)
	souls_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_right.add_child(souls_title)
	_souls_box = UiWidgets.currency(Progress.souls, true, 30)
	_souls_box.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_child(_souls_box)
	if Progress.runs_played > 0:
		var best := UiStyle.body("Best run: %d rounds" % Progress.best_rounds, 14, UiStyle.MUTED)
		best.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		top_right.add_child(best)

	var foot := UiStyle.body("Prototype  ·  2D", 13, Color(UiStyle.MUTED, 0.7))
	foot.anchor_top = 1.0
	foot.anchor_bottom = 1.0
	foot.offset_left = 96
	foot.offset_top = -46
	ui.add_child(foot)

	# Panels open on the right side.
	_drawer = CenterContainer.new()
	_drawer.anchor_left = 0.42
	_drawer.anchor_right = 1.0
	_drawer.anchor_bottom = 1.0
	_drawer.offset_top = 60
	_drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_drawer)
	_settings = load("res://scripts/settings_panel.gd").new()
	_altar = load("res://scripts/altar_panel.gd").new()
	_codex = load("res://scripts/codex_panel.gd").new()
	for panel in [_settings, _altar, _codex]:
		panel.closed.connect(_close_panels)
		_drawer.add_child(panel)


## One menu word: no box, just the word. Hover or focus: it turns crimson,
## a blood line grows in front of it and it slides right.
func _add_item(text: String, action: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var line := ColorRect.new()
	line.color = UiStyle.BLOOD_BRIGHT
	line.custom_minimum_size = Vector2(0, 3)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(line)
	var button := Button.new()
	button.text = text.to_upper()
	button.flat = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_override("font", UiStyle.title_bold)
	button.add_theme_font_size_override("font_size", 34)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, UiStyle.empty_box())
	button.add_theme_color_override("font_color", UiStyle.BONE)
	button.add_theme_color_override("font_hover_color", UiStyle.BLOOD_BRIGHT)
	button.add_theme_color_override("font_focus_color", UiStyle.BLOOD_BRIGHT)
	button.add_theme_color_override("font_pressed_color", UiStyle.GOLD)
	button.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	button.add_theme_constant_override("shadow_offset_y", 3)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	var grow := func(on: bool):
		var tween := line.create_tween()
		tween.tween_property(line, "custom_minimum_size:x", 30.0 if on else 0.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	button.mouse_entered.connect(func(): button.grab_focus())
	button.focus_entered.connect(grow.bind(true))
	button.focus_exited.connect(grow.bind(false))
	row.add_child(button)
	_menu.add_child(row)
	_items.append(row)


func _intro() -> void:
	_title_block.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_title_block, "modulate:a", 1.0, 1.2).set_trans(Tween.TRANS_SINE)
	for i in _items.size():
		var row: Control = _items[i]
		row.modulate.a = 0.0
		var t := create_tween()
		t.tween_interval(0.5 + 0.08 * i)
		t.tween_property(row, "modulate:a", 1.0, 0.4)


func _play() -> void:
	Transition.go(GAME_SCENE)


func _open(panel: Control) -> void:
	_close_panels()
	if panel.has_method("refresh"):
		panel.refresh()
	panel.show()
	panel.modulate.a = 0.0
	panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.2)


func _close_panels() -> void:
	for panel in [_settings, _altar, _codex]:
		if panel:
			panel.hide()
	if _souls_box:
		(_souls_box.get_node("Amount") as Label).text = str(Progress.souls)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		_close_panels()


## Cracked stone and old blood around the hero (drawn once).
class _Cracks extends Node2D:
	func _ready() -> void:
		z_index = -1
		position = HERO_POS
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		set_meta("lines", [])
		var lines: Array = []
		for i in 14:
			var a := rng.randf() * TAU
			var p := Vector2.from_angle(a) * rng.randf_range(20, 50)
			var pts := PackedVector2Array([p])
			for k in 5:
				a += rng.randf_range(-0.6, 0.6)
				p += Vector2.from_angle(a) * rng.randf_range(18, 40)
				pts.append(p * Vector2(1.0, 0.5))
			lines.append(pts)
		set_meta("lines", lines)

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, 120, Color(0.25, 0.02, 0.04, 0.35))
		draw_circle(Vector2(30, 20), 60, Color(0.3, 0.02, 0.04, 0.3))
		draw_set_transform(Vector2.ZERO)
		for pts in get_meta("lines"):
			draw_polyline(pts, Color(0.02, 0.01, 0.02, 0.8), 2.0)


## Glowing scars on the hero (they pulse slowly).
class _Scars extends Node2D:
	var _t := 0.0

	func _ready() -> void:
		z_index = 2
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var a := 0.55 + 0.35 * sin(_t * 1.7)
		var c := Color(1.0, 0.18, 0.12, a)
		draw_line(Vector2(-7, -46), Vector2(4, -34), c, 2.0)
		draw_line(Vector2(5, -30), Vector2(10, -18), c, 1.5)
		draw_line(Vector2(-9, -22), Vector2(-3, -12), Color(c, a * 0.8), 1.5)
		draw_circle(Vector2(-2, -40), 9.0, Color(1.0, 0.2, 0.1, a * 0.12))
