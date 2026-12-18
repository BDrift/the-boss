extends Node3D
## THE MAIN MENU (the first scene when you press F5).
## The arena and the boss are shown in the background with a slowly
## turning camera. Play starts the game (scenes/main.tscn).

const GAME_SCENE := "res://scenes/main.tscn"

@onready var camera_pivot: Node3D = $CameraPivot
@onready var menu_box: VBoxContainer = %MenuBox
@onready var record_label: Label = %RecordLabel
@onready var center: CenterContainer = %PanelCenter
@onready var title: Label = %Title

var _settings: Control
var _altar: Control


func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = Effects.base_time_scale
	# The automatic test skips the menu and starts the game directly.
	var args := OS.get_cmdline_user_args()
	if "--autotest" in args:
		get_tree().change_scene_to_file.call_deferred(GAME_SCENE)
		return
	_add_button("Play", func(): get_tree().change_scene_to_file(GAME_SCENE)).theme_type_variation = &"BigButton"
	_add_button("The Dark Altar", _open_altar)
	_add_button("Settings", _open_settings)
	_add_button("Quit", func(): get_tree().quit())
	_settings = load("res://scripts/settings_panel.gd").new()
	_settings.closed.connect(_close_panels)
	center.add_child(_settings)
	_altar = load("res://scripts/altar_panel.gd").new()
	_altar.closed.connect(_close_panels)
	center.add_child(_altar)
	_close_panels()
	_animate_intro()
	_add_embers()
	# Developer option: "-- --shot=file.png" saves a screenshot of the menu and quits.
	for arg in args:
		if arg.begins_with("--shot="):
			await get_tree().create_timer(1.5).timeout
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot="))
			get_tree().quit()


func _process(delta: float) -> void:
	camera_pivot.rotation.y += delta * 0.08
	# The title glows like embers: slowly brighter and darker.
	var t := Time.get_ticks_msec() / 1000.0
	title.modulate = Color(1, 1, 1).lerp(Color(1.35, 1.1, 0.9), 0.5 + 0.5 * sin(t * 1.7) * sin(t * 0.63))


func _add_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(320, 60)
	button.add_theme_font_size_override("font_size", 24)
	button.pressed.connect(action)
	menu_box.add_child(button)
	return button


## The title drops in, then the buttons slide in from the left one by one.
func _animate_intro() -> void:
	title.pivot_offset = Vector2(title.size.x / 2.0, title.size.y / 2.0)
	title.scale = Vector2(1.6, 1.6)
	title.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(title, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(title, "modulate:a", 1.0, 0.4)
	await get_tree().process_frame
	var i := 0
	for button in menu_box.get_children():
		var goal_x: float = button.position.x
		button.position.x = goal_x - 420.0
		button.modulate.a = 0.0
		var slide := button.create_tween()
		slide.tween_interval(0.35 + 0.08 * i)
		slide.tween_property(button, "position:x", goal_x, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		slide.parallel().tween_property(button, "modulate:a", 1.0, 0.25)
		i += 1


## Glowing embers drifting up across the whole screen.
func _add_embers() -> void:
	var embers := CPUParticles2D.new()
	embers.amount = 60
	embers.lifetime = 7.0
	embers.preprocess = 7.0
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(900, 10)
	embers.position = Vector2(800, 930)
	embers.direction = Vector2(0, -1)
	embers.spread = 25.0
	embers.gravity = Vector2(0, -8)
	embers.initial_velocity_min = 40.0
	embers.initial_velocity_max = 110.0
	embers.scale_amount_min = 1.5
	embers.scale_amount_max = 4.0
	embers.color = Color(1.0, 0.45, 0.15, 0.9)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 0.7, 0.3, 0.0))
	fade.set_color(1, Color(0.8, 0.1, 0.05, 0.0))
	fade.add_point(0.15, Color(1, 0.55, 0.2, 1.0))
	embers.color_ramp = fade
	$UI.add_child(embers)
	$UI.move_child(embers, 0)


func _open_settings() -> void:
	menu_box.hide()
	_settings.show()


func _open_altar() -> void:
	menu_box.hide()
	_altar.refresh()
	_altar.show()


func _close_panels() -> void:
	_settings.hide()
	_altar.hide()
	menu_box.show()
	if Progress.runs_played > 0:
		record_label.text = "Best: %d rounds survived    Souls: %d" % [Progress.best_rounds, Progress.souls]
	else:
		record_label.text = ""
