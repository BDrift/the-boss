extends CanvasLayer
## THE PLANNING MENU, shown at the start of every round (the game is paused).
## You see the hero (health, damage, what he has learned) and spend your mana
## on troops for up to 3 waves. Unspent mana is kept for the boss fight.

## Sent when you press "Release the hordes!". waves = Array of Dictionaries
## (troop type -> number of packs).
signal plan_confirmed(waves: Array)

## Number of waves you can plan (upgrades like "Endless Hordes" add more).
const BASE_WAVE_COUNT := 3

@onready var title_label: Label = %TitleLabel
@onready var hero_label: RichTextLabel = %HeroLabel
@onready var mana_label: Label = %ManaLabel
@onready var waves_box: HBoxContainer = %WavesBox
@onready var start_button: Button = %StartButton

var waves: Array = []
var wave_count: int = BASE_WAVE_COUNT
var _boss: Boss
var _wave_labels: Array[RichTextLabel] = []
var _add_buttons: Array = []  # One Array[Button] per wave.


func _ready() -> void:
	hide()
	start_button.pressed.connect(confirm)


## Opens the menu for a new round. You don't buy troops any more: the horde
## comes by itself (wave_manager.gd), and your upgrades decide which demons come.
func open(round_number: int, hero: Hero, boss: Boss) -> void:
	_boss = boss
	title_label.text = "Round %d / %d - A new hero arrives" % [round_number, ChampionList.FINAL_ROUND]
	hero_label.text = _hero_text(hero) + "\n" + _horde_text(round_number) + _extras_text()
	waves.clear()
	waves_box.hide()
	mana_label.hide()
	var hint := get_node_or_null("Center/Panel/VBox/Hint") as Label
	if hint:
		hint.text = "The horde attacks him. Walk the sideline with WASD (the horde comes out of the gate nearest to you), give orders with 1-4, then jump in and finish him."
	start_button.text = "Unleash the horde!"
	show()


## Which demons the horde will bring, from your build (and any NEW demon this round).
func _horde_text(round_number: int) -> String:
	var wm: WaveManager = get_parent().wave_manager
	wm._boss = _boss
	wm.round_number = round_number
	var weights := wm.get_weights()
	var total := 0.0
	for t in weights:
		total += weights[t]
	var parts: Array[String] = []
	for t in weights:
		parts.append("[color=#%s]%s %d%%[/color]" % [MinionData.INFO[t]["color"].to_html(false), MinionData.INFO[t]["plural"], roundi(weights[t] / total * 100.0)])
	var text := "[b]Your horde:[/b] " + "   ".join(parts)
	for t in weights:
		if WaveManager.unlock_round_for(_boss, t) == round_number and round_number > 1:
			text += "\n[color=#%s][b]NEW DEMON: %s![/b][/color] %s" % [MinionData.INFO[t]["color"].to_html(false), MinionData.INFO[t]["name"], MinionData.INFO[t]["text"]]
	return text


## Adds one pack of a troop type to a wave, if there is enough mana.
func add_to_wave(wave_index: int, troop_type: String) -> bool:
	var cost: float = _boss.get_minion_cost(troop_type)
	if _boss.mana < cost:
		return false
	_boss.mana -= cost
	waves[wave_index][troop_type] = waves[wave_index].get(troop_type, 0) + 1
	_refresh()
	return true


## Removes everything from a wave and gives the mana back.
func clear_wave(wave_index: int) -> void:
	for troop_type in waves[wave_index]:
		_boss.mana += _boss.get_minion_cost(troop_type) * waves[wave_index][troop_type]
	waves[wave_index].clear()
	_refresh()


func confirm() -> void:
	if not visible:
		return
	hide()
	plan_confirmed.emit(waves.duplicate(true))


func _build_wave_columns() -> void:
	for child in waves_box.get_children():
		child.queue_free()
	_wave_labels.clear()
	_add_buttons.clear()
	for i in wave_count:
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(200 if wave_count > 3 else 250, 0)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		panel.add_child(box)
		var title := Label.new()
		title.text = "Wave %d" % (i + 1)
		title.add_theme_font_size_override("font_size", 22)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(title)
		var contents := RichTextLabel.new()
		contents.bbcode_enabled = true
		contents.fit_content = true
		contents.scroll_active = false
		contents.custom_minimum_size = Vector2(180, 80)
		contents.add_theme_font_size_override("normal_font_size", 16)
		box.add_child(contents)
		_wave_labels.append(contents)
		var buttons: Array[Button] = []
		for troop_type in MinionData.ORDER:
			var info: Dictionary = MinionData.INFO[troop_type]
			var button := Button.new()
			button.focus_mode = Control.FOCUS_NONE
			button.add_theme_color_override("font_color", info["color"])
			button.tooltip_text = info["text"]
			button.pressed.connect(add_to_wave.bind(i, troop_type))
			box.add_child(button)
			buttons.append(button)
		_add_buttons.append(buttons)
		var clear := Button.new()
		clear.text = "Clear"
		clear.focus_mode = Control.FOCUS_NONE
		clear.pressed.connect(clear_wave.bind(i))
		box.add_child(clear)
		waves_box.add_child(panel)


func _refresh() -> void:
	mana_label.text = "Mana left: %d   (unspent mana is kept for when you jump in yourself)" % floori(_boss.mana)
	_boss.mana_changed.emit(_boss.mana, _boss.max_mana)
	for i in wave_count:
		var text := ""
		for troop_type in MinionData.ORDER:
			var packs: int = waves[i].get(troop_type, 0)
			if packs == 0:
				continue
			var info: Dictionary = MinionData.INFO[troop_type]
			var units: int = packs * _boss.get_pack_size(troop_type)
			text += "[color=#%s]%d x %s[/color]\n" % [info["color"].to_html(false), units, info["plural"] if units > 1 else info["name"]]
		_wave_labels[i].text = text if text != "" else "[color=#777777](empty)[/color]"
		for j in MinionData.ORDER.size():
			var troop_type: String = MinionData.ORDER[j]
			var info: Dictionary = MinionData.INFO[troop_type]
			var button: Button = _add_buttons[i][j]
			var cost: float = _boss.get_minion_cost(troop_type)
			var units: int = _boss.get_pack_size(troop_type)
			button.text = "+ %s%s  (%d)" % ["%d " % units if units > 1 else "", info["plural"] if units > 1 else info["name"], cost]
			button.disabled = _boss.mana < cost
	var anything := waves.any(func(w): return not w.is_empty())
	start_button.text = "Release the hordes!" if anything else "Skip hordes and jump in yourself"


func _hero_text(hero: Hero) -> String:
	var game = get_parent()
	var text := "[font_size=22][b]%s[/b][/font_size]  %s\n" % [game.hero_full_name(), "enters your dungeon." if hero.round_number <= 1 else "returns, stronger than before!"]
	if not game.hero_scars.is_empty():
		text += "[color=#c08080]He remembers: %s[/color]\n" % "; ".join(game.hero_scars.slice(-3))
	if not hero.traits.is_empty():
		text += "[color=#ffd24a][b]%s[/b][/color]\n" % ChampionList.hero_title(hero.round_number, hero.traits)
		for t in hero.traits:
			var info: Dictionary = ChampionList.TRAITS[t]
			text += "[color=#ffd24a]  %s[/color] - %s\n" % [info["name"], info["text"]]
	var class_info: Dictionary = ChampionList.CLASSES[hero.hero_class]
	text += "[b]The %s[/b] - %s\n" % [class_info["name"], class_info["text"]]
	text += "Health: %d   Damage: %.0f   Dodge: %d%%" % [hero.max_health, hero.damage, hero.dodge_chance * 100]
	if game.hero_veteran > 0:
		text += "   [color=#ff9966]Veteran %d (+%d%%)[/color]" % [game.hero_veteran, roundi(Hero.VETERAN_BONUS * 100 * game.hero_veteran)]
	text += "\n"
	if hero.counters.is_empty():
		text += "He has not learned anything yet.\n"
	else:
		text += "He carries (max %d):\n" % HeroCounters.MAX_CARRIED
		for counter in hero.counters:
			var info: Dictionary = HeroCounters.INFO[counter]
			var new_tag := "  [color=#ffee55][b]NEW![/b][/color]" if counter == game.last_learned else ""
			text += "[color=#%s]  %s[/color]%s - %s\n" % [info["color"].to_html(false),
				HeroCounters.level_name(counter, hero.counters[counter]), new_tag, info["effect"]]
	text += _build_text(_boss)
	return text


## Your build: cards per family and the synergies you have.
static func _build_text(boss: Boss) -> String:
	if boss.tag_counts.is_empty():
		return ""
	var parts: Array[String] = []
	for tag in boss.tag_counts:
		var count: int = boss.tag_counts[tag]
		var next := SynergyList.next_tier(count)
		parts.append("[color=#%s]%s %d%s[/color]" % [SynergyList.family_color(tag).to_html(false),
			SynergyList.family_name(tag), count, "/%d" % next if next > 0 else " MAX"])
	var text := "[b]Your build:[/b] " + "   ".join(parts)
	for synergy in boss.synergies:
		text += "\n[color=#%s]  * %s[/color] - %s" % [SynergyList.family_color(synergy["tag"]).to_html(false), synergy["title"], synergy["text"]]
	return text


## This round's event and the hero's companion (round_extras.gd, companion.gd).
func _extras_text() -> String:
	var game = get_parent()
	var text := ""
	if not game.active_event.is_empty():
		var ev: Dictionary = game.active_event
		text += "\n[b][color=#%s]EVENT: %s[/color][/b]  %s" % [ev["color"].to_html(false), ev["title"], ev["text"]]
	if game.companion and is_instance_valid(game.companion):
		text += "\n[b][color=#ffd966]He brings a companion: the %s![/color][/b]  %s Kill him first for +%d blood and +%d rage, and the hero will grieve." % [
			game.companion.display_name(),
			"He heals the hero." if game.companion.kind == "priest" else "He shoots your demons.",
			Companion.KILL_REWARD_BLOOD, Companion.KILL_REWARD_RAGE]
	text += "\n[color=#ff6655]Blood: %d[/color]" % int(_boss.blood)
	return text
