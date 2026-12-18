extends PanelContainer
## The settings window (used by both the main menu and the pause menu).
## Changes are applied and saved right away. Emits "closed" on Back.

signal closed


func _ready() -> void:
	custom_minimum_size = Vector2(480, 0)
	add_theme_stylebox_override("panel", UiStyle.frame(Color(0.05, 0.032, 0.036, 0.97), UiStyle.BRONZE, 30.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	add_child(box)

	var title := UiStyle.label("Settings", 34, UiStyle.PARCHMENT, UiStyle.title_font(800, 1))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var line := UiStyle.divider(260, UiStyle.BRONZE)
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(line)

	var volume_row := HBoxContainer.new()
	var volume_label := Label.new()
	volume_label.text = "Volume"
	volume_label.custom_minimum_size = Vector2(170, 0)
	volume_row.add_child(volume_label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = Settings.master_volume
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(v): Settings.master_volume = v; _save())
	volume_row.add_child(slider)
	box.add_child(volume_row)

	_add_toggle(box, "Fullscreen", Settings.fullscreen, func(on): Settings.fullscreen = on; _save())
	_add_toggle(box, "Screen shake", Settings.screen_shake, func(on): Settings.screen_shake = on; _save())
	_add_toggle(box, "Damage numbers", Settings.damage_numbers, func(on): Settings.damage_numbers = on; _save())

	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(200, 48)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiStyle.style_button(back, false, 18)
	back.pressed.connect(func(): closed.emit())
	box.add_child(back)


func _add_toggle(box: VBoxContainer, text: String, value: bool, on_change: Callable) -> void:
	var check := CheckButton.new()
	check.text = text
	check.button_pressed = value
	check.toggled.connect(on_change)
	box.add_child(check)


func _save() -> void:
	Settings.apply()
	Settings.save_settings()
