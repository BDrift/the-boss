extends CanvasLayer
## THE WAR TABLE (the shop), shown at the start of every round (the game is paused).
## You don't choose how many demons come: the horde never stops. Here you spend
## mana to SHAPE the horde (more of one demon, faster stream, elites, stronger
## demons). Bought items last the whole run. Unspent mana is kept for the boss fight.
## Left: the hero you face. Right: your horde mix, and the cards for sale.
## All items and prices are in war_table_list.gd.
## The look comes from scenes/ui/theme.tres; the animations from ui_juice.gd.

## Sent when you press "Unleash the horde!".
signal plan_confirmed

@onready var panel: Control = %Panel
@onready var title_label: Label = %TitleLabel
@onready var hero_box: VBoxContainer = %HeroBox
@onready var hero_label: RichTextLabel = %HeroLabel
@onready var mana_label: Label = %ManaLabel
@onready var offers_box: HBoxContainer = %ArmyBox
@onready var mix_bar: HBoxContainer = %MixBar
@onready var mix_info: RichTextLabel = %MixInfo
@onready var bought_label: RichTextLabel = %ArmyLabel
@onready var reroll_button: Button = %RerollButton
@onready var start_button: Button = %StartButton

## The items on the table right now (used by the automatic test).
var offers: Array = []
## Ids of items you locked: they stay on the table next round (and after a reroll).
var locked_ids: Array = []
## Names of what you bought this round.
var bought_this_round: Array[String] = []
var _boss: Boss
var _round: int = 1
var _rerolls: int = 0
var _hero_portrait: TroopPortrait
# One entry per card: {"card", "button", "style", "item", "sold"}.
var _cards: Array = []
# The mana number counts up/down smoothly instead of jumping.
var _shown_mana: float = 0.0


func _ready() -> void:
	hide()
	start_button.pressed.connect(confirm)
	reroll_button.pressed.connect(reroll)
	if DuelSettings.enabled():
		# The duel has no horde: other words on the table.
		start_button.text = "Start the duel!"
		mix_bar.get_parent().visible = false
		var hint := get_node_or_null("Center/Panel/VBox/Hint") as Label
		if hint:
			hint.text = "Buy NEW ATTACKS for your 3 slots (keys 1, 2, 3) - there are 9, so choose your build. UPGRADES improve attacks you own, VARIANTS change your base moves.\n" + \
				"Dodge his red warnings, punish him when he is OPEN, mix your moves (3 of the same and he adapts)."


## Opens the War Table for a new round.
func open(round_number: int, hero: Hero, boss: Boss) -> void:
	_boss = boss
	_round = round_number
	_rerolls = 0
	bought_this_round.clear()
	title_label.text = "Round %d / %d  -  The War Table" % [round_number, ProgressionList.RUN_ROUNDS]
	hero_label.text = _hero_text(hero)
	if _hero_portrait == null:
		_hero_portrait = TroopPortrait.new()
		_hero_portrait.figure = "hero"
		_hero_portrait.picture_size = Vector2i(270, 230)
		_hero_portrait.turn_speed = 0.4
		hero_box.add_child(_hero_portrait)
		hero_box.move_child(_hero_portrait, 1)
	_shown_mana = _boss.mana
	_roll_offers()
	show()
	UiJuice.pop_in(panel)


## Price of an item right now (dearer each time you bought it, and each round).
func price_of(item: Dictionary) -> int:
	var level := _boss.upgrade_level(item["id"])
	var price: float = item["price"] * (1.0 + WarTableList.PRICE_GROWTH * level) * (1.0 + WarTableList.PRICE_PER_ROUND * (_round - 1))
	return roundi(price)


func reroll_price() -> int:
	return WarTableList.REROLL_PRICE + WarTableList.REROLL_PRICE_STEP * _rerolls


## Buys the item on card number "index" if you have the mana.
func buy(index: int) -> bool:
	if index < 0 or index >= _cards.size() or _cards[index]["sold"]:
		return false
	var item: Dictionary = _cards[index]["item"]
	var price := price_of(item)
	if _boss.mana < price:
		UiJuice.shake(_cards[index]["card"])
		UiJuice.shake(mana_label)
		Effects.play_sound(self, "no_mana")
		return false
	_boss.mana -= price
	_boss.add_upgrade(item)
	locked_ids.erase(item["id"])
	bought_this_round.append(item["title"])
	_cards[index]["sold"] = true
	var card: Control = _cards[index]["card"]
	UiJuice.punch(card, 0.08)
	var fade := card.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_interval(0.15)
	fade.tween_property(card, "modulate", Color(0.45, 0.45, 0.45, 0.75), 0.25)
	Effects.play_sound(self, "buy", -2.0, 0.1)
	_refresh()
	return true


## New cards on the table, for a price.
func reroll() -> bool:
	var price := reroll_price()
	if _boss.mana < price:
		UiJuice.shake(reroll_button)
		Effects.play_sound(self, "no_mana")
		return false
	_boss.mana -= price
	_rerolls += 1
	_roll_offers()
	return true


func confirm() -> void:
	if not visible:
		return
	hide()
	plan_confirmed.emit()


func _process(delta: float) -> void:
	if not visible or _boss == null:
		return
	# Mana counts smoothly towards the real value.
	_shown_mana = move_toward(_shown_mana, _boss.mana, maxf(60.0, absf(_boss.mana - _shown_mana) * 8.0) * delta)
	mana_label.text = "%d mana" % roundi(_shown_mana)
	# Cards light up in their colour while the mouse is over them.
	var mouse := panel.get_global_mouse_position()
	for entry in _cards:
		var color: Color = UpgradeList.RARITY_COLOR[entry["item"]["rarity"]]
		var hovered: bool = not entry["sold"] and (entry["card"] as Control).get_global_rect().has_point(mouse)
		var style: StyleBoxFlat = entry["style"]
		var goal := color.lightened(0.2) if hovered else color.darkened(0.45)
		style.border_color = style.border_color.lerp(goal, 1.0 - exp(-14.0 * delta))
		style.shadow_color = style.shadow_color.lerp(Color(color, 0.5 if hovered else 0.0), 1.0 - exp(-14.0 * delta))


## Picks random items for the table (rarer ones less often, never maxed-out ones).
func _roll_offers() -> void:
	var pool: Array = []
	for item in WarTableList.items():
		if _boss.upgrade_level(item["id"]) < item["max"]:
			# Duel: no new attacks once your 3 slots are full.
			if item.has("attack") and _boss.attack_slots.size() >= 3:
				continue
			# Upgrades only for attacks you own.
			if item.has("upgrade_of") and not _boss.attack_slots.has(item["upgrade_of"]):
				continue
			# One variant per base move.
			if item.has("variant_of") and _has_variant(item["variant_of"]):
				continue
			pool.append(item)
	offers = []
	# Duel: with free slots, at least two new attacks are always on the table.
	if DuelSettings.enabled() and _boss.attack_slots.size() < 3:
		var attacks := pool.filter(func(item): return item.has("attack") and not locked_ids.has(item["id"]))
		attacks.shuffle()
		for item in attacks.slice(0, 2):
			offers.append(item)
			pool.erase(item)
	# Locked items come back first.
	for item in pool.duplicate():
		if locked_ids.has(item["id"]) and offers.size() < WarTableList.OFFERS:
			offers.append(item)
			pool.erase(item)
	while offers.size() < WarTableList.OFFERS and not pool.is_empty():
		var total := 0.0
		for item in pool:
			total += UpgradeList.RARITY_WEIGHT[item["rarity"]]
		var roll := randf() * total
		for item in pool:
			roll -= UpgradeList.RARITY_WEIGHT[item["rarity"]]
			if roll <= 0.0:
				offers.append(item)
				pool.erase(item)
				break
	_build_cards()
	_refresh()
	var cards: Array = []
	for entry in _cards:
		cards.append(entry["card"])
	UiJuice.deal_in(cards)
	Effects.play_sound(self, "card_deal", -4.0)


## True when you already own a variant of this base move.
func _has_variant(move: String) -> bool:
	for item in WarTableList.items():
		if item.get("variant_of", "") == move and _boss.upgrade_level(item["id"]) > 0:
			return true
	return false


func _build_cards() -> void:
	for child in offers_box.get_children():
		child.queue_free()
	_cards.clear()
	for i in offers.size():
		var item: Dictionary = offers[i]
		var color: Color = UpgradeList.RARITY_COLOR[item["rarity"]]
		var card := PanelContainer.new()
		card.theme_type_variation = &"Card"
		card.custom_minimum_size = Vector2(240, 0)
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		offers_box.add_child(card)
		var style := StyleBoxFlat.new()
		var theme_style := card.get_theme_stylebox("panel", &"Card")
		if theme_style is StyleBoxFlat:
			style = theme_style.duplicate()
		style.border_color = color.darkened(0.45)
		style.set_border_width_all(3)
		style.border_width_top = 6
		style.shadow_size = 16
		style.shadow_offset = Vector2.ZERO
		style.shadow_color = Color(color, 0.0)
		card.add_theme_stylebox_override("panel", style)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		card.add_child(box)

		var rarity := Label.new()
		rarity.text = String(item["rarity"]).to_upper()
		rarity.add_theme_font_size_override("font_size", 13)
		rarity.add_theme_color_override("font_color", color)
		rarity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(rarity)
		var portrait := TroopPortrait.new()
		portrait.figure = item.get("figure", "boss")
		portrait.picture_size = Vector2i(212, 150)
		box.add_child(portrait)
		var tag_attack: String = item.get("attack", item.get("upgrade_of", ""))
		if tag_attack != "" or item.has("variant_of"):
			var new_attack := Label.new()
			new_attack.text = "NEW ATTACK" if item.has("attack") else ("UPGRADE" if item.has("upgrade_of") else "MOVE VARIANT")
			new_attack.add_theme_font_size_override("font_size", 13)
			new_attack.add_theme_color_override("font_color", BossAttacks.INFO[tag_attack]["color"] if tag_attack != "" else Color(1.0, 0.6, 0.9))
			new_attack.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(new_attack)
		var title := Label.new()
		title.text = item["title"]
		title.theme_type_variation = &"Header"
		title.add_theme_font_size_override("font_size", 23)
		var figure: String = item.get("figure", "")
		title.add_theme_color_override("font_color", MinionData.INFO[figure]["color"] if MinionData.INFO.has(figure) else Color(1, 0.88, 0.7))
		if tag_attack != "":
			title.add_theme_color_override("font_color", BossAttacks.INFO[tag_attack]["color"])
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(title)
		var text := Label.new()
		text.text = String(item["text"]).replace("{v}", str(item["value"]))
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(212, 64)
		text.add_theme_font_size_override("font_size", 17)
		text.add_theme_color_override("font_color", Color(0.88, 0.84, 0.8))
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(text)
		var level := Label.new()
		var have := _boss.upgrade_level(item["id"])
		level.text = "●".repeat(have) + "○".repeat(maxi(item["max"] - have, 0))
		level.add_theme_color_override("font_color", color)
		level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(level)
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, 50)
		button.add_theme_font_size_override("font_size", 19)
		button.pressed.connect(buy.bind(i))
		box.add_child(button)
		var lock := Button.new()
		lock.focus_mode = Control.FOCUS_NONE
		lock.custom_minimum_size = Vector2(0, 30)
		lock.add_theme_font_size_override("font_size", 14)
		var id: String = item["id"]
		_set_lock_text(lock, locked_ids.has(id))
		lock.pressed.connect(func():
			if locked_ids.has(id):
				locked_ids.erase(id)
			else:
				locked_ids.append(id)
			_set_lock_text(lock, locked_ids.has(id))
			UiJuice.punch(lock, 0.1))
		box.add_child(lock)
		_cards.append({"card": card, "button": button, "style": style, "item": item, "sold": false})


func _set_lock_text(button: Button, locked: bool) -> void:
	button.text = "LOCKED" if locked else "Lock (keep for later)"
	button.modulate = Color(1.0, 0.85, 0.4) if locked else Color(1, 1, 1, 0.7)


func _refresh() -> void:
	_boss.mana_changed.emit(_boss.mana, _boss.max_mana)
	for entry in _cards:
		var button: Button = entry["button"]
		if entry["sold"]:
			button.text = "SOLD"
			button.disabled = true
			continue
		var price := price_of(entry["item"])
		button.text = "Buy   %d mana" % price
		# Too expensive: red price (the button still shakes "no" when clicked).
		var affordable := _boss.mana >= price
		button.add_theme_color_override("font_color", Color(0.55, 0.8, 1.0) if affordable else Color(0.75, 0.3, 0.3))
		button.add_theme_color_override("font_hover_color", Color(0.75, 0.9, 1.0) if affordable else Color(0.9, 0.35, 0.35))
	reroll_button.text = "Reroll   %d mana" % reroll_price()
	_refresh_mix()
	if bought_this_round.is_empty():
		bought_label.text = "[center][color=#888888]Leftover mana is kept for summoning in the boss fight.[/color][/center]"
	else:
		bought_label.text = "[center]Bought: [color=#ffcc77]%s[/color][/center]" % ", ".join(bought_this_round)


## The coloured bar that shows how often each demon comes, plus elites and speed.
func _refresh_mix() -> void:
	for child in mix_bar.get_children():
		child.queue_free()
	if DuelSettings.enabled():
		# Duel: no horde mix. Show your 3 attack slots instead.
		mix_bar.visible = false
		var slots: Array[String] = []
		for i in 3:
			if i < _boss.attack_slots.size():
				var attack: String = _boss.attack_slots[i]
				var info: Dictionary = BossAttacks.INFO[attack]
				var plus := " +" if BossAttacks.upgraded(_boss, attack) else ""
				slots.append("[color=#%s]%d  %s%s[/color]" % [info["color"].to_html(false), i + 1, info["title"], plus])
			else:
				slots.append("[color=#777777]%d  empty[/color]" % (i + 1))
		mix_info.text = "[center][color=#c9a46a]YOUR ATTACK SLOTS (keys 1 2 3):[/color]     %s[/center]" % "     ".join(slots)
		return
	var weights := {}
	var total := 0.0
	for troop_type in MinionData.ORDER:
		var w: float = MinionData.INFO[troop_type].get("weight", 10) * _boss.mult(troop_type + "_weight")
		weights[troop_type] = w
		total += w
	var parts: Array[String] = []
	for troop_type in MinionData.ORDER:
		var info: Dictionary = MinionData.INFO[troop_type]
		var piece := ColorRect.new()
		piece.color = info["color"].darkened(0.15)
		piece.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		piece.size_flags_stretch_ratio = maxf(weights[troop_type], 0.01)
		piece.tooltip_text = "%s %d%%" % [info["plural"], roundi(weights[troop_type] / total * 100.0)]
		mix_bar.add_child(piece)
		parts.append("[color=#%s]%s %d%%[/color]" % [info["color"].to_html(false), info["plural"],
			roundi(weights[troop_type] / total * 100.0)])
	var wm = get_parent().get_node_or_null("WaveManager")
	var elite := 0.0
	var speed := 100.0
	if wm:
		elite = (wm.settings.elite_chance + _boss.bonus("elite_chance") / 100.0) * 100.0
		speed = _boss.mult("spawn_rate") * 100.0
	mix_info.text = "%s     [color=#ffd060]Elites %d%%[/color]     [color=#ff8866]Speed %d%%[/color]" % [
		"   ".join(parts), roundi(elite), roundi(speed)]


func _hero_text(hero: Hero) -> String:
	if DuelSettings.enabled():
		var info: Dictionary = HeroTypes.INFO[hero.hero_type]
		var duel := DuelSettings.current()
		var t := "[center][font_size=26][color=#%s][b]%s[/b][/color][/font_size]\n" % [info["color"].to_html(false), String(info["title"]).to_upper()]
		t += "[color=#dddddd]%s[/color]\n" % info["text"]
		t += "[color=#ff7766]Health  [b]%d[/b][/color][/center]\n" % hero.max_health
		t += "[color=#ffcc66]Your chance:[/color] %s\n" % info["hint"]
		t += "[color=#bbbbbb]Below %d%% health he gets new attacks. Below %d%% he is [color=#ff5544]ENRAGED[/color]: faster, but longer openings.[/color]\n" % [
			roundi(duel.phase2_at * 100), roundi(duel.enraged_at * 100)]
		t += "[color=#bbbbbb]Dash the same way 3 times and he aims there.[/color]"
		return t
	var text := "[center][color=#ff7766]Health  [b]%d[/b][/color]     [color=#ffcc77]Damage  [b]%.0f[/b][/color]\n" % [hero.max_health, hero.damage]
	text += "[color=#aaccff]Dodge  [b]%d%%[/b][/color][/center]\n" % roundi(hero.dodge_chance * 100)
	if hero.is_champion:
		text += "[center][color=#ffd060][b]THE CHAMPION[/b] - the last hero. Beat him to win the run![/color][/center]\n"
	for companion in get_tree().get_nodes_in_group("companions"):
		var c := companion as Companion
		text += "[center][color=#%s][b]ELITE ROUND:[/b] he brings a %s.[/color][/center]\n" % [
			Color(Companion.KINDS[c.kind]["color"]).to_html(false), String(Companion.KINDS[c.kind]["title"]).to_lower()]
	if hero.counters.is_empty():
		text += "[center][color=#999999]He has not learned anything yet.[/color][/center]"
	else:
		text += "[b]His habits:[/b] [color=#999999](he forgets what you stop doing)[/color]\n"
		for counter in hero.counters:
			var info: Dictionary = HeroCounters.INFO[counter]
			text += "[color=#%s][b]%s[/b][/color]\n[color=#bbbbbb]%s[/color]\n[color=#ffcc66]Your chance: %s[/color]\n" % [
				info["color"].to_html(false), HeroCounters.level_name(counter, hero.counters[counter]), info["effect"], info["chance"]]
	return text
