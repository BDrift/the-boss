extends Node2D
## THE MAIN MENU (the first scene when you press F5).
## The arena and the boss are shown in the background with a slowly
## drifting camera. Play starts the game (scenes/main.tscn).

const GAME_SCENE := "res://scenes/main.tscn"

@onready var camera: Camera2D = $Camera2D
@onready var menu_box: VBoxContainer = %MenuBox
@onready var record_label: Label = %RecordLabel
@onready var center: CenterContainer = %PanelCenter

var _time := 0.0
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
	_add_button("Play", func(): get_tree().change_scene_to_file(GAME_SCENE))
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
	# Developer option: "-- --shot=file.png" saves a screenshot of the menu and quits.
	for arg in args:
		if arg.begins_with("--shot="):
			await get_tree().create_timer(1.5).timeout
			get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--shot="))
			get_tree().quit()


func _process(delta: float) -> void:
	_time += delta
	camera.offset = Vector2(sin(_time * 0.15) * 120.0, cos(_time * 0.11) * 50.0)


func _add_button(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(300, 56)
	button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(action)
	menu_box.add_child(button)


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
