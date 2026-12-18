extends Node3D
## THE MAIN MENU (the first scene when you press F5).
## The boss stands on the right in the arena; the menu is on the left over a
## dark shade. Play starts the game (scenes/main.tscn).
## The look (colours, fonts, buttons) comes from ui_style.gd.

const GAME_SCENE := "res://scenes/main.tscn"
const VERSION := "Prototype  ·  Godot 4.8"

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera: Camera3D = $CameraPivot/Camera3D
@onready var menu_box: VBoxContainer = %MenuBox
@onready var record_label: Label = %RecordLabel
@onready var center: CenterContainer = %PanelCenter
@onready var title: Label = %Title
@onready var tagline: Label = $UI/Tagline

var _settings: Control
var _altar: Control
var _left_side: Control
var _desc: Label
var _oath_line: Label
var _time := 0.0


func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = Effects.base_time_scale
	# The automatic test skips the menu and starts the game directly.
	var args := OS.get_cmdline_user_args()
	if "--autotest" in args:
		get_tree().change_scene_to_file.call_deferred(GAME_SCENE)
		return
	_setup_camera()
	_build_layout()
	_add_item("Play", "Start a new run: 12 heroes stand between you and victory.",
		func(): get_tree().change_scene_to_file(GAME_SCENE), true)
	_oath_line = UiStyle.label("", 15, Color(1.0, 0.55, 0.4))
	_oath_line.add_theme_font_override("font", UiStyle.title_font(700, 2))
	menu_box.add_child(_oath_line)
	_add_item("The Throne Room", "Spend gold on unlocks, perks and the Hero's Oath.", _open_altar)
	_add_item("Settings", "Volume, fullscreen, screen shake, damage numbers.", _open_settings)
	_add_item("Quit", "Leave the dungeon.", func(): get_tree().quit())
	_settings = load("res://scripts/settings_panel.gd").new()
	_settings.closed.connect(_close_panels)
	center.add_child(_settings)
	_altar = load("res://scripts/altar_panel.gd").new()
	_altar.closed.connect(_close_panels)
	$UI.add_child(_altar)
	_close_panels()
	_animate_intro()
	_add_embers()
	# Developer options: "-- --shot=file.png" saves a screenshot of the menu and quits,
	# "--throne_room" opens the Throne Room first ("--throne_tab=1" picks a tab).
	for arg in args:
		if arg == "--throne_room":
			_open_altar()
		if arg.begins_with("--throne_tab="):
			_altar._select_tab(int(arg.trim_prefix("--throne_tab=")))
		if arg.begins_with("--shot="):
			await get_tree().create_timer(1.5).timeout
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot="))
			get_tree().quit()


## A low camera looking up at the boss, who stands on the right of the screen.
## It sways a tiny bit so the picture feels alive.
func _setup_camera() -> void:
	camera.position = Vector3(0, 2.6, 11.5)
	camera.rotation = Vector3(deg_to_rad(-1.0), 0, 0)
	camera.fov = 48.0
	camera.h_offset = -3.6


func _process(delta: float) -> void:
	_time += delta
	camera_pivot.rotation.y = 0.32 + sin(_time * 0.13) * 0.07
	camera.v_offset = sin(_time * 0.21) * 0.08
	# The title glows like embers: slowly brighter and darker.
	title.modulate = Color(1, 1, 1).lerp(Color(1.3, 1.1, 0.9), 0.5 + 0.5 * sin(_time * 1.7) * sin(_time * 0.63))


## Title, tagline and menu on the left; dark shades; footer.
func _build_layout() -> void:
	var ui := $UI
	# Dark on the left (behind the menu) and at the edges of the screen.
	var side := UiStyle.shade(false, 0.92)
	ui.add_child(side)
	ui.move_child(side, 0)
	var vignette := UiStyle.shade(true, 0.75)
	ui.add_child(vignette)
	ui.move_child(vignette, 1)

	_left_side = VBoxContainer.new()
	_left_side.position = Vector2(110, 120)
	_left_side.add_theme_constant_override("separation", 0)
	ui.add_child(_left_side)
	var kicker := UiStyle.kicker("A dungeon defence in reverse", 15, UiStyle.BRONZE)
	_left_side.add_child(kicker)
	# The title and tagline from the scene move into the left column.
	title.reparent(_left_side)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var settings := (title.label_settings as LabelSettings).duplicate() as LabelSettings
	settings.font_size = 112
	settings.outline_size = 14
	settings.shadow_size = 18
	settings.shadow_color = Color(0, 0, 0, 0.75)
	title.label_settings = settings
	tagline.reparent(_left_side)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tagline.add_theme_font_override("font", UiStyle.body_font())
	tagline.add_theme_font_size_override("font_size", 22)
	tagline.add_theme_color_override("font_color", UiStyle.MUTED.lightened(0.1))
	var divider := UiStyle.divider(420, UiStyle.BRONZE)
	divider.custom_minimum_size = Vector2(420, 30)
	divider.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_left_side.add_child(divider)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 40)
	_left_side.add_child(spacer)
	menu_box.reparent(_left_side)
	menu_box.add_theme_constant_override("separation", 4)
	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(0, 26)
	_left_side.add_child(spacer2)
	# What the item under the mouse does.
	_desc = UiStyle.label("", 17, UiStyle.MUTED)
	_desc.custom_minimum_size = Vector2(460, 0)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_left_side.add_child(_desc)

	# Footer: records on the left, version on the right.
	record_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	record_label.offset_left = 110
	record_label.add_theme_font_override("font", UiStyle.title_font(700, 2))
	record_label.add_theme_font_size_override("font_size", 15)
	record_label.add_theme_color_override("font_color", UiStyle.BRONZE.lightened(0.25))
	var version := UiStyle.label(VERSION, 14, UiStyle.MUTED.darkened(0.35))
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	version.offset_left = -400
	version.offset_right = -40
	version.offset_top = -44
	version.offset_bottom = -20
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui.add_child(version)


## A menu item: big clean text; under the mouse a gold bar appears on its left
## and the description below the menu changes.
func _add_item(text: String, description: String, action: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = text.to_upper()
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(460, 62 if primary else 54)
	button.set_meta("no_juice", true)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	normal.content_margin_left = 24
	normal.border_width_left = 3
	normal.border_color = Color(UiStyle.BLOOD, 0.9) if primary else Color(0, 0, 0, 0)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.55, 0.12, 0.05, 0.3)
	hover.border_color = UiStyle.GOLD
	var pressed := hover.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.7, 0.18, 0.06, 0.45)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_font_override("font", UiStyle.title_font(800 if primary else 700, 4))
	button.add_theme_font_size_override("font_size", 34 if primary else 25)
	button.add_theme_color_override("font_color", UiStyle.GOLD if primary else UiStyle.PARCHMENT.darkened(0.12))
	button.add_theme_color_override("font_hover_color", Color(1, 0.93, 0.78))
	button.add_theme_color_override("font_pressed_color", Color(1, 1, 0.9))
	button.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	button.add_theme_constant_override("outline_size", 6)
	button.mouse_entered.connect(func():
		_desc.text = description
		Effects.play_sound(self, "ui_hover", -10.0, 0.05)
		button.create_tween().tween_property(button, "position:x", 10.0, 0.12))
	button.mouse_exited.connect(func():
		_desc.text = ""
		button.create_tween().tween_property(button, "position:x", 0.0, 0.12))
	button.pressed.connect(func():
		Effects.play_sound(self, "ui_click", -4.0)
		action.call())
	menu_box.add_child(button)
	return button


## The title fades in, then the menu items slide in from the left one by one.
func _animate_intro() -> void:
	title.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(title, "modulate:a", 1.0, 0.8)
	await get_tree().process_frame
	var i := 0
	for item in menu_box.get_children():
		item.modulate.a = 0.0
		var slide := item.create_tween()
		slide.tween_interval(0.3 + 0.07 * i)
		slide.tween_property(item, "position:x", 0.0, 0.45).from(-60.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		slide.parallel().tween_property(item, "modulate:a", 1.0, 0.35)
		i += 1


## Glowing embers drifting up across the whole screen.
func _add_embers() -> void:
	var embers := CPUParticles2D.new()
	embers.amount = 50
	embers.lifetime = 8.0
	embers.preprocess = 8.0
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(900, 10)
	embers.position = Vector2(800, 930)
	embers.direction = Vector2(0, -1)
	embers.spread = 25.0
	embers.gravity = Vector2(0, -8)
	embers.initial_velocity_min = 30.0
	embers.initial_velocity_max = 90.0
	embers.scale_amount_min = 1.2
	embers.scale_amount_max = 3.2
	embers.color = Color(1.0, 0.45, 0.15, 0.9)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 0.7, 0.3, 0.0))
	fade.set_color(1, Color(0.8, 0.1, 0.05, 0.0))
	fade.add_point(0.15, Color(1, 0.55, 0.2, 1.0))
	embers.color_ramp = fade
	$UI.add_child(embers)
	$UI.move_child(embers, 2)


func _open_settings() -> void:
	_left_side.hide()
	_settings.show()


func _open_altar() -> void:
	_left_side.hide()
	record_label.hide()
	_altar.refresh()
	_altar.show()


func _close_panels() -> void:
	_settings.hide()
	_altar.hide()
	_left_side.show()
	record_label.show()
	var oath := Progress.active_oath()
	_oath_line.visible = oath > 0
	if oath > 0:
		_oath_line.text = "      HERO'S OATH %s SWORN  ·  +%d%% GOLD" % [
			["", "I", "II", "III", "IV", "V"][oath], roundi(ProgressionList.GOLD_PER_OATH * oath * 100.0)]
	if Progress.runs_played > 0:
		record_label.text = "BEST  %d / %d ROUNDS      RUNS WON  %d      GOLD  %d" % [
			Progress.best_rounds, ProgressionList.RUN_ROUNDS, Progress.runs_won, Progress.gold]
	else:
		record_label.text = ""
