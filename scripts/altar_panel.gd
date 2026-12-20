extends PanelContainer
## THE THRONE ROOM (main menu): spend gold on things that stay forever.
## (The file keeps its old name "altar_panel.gd" so older copies still load.)
## It covers the whole screen. Three tabs of cards, built in code:
##   UNLOCKS       new options for every run (bought once)
##   PERKS         small bonuses with a few levels
##   HERO'S OATH   harder runs for more gold (opens after your first won run)
## Everything that can be bought is listed in progression_list.gd.
## Colours and fonts come from ui_style.gd, the icons from ui_icon.gd.

signal closed

const TABS := ["Unlocks", "Perks", "Hero's Oath"]
const HINTS := [
	"Unlocks give you new options in every run. Bought once, kept forever.",
	"Perks are small bonuses for every run. Each has a few levels.",
	"Swear an oath for a harder run and more gold. Beat an oath to open the next one.",
]
## Which drawn icon each unlock / perk shows (see ui_icon.gd).
const ICONS := {
	"forbidden_tomes": "book", "war_drums": "drum", "blood_evolution": "drop",
	"hell_portal": "portal", "crown_of_ashes": "crown",
	"hoard": "coin", "demon_hide": "shield", "brutal_strength": "hammer",
	"dark_legion": "banner", "imp_breeder": "flame", "brute_pact": "chain",
	"fire_born": "flame", "dread_lord": "horns", "fate_weaver": "cards",
	"wide_choice": "cards", "extra_wave": "arrows",
}
const ROMAN := ["0", "I", "II", "III", "IV", "V"]

var _tab: int = 0
var _tab_buttons: Array[Button] = []
var _tab_counts: Array[Label] = []
var _gold_label: Label
var _hint_label: Label
var _grid: GridContainer
var _scroll: ScrollContainer


func _ready() -> void:
	# Full screen: a dark veil over the 3D scene, with dark edges.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := StyleBoxFlat.new()
	veil.bg_color = Color(0.015, 0.008, 0.01, 0.9)
	add_theme_stylebox_override("panel", veil)
	var vignette := UiStyle.shade(true, 0.85)
	add_child(vignette)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 90)
	margin.add_theme_constant_override("margin_right", 90)
	margin.add_theme_constant_override("margin_top", 46)
	margin.add_theme_constant_override("margin_bottom", 36)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	margin.add_child(box)

	# --- Header: title on the left, gold on the right.
	var header := HBoxContainer.new()
	box.add_child(header)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 2)
	header.add_child(titles)
	titles.add_child(UiStyle.kicker("Between runs", 15))
	var title := UiStyle.label("The Throne Room", 54, UiStyle.PARCHMENT, UiStyle.title_font(800, 1))
	titles.add_child(title)
	header.add_child(_make_gold_box())

	# --- Tabs: text with a gold line under the chosen one.
	box.add_child(_spacer(26))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 34)
	box.add_child(tabs)
	for i in TABS.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var tab_button := Button.new()
		tab_button.text = TABS[i].to_upper()
		tab_button.set_meta("no_juice", true)
		tab_button.add_theme_font_override("font", UiStyle.title_font(700, 3))
		tab_button.add_theme_font_size_override("font_size", 22)
		tab_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		tab_button.pressed.connect(_select_tab.bind(i))
		row.add_child(tab_button)
		var count := UiStyle.label("", 15, UiStyle.MUTED)
		count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(count)
		tabs.add_child(row)
		_tab_buttons.append(tab_button)
		_tab_counts.append(count)
	var rule := ColorRect.new()
	rule.color = Color(UiStyle.BRONZE, 0.45)
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)
	box.add_child(_spacer(14))
	_hint_label = UiStyle.label("", 18, UiStyle.MUTED)
	box.add_child(_hint_label)
	box.add_child(_spacer(18))

	# --- The cards.
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(center)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 18)
	_grid.add_theme_constant_override("v_separation", 18)
	center.add_child(_grid)

	# --- Footer: back.
	box.add_child(_spacer(14))
	var footer := HBoxContainer.new()
	box.add_child(footer)
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(200, 50)
	UiStyle.style_button(back, false, 18)
	back.pressed.connect(func(): closed.emit())
	footer.add_child(back)
	var esc := UiStyle.label("   Esc", 15, UiStyle.MUTED.darkened(0.3))
	esc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(esc)
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()


func refresh() -> void:
	_gold_label.text = "%d" % Progress.gold
	_update_tabs()
	_hint_label.text = HINTS[_tab]
	if _tab == 2 and Progress.max_oath() == 0:
		_hint_label.text = "Win a run to open the Hero's Oath: harder runs for more gold."
	for child in _grid.get_children():
		child.queue_free()
	var cards: Array = []
	match _tab:
		0:
			_grid.columns = 5
			for unlock in ProgressionList.UNLOCKS:
				cards.append(_unlock_card(unlock))
		1:
			_grid.columns = 4
			for perk in ProgressionList.ALL:
				cards.append(_perk_card(perk))
		2:
			_grid.columns = 6
			for i in ProgressionList.OATHS.size() + 1:
				cards.append(_oath_card(i))
	for card in cards:
		_grid.add_child(card)
	UiJuice.deal_in(cards, 0.035)


func _select_tab(index: int) -> void:
	if index == _tab:
		return
	Effects.play_sound(self, "ui_click", -6.0)
	_tab = index
	_scroll.scroll_vertical = 0
	refresh()


func _update_tabs() -> void:
	var owned := 0
	for unlock in ProgressionList.UNLOCKS:
		if Progress.unlocks.has(unlock["id"]):
			owned += 1
	var levels := 0
	var max_levels := 0
	for perk in ProgressionList.ALL:
		levels += Progress.perk_level(perk["id"])
		max_levels += perk["costs"].size()
	_tab_counts[0].text = "%d/%d" % [owned, ProgressionList.UNLOCKS.size()]
	_tab_counts[1].text = "%d/%d" % [levels, max_levels]
	if Progress.max_oath() == 0:
		_tab_counts[2].text = "locked"
	else:
		_tab_counts[2].text = ROMAN[Progress.active_oath()] if Progress.active_oath() > 0 else "-"
	for i in _tab_buttons.size():
		var chosen := i == _tab
		var line := StyleBoxFlat.new()
		line.bg_color = Color(0, 0, 0, 0)
		line.border_color = UiStyle.GOLD if chosen else Color(0, 0, 0, 0)
		line.border_width_bottom = 3
		line.content_margin_bottom = 12
		line.content_margin_top = 6
		var hover := line.duplicate() as StyleBoxFlat
		if not chosen:
			hover.border_color = Color(UiStyle.BRONZE, 0.7)
		for state in ["normal", "pressed"]:
			_tab_buttons[i].add_theme_stylebox_override(state, line)
		_tab_buttons[i].add_theme_stylebox_override("hover", hover)
		var text_color := UiStyle.GOLD if chosen else UiStyle.MUTED
		_tab_buttons[i].add_theme_color_override("font_color", text_color)
		_tab_buttons[i].add_theme_color_override("font_hover_color", UiStyle.PARCHMENT)
		_tab_buttons[i].add_theme_color_override("font_pressed_color", UiStyle.GOLD)
		_tab_counts[i].add_theme_color_override("font_color", UiStyle.GOLD.darkened(0.3) if chosen else UiStyle.MUTED.darkened(0.3))


# ---------------------------------------------------------------- Cards

## Unlock: big emblem, name, what it opens, price.
func _unlock_card(unlock: Dictionary) -> Control:
	var owned := Progress.unlocks.has(unlock["id"])
	var accent: Color = unlock["color"]
	var parts := _card(Vector2(262, 440), accent, owned, ICONS.get(unlock["id"], "rune"), "")
	var card: PanelContainer = parts[0]
	var body: VBoxContainer = parts[1]
	body.add_child(_centered(UiStyle.kicker("Unlock", 13, accent)))
	body.add_child(_title(unlock["title"]))
	body.add_child(_centered_divider(accent))
	body.add_child(_text(unlock["text"]))
	if _horde_only_now(unlock):
		body.add_child(_centered(UiStyle.label("HORDE MODE ONLY - no effect in the duel", 13, Color(1.0, 0.6, 0.35))))
	if owned:
		body.add_child(_status("Owned", Color(0.5, 0.95, 0.55)))
	else:
		var cost: int = unlock["cost"]
		body.add_child(_buy_button(cost, "Unlock", func(): return Progress.buy_unlock(unlock), card))
	return card


## True when the duel test is ON and this unlock/perk only works in the horde
## game ("horde_only" in progression_list.gd). It can still be bought.
func _horde_only_now(item: Dictionary) -> bool:
	return DuelSettings.enabled() and item.get("horde_only", false)


## Perk: name, what it does, level diamonds, price.
func _perk_card(perk: Dictionary) -> Control:
	var level := Progress.perk_level(perk["id"])
	var max_level: int = perk["costs"].size()
	var cost := Progress.next_cost(perk)
	var maxed := cost < 0
	var accent := UiStyle.GOLD
	var parts := _card(Vector2(330, 168), accent, maxed, ICONS.get(perk["id"], "rune"), "", false, true)
	var card: PanelContainer = parts[0]
	var body: VBoxContainer = parts[1]
	body.add_child(_title(perk["title"], 19))
	var pips := UiIcon.new()
	pips.icon = "pips"
	pips.level = level
	pips.max_level = max_level
	pips.color = accent
	pips.custom_minimum_size = Vector2(0, 14)
	body.add_child(pips)
	body.add_child(_text(String(perk["text"]).replace("{v}", str(perk["value"])), 14))
	if _horde_only_now(perk):
		body.add_child(_centered(UiStyle.label("Horde mode only", 13, Color(1.0, 0.6, 0.35))))
	if level > 0:
		body.add_child(_centered(UiStyle.label("Now: " + _perk_total(perk, level), 14, Color(0.6, 0.85, 1.0))))
	var bottom: Control
	if maxed:
		bottom = _status("Max level", accent)
	else:
		bottom = _buy_button(cost, "Buy", func(): return Progress.buy(perk), card, true)
	bottom.custom_minimum_size.y = 36
	body.add_child(bottom)
	return card


## The total a perk gives at this level, e.g. "+20" or "+16%".
func _perk_total(perk: Dictionary, level: int) -> String:
	var total: float = float(perk["value"]) * level
	var text: String = perk["text"]
	return ("+%d%%" if "{v}%" in text else "+%d") % roundi(total)


## Oath card. Level 0 = "no oath".
func _oath_card(level: int) -> Control:
	var open := level <= Progress.max_oath()
	var chosen := level == Progress.active_oath()
	var beaten := level > 0 and level <= Progress.best_oath_won
	var accent := Color(1.0, 0.38, 0.25) if level > 0 else UiStyle.PARCHMENT.darkened(0.15)
	var parts := _card(Vector2(200, 410), accent, chosen, "shield", ROMAN[level] if level > 0 else "-", not open)
	var card: PanelContainer = parts[0]
	var body: VBoxContainer = parts[1]
	if level == 0:
		body.add_child(_centered(UiStyle.kicker("Normal run", 13, accent)))
		body.add_child(_title("No Oath", 20))
		body.add_child(_centered_divider(accent))
		body.add_child(_text("The hero as he is.", 15))
	else:
		var oath: Dictionary = ProgressionList.OATHS[level - 1]
		body.add_child(_centered(UiStyle.kicker("Oath " + ROMAN[level], 13, accent)))
		body.add_child(_title(oath["title"], 19))
		body.add_child(_centered_divider(accent))
		body.add_child(_text("Adds: " + String(oath["text"]), 15))
		body.add_child(_centered(UiStyle.label("+%d%% gold" % roundi(ProgressionList.GOLD_PER_OATH * level * 100.0), 16, UiStyle.GOLD)))
	if beaten:
		body.add_child(_centered(UiStyle.label("Beaten", 14, Color(0.5, 0.95, 0.55))))
	if not open:
		var why := "Win a run first" if Progress.best_oath_won < 0 else "Beat Oath %s first" % ROMAN[level - 1]
		body.add_child(_centered(UiStyle.label(why, 14, UiStyle.MUTED)))
		body.add_child(_status("Locked", UiStyle.MUTED))
	elif chosen:
		body.add_child(_status("Sworn", accent.lightened(0.2)))
	else:
		var pick := Button.new()
		pick.text = "Swear" if level > 0 else "Choose"
		pick.custom_minimum_size = Vector2(0, 46)
		UiStyle.style_button(pick, false, 16)
		pick.pressed.connect(func():
			Progress.selected_oath = level
			Progress.save_progress()
			Effects.play_sound(self, "upgrade_pick", -4.0)
			refresh())
		body.add_child(pick)
	return card


# ---------------------------------------------------------------- Building blocks

## A card: a tinted picture area with a drawn emblem on top, the text below.
## Returns [card, body] (add the text to body). "highlight" = coloured frame.
## "wide" = picture on the left, text on the right (the small perk cards).
func _card(card_size: Vector2, accent: Color, highlight: bool, icon_name: String, icon_text: String, locked: bool = false, wide: bool = false) -> Array:
	var card := PanelContainer.new()
	card.custom_minimum_size = card_size
	var border := accent.darkened(0.1) if highlight else UiStyle.BRONZE_DARK.lightened(0.1)
	var style := UiStyle.frame(Color(0.055, 0.035, 0.038, 0.97), border, 0.0)
	if highlight:
		style.set_border_width_all(2)
		style.shadow_color = Color(accent, 0.3)
		style.shadow_size = 18
		style.shadow_offset = Vector2.ZERO
	card.add_theme_stylebox_override("panel", style)
	if locked:
		card.modulate = Color(0.62, 0.58, 0.58)
	var column: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)

	# Picture area: dark, tinted with the card's colour, with a line under it.
	var art := PanelContainer.new()
	art.custom_minimum_size = Vector2(112, 0) if wide else Vector2(0, 150)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art_style := StyleBoxFlat.new()
	art_style.bg_color = accent.darkened(0.86)
	art_style.border_color = Color(accent, 0.45)
	art_style.corner_radius_top_left = 3
	if wide:
		art_style.border_width_right = 1
		art_style.corner_radius_bottom_left = 3
	else:
		art_style.border_width_bottom = 1
		art_style.corner_radius_top_right = 3
	art.add_theme_stylebox_override("panel", art_style)
	art.add_child(UiStyle.shade(true, 0.6))
	var icon := UiIcon.new()
	icon.icon = icon_name
	icon.text = icon_text
	icon.emblem = true
	icon.color = accent.lightened(0.1)
	icon.dim = locked
	icon.custom_minimum_size = Vector2(96, 96) if wide else Vector2(128, 128)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.add_child(icon)
	column.add_child(art)

	var pad := MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 16)
	pad.add_theme_constant_override("margin_right", 16)
	pad.add_theme_constant_override("margin_top", 12 if wide else 14)
	pad.add_theme_constant_override("margin_bottom", 12 if wide else 14)
	column.add_child(pad)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6 if wide else 9)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(body)

	# Under the mouse: the frame turns gold and the card grows a little.
	card.mouse_entered.connect(func():
		style.border_color = UiStyle.GOLD
		style.shadow_color = Color(accent, 0.4)
		style.shadow_size = 22
		style.shadow_offset = Vector2.ZERO
		icon.set_color(accent.lightened(0.35))
		card.pivot_offset = card.size / 2.0
		card.create_tween().tween_property(card, "scale", Vector2.ONE * 1.025, 0.12))
	card.mouse_exited.connect(func():
		style.border_color = border
		style.shadow_color = Color(accent, 0.3) if highlight else Color(0, 0, 0, 0.55)
		style.shadow_size = 18 if highlight else 14
		style.shadow_offset = Vector2.ZERO if highlight else Vector2(0, 6)
		icon.set_color(accent.lightened(0.1))
		card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.12))
	return [card, body]


func _title(text: String, font_size: int = 22) -> Label:
	var label := UiStyle.label(text, font_size, UiStyle.PARCHMENT, UiStyle.title_font(800))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _text(text: String, font_size: int = 16) -> Label:
	var label := UiStyle.label(text, font_size, UiStyle.MUTED.lightened(0.15))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	label.add_theme_constant_override("outline_size", 0)
	return label


func _centered(label: Label) -> Label:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _centered_divider(accent: Color) -> Control:
	var line := UiStyle.divider(150, Color(accent, 0.8))
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return line


## A quiet status line at the bottom of a card ("Owned", "Max level"...).
func _status(text: String, color: Color) -> Control:
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(0, 46)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color, 0.06)
	style.border_color = Color(color, 0.5)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	box.add_theme_stylebox_override("panel", style)
	var label := UiStyle.label(text.to_upper(), 14, color, UiStyle.title_font(700, 3))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(label)
	return box


## The buy button: "UNLOCK · 30 GOLD". Greyed out (but it still shakes when
## clicked) when you can't afford it, and then says how much is missing.
## "short" = only the price (for the small perk cards).
func _buy_button(cost: int, verb: String, buy: Callable, card: Control, short: bool = false) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 46)
	var afford := Progress.gold >= cost
	UiStyle.style_button(button, afford, 14)
	if afford:
		button.text = "%s  ·  %d gold" % [verb, cost]
	else:
		button.text = "%d gold" % cost if short else "%d gold  ·  need %d" % [cost, cost - Progress.gold]
		button.add_theme_color_override("font_color", UiStyle.MUTED.darkened(0.15))
	button.pressed.connect(func():
		if buy.call():
			_bought(card)
		else:
			Effects.play_sound(self, "no_mana", -4.0)
			UiJuice.shake(button))
	return button


## The gold counter in the top right: a drawn coin and the number.
func _make_gold_box() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := UiStyle.frame(Color(0.06, 0.04, 0.03, 0.9), UiStyle.BRONZE, 12.0)
	style.content_margin_left = 18
	style.content_margin_right = 22
	panel.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var coin := UiIcon.new()
	coin.icon = "coin"
	coin.color = UiStyle.GOLD
	coin.custom_minimum_size = Vector2(46, 46)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(coin)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", -4)
	row.add_child(texts)
	texts.add_child(UiStyle.kicker("Gold", 12, UiStyle.GOLD.darkened(0.3)))
	_gold_label = UiStyle.label("0", 34, UiStyle.GOLD, UiStyle.title_font(800))
	texts.add_child(_gold_label)
	return panel


func _spacer(height: float) -> Control:
	var space := Control.new()
	space.custom_minimum_size = Vector2(0, height)
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return space


## Something was bought: a flash on the card, the gold counter jumps.
func _bought(card: Control) -> void:
	Effects.play_sound(self, "buy")
	UiJuice.punch(card, 0.08)
	var flash := card.create_tween()
	flash.tween_property(card, "modulate", Color(1.7, 1.45, 1.1), 0.08)
	flash.tween_property(card, "modulate", Color.WHITE, 0.3)
	await flash.finished
	refresh()
	UiJuice.punch(_gold_label, 0.25)
