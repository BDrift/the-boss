extends PanelContainer
## THE DARK ALTAR (main menu): spend souls on perks that stay forever
## (see progression_list.gd). Same dark-fantasy look as the rest of the menus:
## perk cards in groups, level diamonds, soul prices, a flash when you buy.

signal closed

## Perk groups (by perk id). Perks not listed here end up under "Other".
const GROUPS := [
	["The Boss", ["demon_hide", "brutal_strength", "hoard", "fire_born", "dread_lord"]],
	["The Legion", ["dark_legion", "imp_breeder", "brute_pact", "extra_wave", "war_drums",
		"hound_master", "fire_pit", "rot_vats", "shadow_door"]],
	["Fate and Blood", ["fate_weaver", "wide_choice", "blood_tithe", "lucky_chest"]],
]

var _content: VBoxContainer
var _souls_box: HBoxContainer


func _ready() -> void:
	custom_minimum_size = Vector2(760, 0)
	add_theme_stylebox_override("panel", UiStyle.panel_box(UiStyle.BLOOD.darkened(0.2)))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	titles.add_child(UiStyle.overline("Forever upgrades", UiStyle.MUTED))
	titles.add_child(UiStyle.title("THE DARK ALTAR", 34, UiStyle.BLOOD_BRIGHT))
	var info := UiStyle.body("Souls are earned when your run ends. What you offer here stays forever.", 14, UiStyle.MUTED)
	titles.add_child(info)
	head.add_child(titles)
	var souls_col := VBoxContainer.new()
	souls_col.alignment = BoxContainer.ALIGNMENT_CENTER
	var st := UiStyle.overline("Souls", UiStyle.SOUL)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	souls_col.add_child(st)
	_souls_box = UiWidgets.currency(Progress.souls, true, 30)
	_souls_box.alignment = BoxContainer.ALIGNMENT_END
	souls_col.add_child(_souls_box)
	head.add_child(souls_col)
	box.add_child(head)
	box.add_child(UiStyle.divider(700, UiStyle.BLOOD.darkened(0.3)))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 480)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	scroll.add_child(_content)

	var back := UiStyle.quiet_button("Back", 18)
	back.custom_minimum_size = Vector2(200, 46)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): closed.emit())
	box.add_child(back)
	refresh()


func refresh() -> void:
	if _souls_box:
		(_souls_box.get_node("Amount") as Label).text = str(Progress.souls)
	for child in _content.get_children():
		child.queue_free()
	var placed := {}
	var groups := GROUPS.duplicate(true)
	var other := []
	var horde_only := []
	if Features.duel_test_mode:
		for g in groups:
			g[1] = (g[1] as Array).filter(func(id): return not ProgressionList.DUEL_OFF.has(id))
		horde_only = ProgressionList.DUEL_OFF.duplicate()
	for perk in ProgressionList.ALL:
		if horde_only.has(perk["id"]):
			continue
		var found := false
		for g in groups:
			if (g[1] as Array).has(perk["id"]):
				found = true
		if not found:
			other.append(perk["id"])
	if not other.is_empty():
		groups.append(["Other", other])
	if not horde_only.is_empty():
		groups.append(["Horde mode only  ·  not used in the duel", horde_only])
	for g in groups:
		var cards := []
		for perk in ProgressionList.ALL:
			if (g[1] as Array).has(perk["id"]) and not placed.has(perk["id"]):
				placed[perk["id"]] = true
				cards.append(perk)
		if cards.is_empty():
			continue
		_content.add_child(UiStyle.overline(g[0], UiStyle.GOLD))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		for perk in cards:
			grid.add_child(_perk_card(perk))
		_content.add_child(grid)


func _perk_card(perk: Dictionary) -> Button:
	var level := Progress.perk_level(perk["id"])
	var max_level: int = perk["costs"].size()
	var cost := Progress.next_cost(perk)
	var maxed := cost < 0
	var affordable := not maxed and Progress.souls >= cost
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(342, 112)
	var border := UiStyle.GOLD.darkened(0.2) if maxed else (UiStyle.SOUL.darkened(0.2) if affordable else UiStyle.IRON_LIGHT)
	b.add_theme_stylebox_override("normal", UiStyle.button_box(border, Color(UiStyle.ABYSS_2, 0.96)))
	b.add_theme_stylebox_override("hover", UiStyle.button_box(UiStyle.SOUL if affordable else border, Color(UiStyle.IRON, 0.96)))
	b.add_theme_stylebox_override("pressed", UiStyle.button_box(UiStyle.SOUL, Color(UiStyle.IRON, 1.0)))
	b.add_theme_stylebox_override("disabled", UiStyle.button_box(border, Color(UiStyle.ABYSS, 0.9)))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := UiStyle.title(perk["title"], 18, UiStyle.GOLD if maxed else UiStyle.BONE_BRIGHT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(t)
	var pips := _LevelPips.new()
	pips.level = level
	pips.max_level = max_level
	top.add_child(pips)
	v.add_child(top)
	var horde_only := Features.duel_test_mode and ProgressionList.DUEL_OFF.has(perk["id"])
	var perk_text := String(perk.get("duel_text", perk["text"])) if Features.duel_test_mode else String(perk["text"])
	var d := UiStyle.body(perk_text.replace("{v}", str(perk["value"])), 13, UiStyle.BONE)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(316, 0)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(d)
	if horde_only:
		# Duel: shown so you can see what you own, but greyed out and not for sale.
		var m := UiStyle.body("Horde mode only" + ("  ·  level %d owned" % level if level > 0 else ""), 13, UiStyle.MUTED)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(m)
		b.disabled = true
		b.modulate = Color(1, 1, 1, 0.5)
		return b
	if maxed:
		var m := UiStyle.body("MASTERED", 13, UiStyle.GOLD, true)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(m)
		b.disabled = true
	else:
		var price := UiWidgets.currency(cost, true, 16)
		price.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not affordable:
			price.modulate = Color(1, 1, 1, 0.45)
		v.add_child(price)
		b.disabled = not affordable
	b.pressed.connect(func():
		if Progress.buy(perk):
			_flash(b)
			refresh.call_deferred())
	return b


## A soul-coloured flash over the card you just bought.
func _flash(card: Control) -> void:
	var glow := ColorRect.new()
	glow.color = Color(UiStyle.SOUL, 0.45)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.size = card.size
	glow.global_position = card.global_position
	glow.top_level = true
	add_child(glow)
	var tween := glow.create_tween()
	tween.tween_property(glow, "color:a", 0.0, 0.45)
	tween.tween_callback(glow.queue_free)


## Level diamonds: filled = bought.
class _LevelPips extends Control:
	var level: int = 0
	var max_level: int = 1

	func _ready() -> void:
		custom_minimum_size = Vector2(16 * max_level + 4, 20)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in max_level:
			var c := Vector2(10 + 16 * i, 10)
			var pts := PackedVector2Array([c + Vector2(0, -6), c + Vector2(5, 0), c + Vector2(0, 6), c + Vector2(-5, 0)])
			if i < level:
				draw_colored_polygon(pts, UiStyle.GOLD if level >= max_level else UiStyle.SOUL)
			else:
				pts.append(pts[0])
				draw_polyline(pts, Color(UiStyle.IRON_LIGHT, 1.0), 1.0)
