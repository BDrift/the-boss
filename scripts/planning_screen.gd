extends CanvasLayer
## THE PLANNING MENU, shown at the start of every round (the game is paused).
## You see the hero (health, damage, what he has learned) and spend your mana
## on troops for your army. One card per troop type: "+" buys a pack, "-" sells
## one back. Unspent mana is kept for the boss fight.
## Your army then streams into the arena pack after pack (see wave_manager.gd).

## Sent when you press "Release the hordes!".
## army = troop type -> number of packs, e.g. {"imp": 4, "brute": 1}.
signal plan_confirmed(army: Dictionary)

@onready var title_label: Label = %TitleLabel
@onready var hero_label: RichTextLabel = %HeroLabel
@onready var mana_label: Label = %ManaLabel
@onready var army_box: HBoxContainer = %ArmyBox
@onready var army_label: RichTextLabel = %ArmyLabel
@onready var start_button: Button = %StartButton

## Troop type -> number of packs bought.
var army: Dictionary = {}
var _boss: Boss
# One entry per troop type: {"count": Label, "buy": Button, "sell": Button}.
var _cards: Dictionary = {}


func _ready() -> void:
	hide()
	start_button.pressed.connect(confirm)


## Opens the menu for a new round.
func open(round_number: int, hero: Hero, boss: Boss) -> void:
	_boss = boss
	title_label.text = "Round %d - Raise your army" % round_number
	hero_label.text = _hero_text(hero)
	army.clear()
	_build_cards()
	_refresh()
	show()


## Buys one pack of a troop type, if there is enough mana.
func buy(troop_type: String) -> bool:
	var cost := _boss.get_minion_cost(troop_type)
	if _boss.mana < cost:
		return false
	_boss.mana -= cost
	army[troop_type] = army.get(troop_type, 0) + 1
	_refresh()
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


func _build_cards() -> void:
	for child in army_box.get_children():
		child.queue_free()
	_cards.clear()
	for troop_type in MinionData.ORDER:
		var info: Dictionary = MinionData.INFO[troop_type]
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(205, 0)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		panel.add_child(box)
		var title := Label.new()
		title.text = info["plural"]
		title.add_theme_font_size_override("font_size", 24)
		title.add_theme_color_override("font_color", info["color"])
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(title)
		var role := Label.new()
		role.text = info["text"]
		role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		role.custom_minimum_size = Vector2(190, 96)
		role.add_theme_font_size_override("font_size", 13)
		role.add_theme_color_override("font_color", Color(0.75, 0.72, 0.7))
		box.add_child(role)
		var count := Label.new()
		count.add_theme_font_size_override("font_size", 20)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(count)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var sell_button := Button.new()
		sell_button.text = " - "
		sell_button.focus_mode = Control.FOCUS_NONE
		sell_button.add_theme_font_size_override("font_size", 20)
		sell_button.pressed.connect(sell.bind(troop_type))
		row.add_child(sell_button)
		var buy_button := Button.new()
		buy_button.focus_mode = Control.FOCUS_NONE
		buy_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buy_button.add_theme_font_size_override("font_size", 17)
		buy_button.add_theme_color_override("font_color", info["color"])
		buy_button.pressed.connect(buy.bind(troop_type))
		row.add_child(buy_button)
		box.add_child(row)
		army_box.add_child(panel)
		_cards[troop_type] = {"count": count, "buy": buy_button, "sell": sell_button}


func _refresh() -> void:
	mana_label.text = "Mana left: %d   (unspent mana is kept for when you jump in yourself)" % floori(_boss.mana)
	_boss.mana_changed.emit(_boss.mana, _boss.max_mana)
	var packs_total := 0
	for troop_type in MinionData.ORDER:
		var card: Dictionary = _cards[troop_type]
		var packs: int = army.get(troop_type, 0)
		packs_total += packs
		var pack_size := _boss.get_pack_size(troop_type)
		var cost := _boss.get_minion_cost(troop_type)
		card["count"].text = "%d packs = %d" % [packs, packs * pack_size] if packs > 0 else "-"
		card["buy"].text = "+ %d  (%d mana)" % [pack_size, cost]
		card["buy"].disabled = _boss.mana < cost
		card["sell"].disabled = packs == 0
	var text := "[center]Your army: [b]%d troops[/b] in %d packs" % [troop_count(), packs_total]
	var free_packs := int(_boss.bonus("free_packs"))
	if free_packs > 0:
		text += "   [color=#ff8866](+%d free imp packs)[/color]" % free_packs
	army_label.text = text + "[/center]"
	start_button.text = "Release the hordes!"


func _hero_text(hero: Hero) -> String:
	var text := "[b]The hero[/b]   Health: %d   Damage: %.0f   Dodge: %d%%\n" % [hero.max_health, hero.damage, hero.dodge_chance * 100]
	if hero.counters.is_empty():
		text += "He has not learned anything yet."
	else:
		text += "He has learned:\n"
		for counter in hero.counters:
			var info: Dictionary = HeroCounters.INFO[counter]
			text += "[color=#%s]  %s[/color] - %s\n" % [info["color"].to_html(false),
				HeroCounters.level_name(counter, hero.counters[counter]), info["effect"]]
	return text
