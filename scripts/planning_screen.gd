extends CanvasLayer
## THE PLANNING MENU ("the shop"), shown at the start of every round (the game is paused).
## Left: the hero you face (live picture, health, damage, what he has learned).
## Middle: one card per troop type with a live picture. "+" buys a pack,
## "-" sells one back. Unspent mana is kept for the boss fight.
## Your army then streams into the arena pack after pack (see wave_manager.gd).
## The look comes from scenes/ui/theme.tres; the animations from ui_juice.gd.

## Sent when you press "Release the hordes!".
## army = troop type -> number of packs, e.g. {"imp": 4, "brute": 1}.
signal plan_confirmed(army: Dictionary)

@onready var panel: Control = %Panel
@onready var title_label: Label = %TitleLabel
@onready var hero_box: VBoxContainer = %HeroBox
@onready var hero_label: RichTextLabel = %HeroLabel
@onready var mana_label: Label = %ManaLabel
@onready var army_box: HBoxContainer = %ArmyBox
@onready var army_label: RichTextLabel = %ArmyLabel
@onready var start_button: Button = %StartButton

## Troop type -> number of packs bought.
var army: Dictionary = {}
var _boss: Boss
# One entry per troop type: {"card", "count", "buy", "sell", "style"}.
var _cards: Dictionary = {}
var _hero_portrait: TroopPortrait
# The mana number counts up/down smoothly instead of jumping.
var _shown_mana: float = 0.0


func _ready() -> void:
	hide()
	start_button.pressed.connect(confirm)


## Opens the menu for a new round.
func open(round_number: int, hero: Hero, boss: Boss) -> void:
	_boss = boss
	title_label.text = "Round %d  -  Raise your army" % round_number
	hero_label.text = _hero_text(hero)
	if _hero_portrait == null:
		_hero_portrait = TroopPortrait.new()
		_hero_portrait.figure = "hero"
		_hero_portrait.picture_size = Vector2i(270, 230)
		_hero_portrait.turn_speed = 0.4
		hero_box.add_child(_hero_portrait)
		hero_box.move_child(_hero_portrait, 1)
	army.clear()
	_shown_mana = _boss.mana
	_build_cards()
	_refresh()
	show()
	UiJuice.pop_in(panel)
	var cards: Array = []
	for troop_type in MinionData.ORDER:
		cards.append(_cards[troop_type]["card"])
	UiJuice.deal_in(cards)


## Buys one pack of a troop type, if there is enough mana.
func buy(troop_type: String) -> bool:
	var cost := _boss.get_minion_cost(troop_type)
	if _boss.mana < cost:
		if _cards.has(troop_type) and visible:
			UiJuice.shake(_cards[troop_type]["card"])
			UiJuice.shake(mana_label)
			Effects.play_sound(self, "no_mana")
		return false
	_boss.mana -= cost
	army[troop_type] = army.get(troop_type, 0) + 1
	_refresh()
	if visible:
		UiJuice.punch(_cards[troop_type]["count"], 0.35)
		Effects.play_sound(self, "buy", -2.0, 0.1)
	return true


## Sells one pack back and gives the mana back.
func sell(troop_type: String) -> bool:
	if army.get(troop_type, 0) <= 0:
		return false
	army[troop_type] -= 1
	if army[troop_type] == 0:
		army.erase(troop_type)
	_boss.mana += _boss.get_minion_cost(troop_type)
	_refresh()
	if visible:
		UiJuice.punch(_cards[troop_type]["count"], -0.2)
		Effects.play_sound(self, "sell", -4.0, 0.1)
	return true


func confirm() -> void:
	if not visible:
		return
	hide()
	plan_confirmed.emit(army.duplicate())


## Total number of troops (not packs) in the army.
func troop_count() -> int:
	var total := 0
	for troop_type in army:
		total += army[troop_type] * _boss.get_pack_size(troop_type)
	return total


func _process(delta: float) -> void:
	if not visible or _boss == null:
		return
	# Mana counts smoothly towards the real value.
	_shown_mana = move_toward(_shown_mana, _boss.mana, maxf(60.0, absf(_boss.mana - _shown_mana) * 8.0) * delta)
	mana_label.text = "%d mana" % roundi(_shown_mana)
	# Cards light up in their troop colour while the mouse is over them.
	var mouse := panel.get_global_mouse_position()
	for troop_type in _cards:
		var card: Dictionary = _cards[troop_type]
		var hovered: bool = (card["card"] as Control).get_global_rect().has_point(mouse)
		var color: Color = MinionData.INFO[troop_type]["color"]
		var style: StyleBoxFlat = card["style"]
		var goal := color if hovered else color.darkened(0.55)
		style.border_color = style.border_color.lerp(goal, 1.0 - exp(-14.0 * delta))
		style.shadow_color = style.shadow_color.lerp(Color(color, 0.45 if hovered else 0.0), 1.0 - exp(-14.0 * delta))


func _build_cards() -> void:
	for child in army_box.get_children():
		child.queue_free()
	_cards.clear()
	for troop_type in MinionData.ORDER:
		var info: Dictionary = MinionData.INFO[troop_type]
		var color: Color = info["color"]
		# "SWARM: small and cheap..." -> role "SWARM" and the description.
		var parts := String(info["text"]).split(":", true, 1)
		var role_text := parts[0] if parts.size() > 1 else ""
		var description := parts[1].strip_edges() if parts.size() > 1 else String(info["text"])

		var card := PanelContainer.new()
		card.theme_type_variation = &"Card"
		card.custom_minimum_size = Vector2(250, 0)
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		army_box.add_child(card)
		var style := StyleBoxFlat.new()
		var theme_style := card.get_theme_stylebox("panel", &"Card")
		if theme_style is StyleBoxFlat:
			style = theme_style.duplicate()
		style.border_color = color.darkened(0.55)
		style.set_border_width_all(3)
		style.shadow_size = 16
		style.shadow_offset = Vector2.ZERO
		card.add_theme_stylebox_override("panel", style)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		card.add_child(box)

		var role := Label.new()
		role.text = role_text
		role.add_theme_font_size_override("font_size", 14)
		role.add_theme_color_override("font_color", color.darkened(0.15))
		role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(role)
		var portrait := TroopPortrait.new()
		portrait.figure = troop_type
		portrait.picture_size = Vector2i(222, 170)
		box.add_child(portrait)
		var title := Label.new()
		title.text = info["plural"]
		title.theme_type_variation = &"Header"
		title.add_theme_font_size_override("font_size", 26)
		title.add_theme_color_override("font_color", color)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(title)
		var text := Label.new()
		text.text = description
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(222, 78)
		text.add_theme_font_size_override("font_size", 14)
		text.add_theme_color_override("font_color", Color(0.75, 0.71, 0.68))
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(text)
		var count := Label.new()
		count.theme_type_variation = &"Header"
		count.add_theme_font_size_override("font_size", 24)
		count.add_theme_color_override("font_color", Color(1, 0.93, 0.8))
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(count)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var sell_button := Button.new()
		sell_button.text = "-"
		sell_button.custom_minimum_size = Vector2(48, 50)
		sell_button.focus_mode = Control.FOCUS_NONE
		sell_button.add_theme_font_size_override("font_size", 24)
		sell_button.tooltip_text = "Sell one pack back"
		sell_button.pressed.connect(sell.bind(troop_type))
		row.add_child(sell_button)
		var buy_button := Button.new()
		buy_button.focus_mode = Control.FOCUS_NONE
		buy_button.custom_minimum_size = Vector2(0, 50)
		buy_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buy_button.add_theme_font_size_override("font_size", 18)
		buy_button.pressed.connect(buy.bind(troop_type))
		row.add_child(buy_button)
		box.add_child(row)
		_cards[troop_type] = {"card": card, "count": count, "buy": buy_button, "sell": sell_button, "style": style}


func _refresh() -> void:
	_boss.mana_changed.emit(_boss.mana, _boss.max_mana)
	var parts: Array[String] = []
	for troop_type in MinionData.ORDER:
		var info: Dictionary = MinionData.INFO[troop_type]
		var card: Dictionary = _cards[troop_type]
		var packs: int = army.get(troop_type, 0)
		var pack_size := _boss.get_pack_size(troop_type)
		var cost := _boss.get_minion_cost(troop_type)
		card["count"].text = "x %d" % (packs * pack_size) if packs > 0 else " "
		card["buy"].text = "+ %d   %d mana" % [pack_size, cost]
		# Too expensive: red price (the button still shakes "no" when clicked).
		var affordable := _boss.mana >= cost
		card["buy"].add_theme_color_override("font_color", info["color"] if affordable else Color(0.75, 0.3, 0.3))
		card["buy"].add_theme_color_override("font_hover_color", info["color"].lightened(0.3) if affordable else Color(0.9, 0.35, 0.35))
		card["sell"].disabled = packs == 0
		if packs > 0:
			parts.append("[color=#%s]%d %s[/color]" % [info["color"].to_html(false), packs * pack_size,
				info["plural"] if packs * pack_size > 1 else info["name"]])
	var free_packs := int(_boss.bonus("free_packs"))
	if free_packs > 0:
		parts.append("[color=#ff8866]+%d free imp packs[/color]" % free_packs)
	var text := "[center][b]Your army: %d troops[/b]" % troop_count()
	text += "\n" + ("   ".join(parts) if parts.size() > 0 else "[color=#888888]Buy some troops - or let the free imps do the work.[/color]")
	army_label.text = text + "[/center]"


func _hero_text(hero: Hero) -> String:
	var text := "[center][color=#ff7766]Health  [b]%d[/b][/color]     [color=#ffcc77]Damage  [b]%.0f[/b][/color]\n" % [hero.max_health, hero.damage]
	text += "[color=#aaccff]Dodge  [b]%d%%[/b][/color][/center]\n" % roundi(hero.dodge_chance * 100)
	if hero.counters.is_empty():
		text += "[center][color=#999999]He has not learned anything yet.[/color][/center]"
	else:
		text += "[b]He has learned:[/b]\n"
		for counter in hero.counters:
			var info: Dictionary = HeroCounters.INFO[counter]
			text += "[color=#%s][b]%s[/b][/color]\n[color=#bbbbbb]%s[/color]\n" % [info["color"].to_html(false),
				HeroCounters.level_name(counter, hero.counters[counter]), info["effect"]]
	return text
