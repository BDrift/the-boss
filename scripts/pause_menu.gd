extends CanvasLayer
## The pause menu: press Esc during the game.
## Resume, Settings, Main menu or Quit.

const MAIN_MENU := "res://scenes/ui/main_menu.tscn"

var _was_paused_by_game: bool = false
var _menu: VBoxContainer
var _settings: Control
@onready var _center: CenterContainer = $Center


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	var panel := PanelContainer.new()
	_center.add_child(panel)
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 12)
	panel.add_child(_menu)
	var title := Label.new()
	title.text = "Paused"
	title.theme_type_variation = &"Header"
	title.add_theme_font_size_override("font_size", 44)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu.add_child(title)
	_add_button("Resume", close).theme_type_variation = &"BigButton"
	_add_button("Settings", _open_settings)
	_add_button("Main menu", _to_main_menu)
	_add_button("Quit game", func(): get_tree().quit())
	_settings = load("res://scripts/settings_panel.gd").new()
	_settings.closed.connect(_close_settings)
	_settings.hide()
	_center.add_child(_settings)


func _add_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(300, 56)
	button.pressed.connect(action)
	_menu.add_child(button)
	return button


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func open() -> void:
	# Remember if the game was already paused (planning or upgrade screen).
	_was_paused_by_game = get_tree().paused
	get_tree().paused = true
	_menu.get_parent().show()
	_settings.hide()
	show()
	UiJuice.pop_in(_menu.get_parent())


func close() -> void:
	hide()
	get_tree().paused = _was_paused_by_game


func _open_settings() -> void:
	_menu.get_parent().hide()
	_settings.show()


func _close_settings() -> void:
	_settings.hide()
	_menu.get_parent().show()


func _to_main_menu() -> void:
	get_tree().paused = false
	Engine.time_scale = Effects.base_time_scale
	get_tree().change_scene_to_file(MAIN_MENU)
