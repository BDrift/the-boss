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


## Opens the menu for a new round.
func open(round_number: int, hero: Hero, boss: Boss) -> void:
	_boss = boss
	title_label.text = "Round %d - Plan your hordes" % round_number
	hero_label.text = _hero_text(hero)
	wave_count = BASE_WAVE_COUNT + int(boss.bonus("wave_count"))
	waves.clear()
	for i in wave_count:
		waves.append({})
	_build_wave_columns()
	_refresh()
	show()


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
