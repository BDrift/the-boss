extends PanelContainer
## THE DARK ALTAR: spend souls on permanent perks (see progression_list.gd).

signal closed

var _list: VBoxContainer
var _souls_label: Label


func _ready() -> void:
	custom_minimum_size = Vector2(760, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var title := Label.new()
	title.text = "THE DARK ALTAR"
	title.add_theme_font_override("font", UiStyle.title_bold)
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", UiStyle.BLOOD_BRIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var info := Label.new()
	info.text = "Spend souls on perks that stay forever. You earn souls when the boss falls."
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_color_override("font_color", UiStyle.MUTED)
	box.add_child(info)
	_souls_label = Label.new()
	_souls_label.add_theme_font_size_override("font_size", 22)
	_souls_label.add_theme_color_override("font_color", UiStyle.SOUL)
	_souls_label.add_theme_font_override("font", UiStyle.numbers_font)
	_souls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_souls_label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(200, 48)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): closed.emit())
	box.add_child(back)
	refresh()


func refresh() -> void:
	_souls_label.text = "Souls: %d" % Progress.souls
	for child in _list.get_children():
		child.queue_free()
	for perk in ProgressionList.ALL:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var text := Label.new()
		var level := Progress.perk_level(perk["id"])
		var max_level: int = perk["costs"].size()
		text.text = "%s  (%d/%d)\n%s" % [perk["title"], level, max_level, String(perk["text"]).replace("{v}", str(perk["value"]))]
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_font_size_override("font_size", 15)
		row.add_child(text)
		var button := Button.new()
		button.custom_minimum_size = Vector2(150, 44)
		var cost := Progress.next_cost(perk)
		if cost < 0:
			button.text = "MAX"
			button.disabled = true
		else:
			button.text = "Buy: %d souls" % cost
			button.disabled = Progress.souls < cost
		button.pressed.connect(func(): if Progress.buy(perk): refresh())
		row.add_child(button)
		_list.add_child(row)
