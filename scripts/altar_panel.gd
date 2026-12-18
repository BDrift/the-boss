extends PanelContainer
## THE THRONE ROOM (main menu): spend gold on things that stay forever.
## (The file keeps its old name "altar_panel.gd" so older copies still load.)
## Three tabs of cards, built in code:
##   UNLOCKS       new options for every run (bought once)
##   PERKS         small bonuses with a few levels
##   HERO'S OATH   harder runs for more gold (opens after your first won run)
## Everything that can be bought is listed in progression_list.gd.

signal closed

const TABS := ["UNLOCKS", "PERKS", "HERO'S OATH"]
const GOLD := Color(1.0, 0.8, 0.3)
const CARD_BG := Color(0.09, 0.055, 0.06, 0.98)

var _tab: int = 0
var _tab_buttons: Array[Button] = []
var _gold_label: Label
var _hint_label: Label
var _grid: GridContainer
var _scroll: ScrollContainer


func _ready() -> void:
	custom_minimum_size = Vector2(1440, 740)
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.045, 0.025, 0.03, 0.97)
	frame.border_color = Color(0.55, 0.3, 0.12)
	frame.set_border_width_all(2)
	frame.border_width_top = 4
	frame.set_corner_radius_all(14)
	frame.shadow_color = Color(0, 0, 0, 0.6)
	frame.shadow_size = 30
	frame.content_margin_left = 34
	frame.content_margin_right = 34
	frame.content_margin_top = 22
	frame.content_margin_bottom = 22
	add_theme_stylebox_override("panel", frame)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	add_child(box)

	# --- Header: title on the left, gold on the right.
	var header := HBoxContainer.new()
	box.add_child(header)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 0)
	header.add_child(titles)
	var title := Label.new()
	title.theme_type_variation = &"Header"
	title.text = "The Throne Room"
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(1, 0.62, 0.28))
	titles.add_child(title)
	_hint_label = Label.new()
	_hint_label.add_theme_font_size_override("font_size", 17)
	_hint_label.add_theme_color_override("font_color", Color(0.72, 0.66, 0.62))
	titles.add_child(_hint_label)
	header.add_child(_make_gold_box())

	# --- Tabs.
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	box.add_child(tabs)
	for i in TABS.size():
		var tab_button := Button.new()
		tab_button.text = TABS[i]
		tab_button.custom_minimum_size = Vector2(230, 50)
		tab_button.add_theme_font_size_override("font_size", 20)
		tab_button.pressed.connect(_select_tab.bind(i))
		tabs.add_child(tab_button)
		_tab_buttons.append(tab_button)
	var line := HSeparator.new()
	box.add_child(line)

	# --- The cards.
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(center)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 16)
	_grid.add_theme_constant_override("v_separation", 16)
	center.add_child(_grid)

	# --- Back.
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(240, 50)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): closed.emit())
	box.add_child(back)
	refresh()


func refresh() -> void:
	_gold_label.text = "%d" % Progress.gold
	for i in _tab_buttons.size():
		_style_tab(_tab_buttons[i], i == _tab)
	for child in _grid.get_children():
		child.queue_free()
	var cards: Array = []
	match _tab:
		0:
			_hint_label.text = "Unlocks give you NEW OPTIONS in every run. Bought once, kept forever."
			_grid.columns = 5
			for unlock in ProgressionList.UNLOCKS:
				cards.append(_unlock_card(unlock))
		1:
			_hint_label.text = "Perks are small bonuses for every run. Each has a few levels."
			_grid.columns = 6
			for perk in ProgressionList.ALL:
				cards.append(_perk_card(perk))
		2:
			_hint_label.text = "Swear an oath for a harder run and more gold. Beat an oath to open the next."
			_grid.columns = 6
			cards.append(_oath_card(0))
			for i in ProgressionList.OATHS.size():
				cards.append(_oath_card(i + 1))
	for card in cards:
		_grid.add_child(card)
	UiJuice.deal_in(cards, 0.04)


func _select_tab(index: int) -> void:
	if index == _tab:
		return
	_tab = index
	_scroll.scroll_vertical = 0
	refresh()


# ---------------------------------------------------------------- Cards

## Unlock: a big emblem, the name, what it opens, and the price.
func _unlock_card(unlock: Dictionary) -> Control:
	var owned := Progress.unlocks.has(unlock["id"])
	var color: Color = unlock["color"]
	var card := _card(Vector2(256, 420), color, owned)
	var box := _card_box(card)
	box.add_child(_emblem(String(unlock["title"]).substr(0, 1), color, owned))
	box.add_child(_label(unlock["title"], 24, color.lightened(0.35), true))
	var text := _label(unlock["text"], 16, Color(0.86, 0.82, 0.78))
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(text)
	if owned:
		box.add_child(_stamp("OWNED", Color(0.45, 1.0, 0.5)))
	else:
		var cost: int = unlock["cost"]
		var buy := _buy_button("UNLOCK   %d" % cost, cost)
		buy.pressed.connect(func():
			if Progress.buy_unlock(unlock):
				_bought(card)
			else:
				UiJuice.shake(buy))
		box.add_child(buy)
	return card


## Perk: name, what it does now -> next level, level pips, price.
func _perk_card(perk: Dictionary) -> Control:
	var level := Progress.perk_level(perk["id"])
	var max_level: int = perk["costs"].size()
	var cost := Progress.next_cost(perk)
	var maxed := cost < 0
	var card := _card(Vector2(212, 300), GOLD.darkened(0.15), maxed)
	var box := _card_box(card)
	box.add_child(_label(perk["title"], 20, Color(1, 0.86, 0.62), true))
	var text := _label(String(perk["text"]).replace("{v}", str(perk["value"])), 15, Color(0.84, 0.8, 0.76))
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(text)
	if level > 0:
		box.add_child(_label("now: %s" % _perk_total(perk, level), 14, Color(0.6, 0.9, 1.0)))
	box.add_child(_label("●".repeat(level) + "○".repeat(max_level - level), 22, GOLD))
	if maxed:
		box.add_child(_stamp("MAX", GOLD))
	else:
		var buy := _buy_button("BUY   %d" % cost, cost)
		buy.pressed.connect(func():
			if Progress.buy(perk):
				_bought(card)
			else:
				UiJuice.shake(buy))
		box.add_child(buy)
	return card


## The total a perk gives at this level, e.g. "+20 mana" or "+16%".
func _perk_total(perk: Dictionary, level: int) -> String:
	var total: float = float(perk["value"]) * level
	var text: String = perk["text"]
	return ("+%d%%" if "{v}%" in text else "+%d") % roundi(total)


## Oath card. Level 0 = "no oath".
func _oath_card(level: int) -> Control:
	var open := level <= Progress.max_oath()
	var chosen := level == Progress.active_oath()
	var beaten := level > 0 and level <= Progress.best_oath_won
	var color := Color(1.0, 0.35, 0.25) if level > 0 else Color(0.75, 0.72, 0.68)
	var card := _card(Vector2(212, 360), color if open else Color(0.4, 0.35, 0.35), chosen)
	var box := _card_box(card)
	var roman := ["-", "I", "II", "III", "IV", "V"]
	box.add_child(_emblem(roman[level], color if open else Color(0.35, 0.3, 0.3), chosen))
	if level == 0:
		box.add_child(_label("No Oath", 22, Color(0.9, 0.86, 0.8), true))
		var plain := _label("A normal run.", 15, Color(0.8, 0.76, 0.72))
		plain.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(plain)
	else:
		var oath: Dictionary = ProgressionList.OATHS[level - 1]
		box.add_child(_label(oath["title"], 20, color.lightened(0.3) if open else Color(0.6, 0.55, 0.55), true))
		var rule := _label("Adds: " + String(oath["text"]), 15, Color(0.84, 0.8, 0.76))
		rule.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(rule)
		box.add_child(_label("+%d%% gold" % roundi(ProgressionList.GOLD_PER_OATH * level * 100.0), 16, GOLD))
	if not open:
		box.add_child(_stamp("LOCKED", Color(0.6, 0.55, 0.55)))
		var why := "Win a run first" if Progress.best_oath_won < 0 else "Beat Oath %s first" % roman[level - 1]
		box.add_child(_label(why, 13, Color(0.6, 0.55, 0.55)))
	elif chosen:
		box.add_child(_stamp("SWORN", color.lightened(0.2)))
	else:
		var pick := Button.new()
		pick.text = "SWEAR" if level > 0 else "CHOOSE"
		pick.custom_minimum_size = Vector2(0, 44)
		pick.add_theme_font_size_override("font_size", 18)
		pick.pressed.connect(func():
			Progress.selected_oath = level
			Progress.save_progress()
			Effects.play_sound(self, "upgrade_pick", -4.0)
			refresh())
		box.add_child(pick)
	if beaten:
		box.add_child(_label("Beaten", 13, Color(0.45, 1.0, 0.5)))
	return card


# ---------------------------------------------------------------- Building blocks

## A dark card with a coloured frame. "highlight" = brighter frame and a glow.
func _card(size: Vector2, color: Color, highlight: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = size
	var style := StyleBoxFlat.new()
	style.bg_color = CARD_BG
	style.border_color = color if highlight else color.darkened(0.45)
	style.set_border_width_all(2)
	style.border_width_top = 6
	style.set_corner_radius_all(12)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 16
	style.content_margin_bottom = 14
	style.shadow_color = Color(color, 0.35 if highlight else 0.0)
	style.shadow_size = 16 if highlight else 0
	card.add_theme_stylebox_override("panel", style)
	# The frame lights up under the mouse.
	card.mouse_entered.connect(func():
		style.border_color = color.lightened(0.15)
		style.shadow_color = Color(color, 0.45)
		style.shadow_size = 20)
	card.mouse_exited.connect(func():
		style.border_color = color if highlight else color.darkened(0.45)
		style.shadow_color = Color(color, 0.35 if highlight else 0.0)
		style.shadow_size = 16 if highlight else 0)
	return card


func _card_box(card: Control) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	return box


func _label(text: String, size: int, color: Color, header: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	if header:
		label.theme_type_variation = &"Header"
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## A round coloured badge with a big letter (the card's "icon").
func _emblem(letter: String, color: Color, bright: bool) -> Control:
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(96, 96)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = color.darkened(0.55 if not bright else 0.35)
	style.border_color = color if bright else color.darkened(0.2)
	style.set_border_width_all(4)
	style.set_corner_radius_all(48)
	style.shadow_color = Color(color, 0.5 if bright else 0.2)
	style.shadow_size = 14
	badge.add_theme_stylebox_override("panel", style)
	var text := _label(letter, 44, color.lightened(0.5), true)
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(text)
	holder.add_child(badge)
	return holder


## "OWNED" / "MAX" / "LOCKED" written like a stamp.
func _stamp(text: String, color: Color) -> Control:
	var stamp := PanelContainer.new()
	stamp.custom_minimum_size = Vector2(0, 44)
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color, 0.08)
	style.border_color = Color(color, 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	stamp.add_theme_stylebox_override("panel", style)
	var label := _label(text, 18, color, true)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stamp.add_child(label)
	return stamp


## A gold "buy" button. Greyed out (but still clickable: it shakes) when you
## can't afford it, and says how much gold is missing.
func _buy_button(text: String, cost: int) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 44)
	button.add_theme_font_size_override("font_size", 17)
	var afford := Progress.gold >= cost
	if afford:
		button.text = text + " gold"
		button.add_theme_color_override("font_color", GOLD)
		button.add_theme_color_override("font_hover_color", GOLD.lightened(0.3))
	else:
		button.text = "need %d more gold" % (cost - Progress.gold)
		button.modulate = Color(1, 1, 1, 0.55)
	return button


## The gold counter in the top right: a coin and the number.
func _make_gold_box() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var coin := PanelContainer.new()
	coin.custom_minimum_size = Vector2(44, 44)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = GOLD.darkened(0.15)
	style.border_color = GOLD.lightened(0.35)
	style.set_border_width_all(3)
	style.set_corner_radius_all(22)
	style.shadow_color = Color(GOLD, 0.5)
	style.shadow_size = 12
	coin.add_theme_stylebox_override("panel", style)
	row.add_child(coin)
	_gold_label = Label.new()
	_gold_label.theme_type_variation = &"Header"
	_gold_label.add_theme_font_size_override("font_size", 44)
	_gold_label.add_theme_color_override("font_color", GOLD)
	row.add_child(_gold_label)
	var word := Label.new()
	word.text = "gold"
	word.add_theme_font_size_override("font_size", 20)
	word.add_theme_color_override("font_color", GOLD.darkened(0.2))
	row.add_child(word)
	return row


## Something was bought: a flash on the card, the gold counter jumps.
func _bought(card: Control) -> void:
	Effects.play_sound(self, "buy")
	UiJuice.punch(card, 0.12)
	var flash := card.create_tween()
	flash.tween_property(card, "modulate", Color(1.8, 1.5, 1.1), 0.08)
	flash.tween_property(card, "modulate", Color.WHITE, 0.3)
	await flash.finished
	refresh()
	UiJuice.punch(_gold_label, 0.25)


func _style_tab(button: Button, selected: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.32, 0.1, 0.05, 0.95) if selected else Color(0.1, 0.06, 0.06, 0.9)
	style.border_color = Color(1, 0.55, 0.25) if selected else Color(0.4, 0.25, 0.18)
	style.set_border_width_all(2)
	style.border_width_bottom = 4 if selected else 2
	style.set_corner_radius_all(8)
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color(1, 0.9, 0.75) if selected else Color(0.7, 0.62, 0.58))
