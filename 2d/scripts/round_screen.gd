extends CanvasLayer
## THE ALTAR: the screen between rounds (the game is paused; this keeps running).
##
##  Top bar:     ROUND X / 12, the hero's memory strip (what he carries), your blood.
##  Headline:    the hero has fallen, and what he learned from you.
##  Left:        what hurt him most (he learns from the biggest one).
##  Center:      CHOOSE AN OFFERING: 3 cards that flip in one by one. Click one.
##  Right:       the free chest (its cards are already yours).
##  Bottom:      the blood shop (chalices), and DESCEND (starts the next round).
##
## All the numbers (chest, prices) are in round_extras.gd, the cards in upgrade_list.gd.

signal upgrade_chosen(upgrade_id: String)

## The upgrades currently on the altar (used by the automatic test).
var current_choices: Array = []

var _game
var _boss: Boss
var _data: Dictionary = {}
var _root: Control
var _cards_row: HBoxContainer
var _cards: Array = []
var _chosen_id: String = ""
var _descend: Button
var _descend_hint: Label
var _blood_label: Label
var _shop_row: HBoxContainer
var _shop_reroll: Button
var _card_reroll: Button


func _ready() -> void:
	hide()


## Opens the altar. "data": round, totals, top_source, counter, message, choices,
## troop_share, spoils, time, executions.
func open_altar(game, data: Dictionary) -> void:
	_game = game
	_boss = game.boss
	_data = data
	_chosen_id = ""
	if _root:
		_root.queue_free()
	_build()
	show()
	_show_cards(data["choices"])
	_intro()


# ---------------------------------------------------------------- Layout

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(UiStyle.ABYSS, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	var emblem := UiWidgets.AltarEmblem.new()
	emblem.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(emblem)
	var embers := UiWidgets.embers(Vector2(1600, 900), 40)
	_root.add_child(embers)
	_root.add_child(UiStyle.vignette(0.9))

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 24)
	_root.add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	margin.add_child(page)

	page.add_child(_top_bar())
	page.add_child(_headline())
	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 36)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_child(_left_column())
	middle.add_child(_center_column())
	middle.add_child(_right_column())
	page.add_child(middle)
	page.add_child(_bottom_rail())


func _top_bar() -> Control:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 24)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", -4)
	left.add_child(UiStyle.overline("The Altar", UiStyle.BLOOD_BRIGHT))
	left.add_child(UiStyle.title("ROUND %d / %d" % [_data["round"], ChampionList.FINAL_ROUND], 30, UiStyle.BONE_BRIGHT))
	left.custom_minimum_size = Vector2(280, 0)
	bar.add_child(left)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	var strip_title := UiStyle.overline("The hero remembers")
	strip_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(strip_title)
	if Features.duel_test_mode:
		# Hunt duel: what he has adapted to (your attacks he reads).
		var names := []
		for kind in _game.hero_adaptations:
			names.append(HeroAdapt.display_name(kind))
		var line := UiStyle.body("  ·  ".join(names) if not names.is_empty() else Pronouns.fit("He has not read your attacks yet."), 16, UiStyle.BONE if not names.is_empty() else UiStyle.MUTED)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mid.add_child(line)
	else:
		var strip := UiWidgets.memory_strip(_game.hero_counters, _data.get("counter", ""))
		strip.alignment = BoxContainer.ALIGNMENT_CENTER
		mid.add_child(strip)
	bar.add_child(mid)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(280, 0)
	right.add_theme_constant_override("separation", 0)
	var blood_title := UiStyle.overline("Blood")
	blood_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(blood_title)
	var blood := UiWidgets.currency(int(_boss.blood), false, 30)
	blood.alignment = BoxContainer.ALIGNMENT_END
	_blood_label = blood.get_node("Amount")
	right.add_child(blood)
	bar.add_child(right)
	return bar


func _headline() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.add_child(UiStyle.divider(900, Color(UiStyle.IRON_LIGHT, 0.8)))
	var hero_name: String = _game.hero_full_name()
	var title := UiStyle.title("%s HAS FALLEN" % hero_name.get_slice(",", 0).to_upper(), 40, UiStyle.BONE_BRIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var counter: String = _data.get("counter", "")
	var learned := UiStyle.body(String(_data.get("message", "")), 19, UiStyle.counter_color(counter) if counter != "" else Color(1, 0.6, 0.45), true)
	learned.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	learned.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(learned)
	if counter != "":
		var effect := UiStyle.body(HeroCounters.INFO[counter]["name"] + ": " + Pronouns.fit(HeroCounters.INFO[counter]["effect"]) + "  Your best tactic will work worse now.", 15, UiStyle.MUTED)
		effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(effect)
	var stats_text := "Slain in %d s   ·   %d Executions" % [roundi(_data.get("time", 0.0)), _data.get("executions", 0)]
	if not Features.duel_test_mode:  # No mana in the duel.
		stats_text += "   ·   War spoils: +%d mana next round" % _data.get("spoils", 0)
	var stats := UiStyle.body(stats_text, 14, UiStyle.MUTED)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(stats)
	return box


func _left_column() -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(300, 0)
	col.add_theme_constant_override("separation", 10)
	col.add_child(UiStyle.overline(Pronouns.fit("What hurt him most")))
	var bars := UiWidgets.DamageBars.new()
	bars.totals = _data.get("totals", {})
	bars.top_source = _data.get("top_source", "")
	col.add_child(bars)
	var note := UiStyle.body(Pronouns.fit("He learns from the biggest share. Spread your damage and he only gets tougher."), 13, UiStyle.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(300, 0)
	col.add_child(note)
	if not _boss.tag_counts.is_empty():
		col.add_child(UiStyle.overline("Your build"))
		var build := UiStyle.rich(14)
		var parts: Array[String] = []
		for tag in _boss.tag_counts:
			var count: int = _boss.tag_counts[tag]
			var next := SynergyList.next_tier(count)
			parts.append("[color=#%s]%s %d%s[/color]" % [SynergyList.family_color(tag).to_html(false), SynergyList.family_name(tag), count, "/%d" % next if next > 0 else " MAX"])
		build.text = "   ".join(parts)
		for synergy in _boss.synergies:
			build.text += "\n[color=#%s]%s[/color] - %s" % [SynergyList.family_color(synergy["tag"]).to_html(false), synergy["title"], synergy["text"]]
		build.custom_minimum_size = Vector2(300, 0)
		col.add_child(build)
	return col


func _center_column() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 14)
	var head := UiStyle.title("CHOOSE AN OFFERING", 22, UiStyle.GOLD)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(head)
	_cards_row = HBoxContainer.new()
	_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_row.add_theme_constant_override("separation", 26)
	col.add_child(_cards_row)
	_card_reroll = UiStyle.quiet_button("Reroll offerings", 15)
	_card_reroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_card_reroll.focus_mode = Control.FOCUS_NONE
	_card_reroll.pressed.connect(func():
		var cards: Array = _game.reroll_upgrades()
		if not cards.is_empty():
			_chosen_id = ""
			_show_cards(cards))
	col.add_child(_card_reroll)
	return col


func _right_column() -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(300, 0)
	col.add_theme_constant_override("separation", 8)
	var chest: Array = _game.last_chest
	if chest.is_empty():
		# The chest comes every RoundExtras.CHEST_EVERY rounds.
		col.add_child(UiStyle.overline("The chest", UiStyle.MUTED))
		col.add_child(UiStyle.body("Next chest after round %d." % RoundExtras.next_chest_round(_game.round_number), 13, UiStyle.MUTED))
	else:
		col.add_child(UiStyle.overline("The chest  ·  %d free card%s" % [chest.size(), "" if chest.size() == 1 else "s"], UiStyle.GOLD))
	var i := 0
	for card in chest:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var pip := _Pip.new()
		pip.color = UpgradeList.RARITY_COLOR[card["rarity"]]
		row.add_child(pip)
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", -2)
		text.add_child(UiStyle.title(card["title"], 17, UiStyle.BONE_BRIGHT))
		var family := String(card.get("tag", ""))
		text.add_child(UiStyle.body(("%s  ·  " % SynergyList.family_name(family) if family != "" else "") + String(card["rarity"]).capitalize(), 12, UiStyle.MUTED))
		row.add_child(text)
		row.tooltip_text = Upgrades.describe(card)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.modulate.a = 0.0
		col.add_child(row)
		var tween := row.create_tween()
		tween.tween_interval(0.6 + 0.12 * i)
		tween.tween_property(row, "modulate:a", 1.0, 0.25)
		i += 1
	for troop_type in _game.evolved_now:
		col.add_child(UiStyle.body("Your %ss EVOLVE!" % String(MinionData.INFO[troop_type]["name"]).to_lower(), 15, UiStyle.GOLD, true))
	if not _game.next_event.is_empty():
		var ev: Dictionary = _game.next_event
		col.add_child(UiStyle.overline("Next round"))
		var e := UiStyle.body("%s: %s" % [ev["title"], ev["text"]], 14, ev["color"])
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.custom_minimum_size = Vector2(300, 0)
		col.add_child(e)
	return col


func _bottom_rail() -> Control:
	var rail := HBoxContainer.new()
	rail.add_theme_constant_override("separation", 18)
	var shop := VBoxContainer.new()
	shop.add_theme_constant_override("separation", 8)
	shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var shop_head := HBoxContainer.new()
	shop_head.add_theme_constant_override("separation", 18)
	shop_head.add_child(UiStyle.overline("Blood shop  ·  offerings bought with the blood of fallen demons", UiStyle.BLOOD_BRIGHT))
	shop.add_child(shop_head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_shop_row = HBoxContainer.new()
	_shop_row.add_theme_constant_override("separation", 14)
	row.add_child(_shop_row)
	_shop_reroll = UiStyle.quiet_button("Reroll", 15)
	_shop_reroll.focus_mode = Control.FOCUS_NONE
	_shop_reroll.custom_minimum_size = Vector2(130, 74)
	_shop_reroll.pressed.connect(func():
		if _game.reroll_shop():
			_refresh_shop())
	row.add_child(_shop_reroll)
	shop.add_child(row)
	rail.add_child(shop)
	var end := VBoxContainer.new()
	end.alignment = BoxContainer.ALIGNMENT_END
	end.add_theme_constant_override("separation", 6)
	if Features.duel_test_mode:
		_arsenal_summary = UiStyle.body("", 13, UiStyle.BONE)
		_arsenal_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		end.add_child(_arsenal_summary)
		var arsenal_button := UiStyle.quiet_button("WAR ARSENAL  ·  choose Q / E / R", 16)
		arsenal_button.focus_mode = Control.FOCUS_NONE
		arsenal_button.pressed.connect(open_arsenal)
		end.add_child(arsenal_button)
		_update_arsenal_summary()
	_descend_hint = UiStyle.body("Choose an offering first", 13, UiStyle.MUTED)
	_descend_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	end.add_child(_descend_hint)
	_descend = UiStyle.cta_button("DESCEND", 300)
	_descend.disabled = true
	_descend.pressed.connect(_on_descend)
	end.add_child(_descend)
	rail.add_child(end)
	_refresh_shop()
	return rail


# ---------------------------------------------------------------- Cards

func _show_cards(choices: Array) -> void:
	current_choices = choices
	for child in _cards_row.get_children():
		child.queue_free()
	_cards.clear()
	var i := 0
	for upgrade in choices:
		var card := AltarCard.new()
		card.upgrade = upgrade
		card.boss = _boss
		card.picked.connect(_on_card_picked)
		_cards_row.add_child(card)
		_cards.append(card)
		card.flip_in(0.35 + 0.09 * i)
		i += 1
	_card_reroll.text = "Reroll offerings (%d left)" % _game.rerolls_left
	_card_reroll.visible = _game.rerolls_left > 0
	_update_descend()


func _on_card_picked(card: AltarCard) -> void:
	_chosen_id = card.upgrade["id"]
	for c in _cards:
		c.set_chosen(c == card)
		c.set_dimmed(c != card)
	_update_descend()


func _update_descend() -> void:
	if _descend == null:
		return
	_descend.disabled = _chosen_id == ""
	_descend_hint.text = "Choose an offering first" if _chosen_id == "" else "The next hero waits below"


## Picks a card and descends right away (used by the automatic test).
func choose(upgrade_id: String) -> void:
	_chosen_id = upgrade_id
	_on_descend()


func _on_descend() -> void:
	if _chosen_id == "" or not visible:
		return
	var id := _chosen_id
	_chosen_id = ""
	if _descend:
		_descend.disabled = true
	var tween := create_tween()
	tween.tween_property(_root, "modulate:a", 0.0, 0.3)
	await tween.finished
	hide()
	_root.modulate.a = 1.0
	upgrade_chosen.emit(id)


func _intro() -> void:
	_root.modulate.a = 0.0
	_root.scale = Vector2(1.03, 1.03)
	_root.pivot_offset = Vector2(800, 450)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_root, "modulate:a", 1.0, 0.35)
	tween.tween_property(_root, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- Blood shop

func _refresh_shop() -> void:
	for child in _shop_row.get_children():
		child.queue_free()
	var blood := int(_game.boss.blood)
	if _blood_label:
		_blood_label.text = str(blood)
	for i in _game.shop_items.size():
		_shop_row.add_child(_offering(i, _game.shop_items[i], blood))
	var reroll_cost := RoundExtras.reroll_price(_game.shop_rerolls)
	_shop_reroll.text = "Reroll\n%d blood" % reroll_cost
	_shop_reroll.disabled = blood < reroll_cost


func _offering(index: int, card, blood: int) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(250, 74)
	button.text = ""
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	var chalice := UiWidgets.Chalice.new()
	row.add_child(chalice)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	if card == null:
		chalice.color = UiStyle.IRON_LIGHT
		text.add_child(UiStyle.title("TAKEN", 16, UiStyle.MUTED))
		button.disabled = true
		return button
	var cost := RoundExtras.price(card)
	var rarity: Color = UpgradeList.RARITY_COLOR[card["rarity"]]
	chalice.color = rarity
	var title := UiStyle.title(card["title"], 16, rarity.lerp(UiStyle.BONE_BRIGHT, 0.4))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(title)
	var desc := UiStyle.body(Upgrades.describe(card), 12, UiStyle.MUTED)
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	desc.custom_minimum_size = Vector2(150, 0)
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(desc)
	var price := UiWidgets.currency(cost, false, 16)
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(price)
	button.tooltip_text = "%s\n%s" % [card["title"], Upgrades.describe(card)]
	button.disabled = blood < cost
	button.pressed.connect(func():
		if _game.buy_shop_item(index):
			_refresh_shop())
	return button


# ---------------------------------------------------------------- War Arsenal (hunt duel)
## Buy attacks with blood and choose which 3 sit on Q, E and R (boss_attacks.gd).
var _arsenal: Control
var _arsenal_slot: int = 0
var _arsenal_summary: Label


func _update_arsenal_summary() -> void:
	if _arsenal_summary == null:
		return
	var parts := []
	for i in _boss.attack_slots.size():
		parts.append("%s %s" % [BossAttacks.KEYS[i], BossAttacks.name_of(_boss.attack_slots[i])])
	_arsenal_summary.text = "   ".join(parts)


func close_arsenal() -> void:
	if is_instance_valid(_arsenal):
		_arsenal.queue_free()
	_arsenal = null


func open_arsenal() -> void:
	close_arsenal()
	_arsenal = Control.new()
	_arsenal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_arsenal.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_arsenal)
	var dim := ColorRect.new()
	dim.color = Color(UiStyle.ABYSS, 0.94)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_arsenal.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_arsenal.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(UiStyle.GOLD.darkened(0.4)))
	center.add_child(panel)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 26)
	panel.add_child(pad)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	pad.add_child(box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_child(UiStyle.title("WAR ARSENAL", 34, UiStyle.GOLD))
	titles.add_child(UiStyle.body("Left click combo, right click Slam and Space dash are always yours. Choose 3 attacks for Q, E and R.\nThe hero remembers what you use: a fixed build gets read.", 15, UiStyle.MUTED))
	head.add_child(titles)
	var blood := UiWidgets.currency(int(_boss.blood), false, 28)
	head.add_child(blood)
	box.add_child(head)

	box.add_child(UiStyle.overline("1. Pick a slot", UiStyle.BLOOD_BRIGHT))
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 14)
	for i in _boss.attack_slots.size():
		var id: String = _boss.attack_slots[i]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(250, 64)
		b.text = "%s   %s" % [BossAttacks.KEYS[i], BossAttacks.name_of(id)]
		b.add_theme_font_override("font", UiStyle.title_bold)
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_color_override("font_color", BossAttacks.color_of(id))
		var selected := i == _arsenal_slot
		b.add_theme_stylebox_override("normal", UiStyle.button_box(UiStyle.GOLD if selected else UiStyle.IRON_LIGHT, Color(UiStyle.ABYSS_2, 0.95)))
		b.add_theme_stylebox_override("hover", UiStyle.button_box(UiStyle.GOLD, Color(UiStyle.IRON, 0.95)))
		var slot := i
		b.pressed.connect(func():
			_arsenal_slot = slot
			open_arsenal())
		slots.add_child(b)
	box.add_child(slots)

	box.add_child(UiStyle.overline("2. Put an attack on %s (buy new ones with blood)" % BossAttacks.KEYS[_arsenal_slot], UiStyle.BLOOD_BRIGHT))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	for id in BossAttacks.ORDER:
		grid.add_child(_attack_card(id))
	box.add_child(grid)

	var done := UiStyle.cta_button("DONE", 220)
	done.pressed.connect(close_arsenal)
	var done_row := HBoxContainer.new()
	done_row.alignment = BoxContainer.ALIGNMENT_END
	done_row.add_child(done)
	box.add_child(done_row)


func _attack_card(id: String) -> Button:
	var info: Dictionary = BossAttacks.INFO[id]
	var owned: bool = _boss.owned_attacks.has(id)
	var slot: int = _boss.attack_slots.find(id)
	var cost: int = info["cost"]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(290, 128)
	var col: Color = info["color"]
	b.add_theme_stylebox_override("normal", UiStyle.button_box(col.darkened(0.3) if slot >= 0 else UiStyle.IRON_LIGHT, Color(UiStyle.ABYSS_2, 0.95)))
	b.add_theme_stylebox_override("hover", UiStyle.button_box(col, Color(UiStyle.IRON, 0.95)))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var t := UiStyle.title(info["name"], 18, col.lerp(UiStyle.BONE_BRIGHT, 0.3))
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(t)
	var d := UiStyle.body(Pronouns.fit(info["text"]), 12, UiStyle.BONE)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(266, 0)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(d)
	var status := ""
	if slot >= 0:
		status = "ON %s" % BossAttacks.KEYS[slot]
	elif owned:
		status = "Owned  ·  click: put on %s" % BossAttacks.KEYS[_arsenal_slot]
	else:
		status = "Buy for %d blood  ·  goes on %s" % [cost, BossAttacks.KEYS[_arsenal_slot]]
	var st := UiStyle.body(status, 13, UiStyle.GOLD if slot >= 0 else (UiStyle.BONE_BRIGHT if owned else UiStyle.BLOOD_BRIGHT), true)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(st)
	b.tooltip_text = "%s\n%s" % [info["name"], Pronouns.fit(info["text"])]
	if not owned and _boss.blood < cost:
		b.disabled = true
	b.pressed.connect(func():
		if not _boss.owned_attacks.has(id) and not _boss.buy_attack(id):
			return
		_boss.equip_attack(id, _arsenal_slot)
		_update_arsenal_summary()
		_refresh_shop()
		open_arsenal())
	return b


class _Pip extends Control:
	var color: Color = Color.WHITE

	func _ready() -> void:
		custom_minimum_size = Vector2(14, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Vector2(7, 15)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(6, 0), c + Vector2(0, 7), c + Vector2(-6, 0)]), color)
