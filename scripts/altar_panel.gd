extends PanelContainer
## THE THRONE ROOM (main menu): spend gold on things that stay forever.
## (The file keeps its old name "altar_panel.gd" so older copies still load.)
##   UNLOCKS  new options for every run (bought once).
##   PERKS    small bonuses with a few levels.
## Everything that can be bought is listed in progression_list.gd.

signal closed

var _list: VBoxContainer
var _gold_label: Label


func _ready() -> void:
	custom_minimum_size = Vector2(820, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var title := Label.new()
	title.theme_type_variation = &"Header"
	title.text = "The Throne Room"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1, 0.72, 0.3))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var info := Label.new()
	info.text = "Spend gold on things that stay forever. You earn gold when a run ends."
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_color_override("font_color", Color(0.75, 0.72, 0.7))
	box.add_child(info)
	_gold_label = Label.new()
	_gold_label.add_theme_font_size_override("font_size", 24)
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.3))
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_gold_label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 470)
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
	_gold_label.text = "Gold: %d" % Progress.gold
	for child in _list.get_children():
		child.queue_free()
	_add_header("UNLOCKS  -  new options for every run")
	for unlock in ProgressionList.UNLOCKS:
		var owned := Progress.unlocks.has(unlock["id"])
		var button_text := "Owned" if owned else "Unlock: %d gold" % unlock["cost"]
		var row := _add_row(unlock["title"], unlock["text"], unlock["color"], button_text,
			owned or Progress.gold < int(unlock["cost"]))
		row.pressed.connect(func():
			if Progress.buy_unlock(unlock):
				UiJuice.punch(_gold_label)
				refresh())
	_add_header("PERKS  -  small bonuses")
	for perk in ProgressionList.ALL:
		var level := Progress.perk_level(perk["id"])
		var max_level: int = perk["costs"].size()
		var cost := Progress.next_cost(perk)
		var title := "%s  (%d/%d)" % [perk["title"], level, max_level]
		var text := String(perk["text"]).replace("{v}", str(perk["value"]))
		var row := _add_row(title, text, Color(0.9, 0.85, 0.8), "MAX" if cost < 0 else "Buy: %d gold" % cost,
			cost < 0 or Progress.gold < cost)
		row.pressed.connect(func():
			if Progress.buy(perk):
				refresh())


func _add_header(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color(1, 0.5, 0.3))
	_list.add_child(label)


## One line: name + description on the left, a buy button on the right.
## Returns the button so the caller can connect it.
func _add_row(title: String, text: String, color: Color, button_text: String, disabled: bool) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	var name_label := Label.new()
	name_label.text = title
	name_label.add_theme_font_size_override("font_size", 17)
	name_label.add_theme_color_override("font_color", color)
	texts.add_child(name_label)
	var info := Label.new()
	info.text = text
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 14)
	info.add_theme_color_override("font_color", Color(0.78, 0.75, 0.72))
	texts.add_child(info)
	row.add_child(texts)
	var button := Button.new()
	button.custom_minimum_size = Vector2(170, 44)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.text = button_text
	button.disabled = disabled
	row.add_child(button)
	_list.add_child(row)
	return button
