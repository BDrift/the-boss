extends CanvasLayer
## The in-game HUD: boss health, mana, slam cooldown, hero health, round number,
## the hero's learned counters, and the four minion buttons (with costs).
## You can click the buttons or press 1-4.

var _boss: Boss
var _hero: Hero
var _buttons: Array[Button] = []

@onready var boss_health_bar: ProgressBar = %BossHealthBar
@onready var boss_health_label: Label = %BossHealthLabel
@onready var mana_bar: ProgressBar = %ManaBar
@onready var mana_label: Label = %ManaLabel
@onready var slam_bar: ProgressBar = %SlamBar
@onready var round_label: Label = %RoundLabel
@onready var hero_health_bar: ProgressBar = %HeroHealthBar
@onready var hero_health_label: Label = %HeroHealthLabel
@onready var hero_gear_label: Label = %HeroGearLabel
@onready var minion_buttons: HBoxContainer = %MinionButtons
@onready var phase_label: Label = %PhaseLabel
@onready var spell_label: Label = %SpellLabel
@onready var rage_bar: ProgressBar = %RageBar
@onready var rage_label: Label = %RageLabel

var _game


## Called once by main.gd when the game starts.
func setup(game, boss: Boss) -> void:
	_game = game
	_boss = boss
	game.phase_changed.connect(_on_phase_changed)
	boss.health_changed.connect(_on_boss_health_changed)
	boss.mana_changed.connect(_on_mana_changed)
	boss.rage_changed.connect(_on_rage_changed)
	_on_rage_changed(boss.rage)
	game.round_started.connect(_on_round_started)
	_on_boss_health_changed(boss.health, boss.max_health)
	_on_mana_changed(boss.mana, boss.max_mana)
	_build_minion_buttons()


func _process(_delta: float) -> void:
	if _game and _game.phase == _game.Phase.HORDES:
		_update_phase_text()
	if _boss == null:
		return
	slam_bar.value = 1.0 - _boss.get_slam_cooldown_ratio()
	spell_label.text = ("Blood: %d" % int(_boss.blood)) if _game and _game.phase == _game.Phase.HORDES else _spell_text() + "    Blood: %d" % int(_boss.blood)
	# Grey out the buttons you can't afford, and keep the costs up to date
	# (upgrades can make minions cheaper).
	var ordering: bool = _game.phase == _game.Phase.HORDES
	for i in _buttons.size():
		var type: String = MinionData.ORDER[i]
		if ordering:
			var hc: HordeControl = _game.horde_control
			var left: float = hc.cooldowns[type]
			_buttons[i].disabled = not hc.can_order(type)
			_buttons[i].text = "%d  %s: %s\n%s" % [i + 1, MinionData.INFO[type]["name"], HordeControl.ORDERS[type]["name"],
				("%d mana" % hc.get_cost(type)) if left <= 0.0 else "%ds" % ceili(left)]
			continue
		var cost: float = _boss.get_minion_cost(type)
		_buttons[i].disabled = _boss.mana < cost or _boss.is_dead
		_buttons[i].text = "%d  %s\n%d mana" % [i + 1, MinionData.INFO[type]["name"], cost]


func _build_minion_buttons() -> void:
	for i in MinionData.ORDER.size():
		var type: String = MinionData.ORDER[i]
		var button := Button.new()
		button.custom_minimum_size = Vector2(150, 64)
		button.focus_mode = Control.FOCUS_NONE  # So keys 1-4 never "press" a focused button.
		button.add_theme_font_size_override("font_size", 18)
		button.add_theme_color_override("font_color", MinionData.INFO[type]["color"])
		button.pressed.connect(func():
			if _game.phase == _game.Phase.HORDES:
				_game.horde_control.give_order(type)
			else:
				_boss.try_summon(type))
		minion_buttons.add_child(button)
		_buttons.append(button)


func _on_round_started(round_number: int, hero: Hero) -> void:
	_hero = hero
	round_label.text = "Round %d / %d" % [round_number, ChampionList.FINAL_ROUND]
	if not hero.traits.is_empty():
		round_label.text += "   " + ChampionList.hero_title(round_number, hero.traits)
	hero_gear_label.text = ""
	hero.health_changed.connect(_on_hero_health_changed)
	_on_hero_health_changed(hero.health, hero.max_health)
	var gear: Array[String] = []
	for counter in hero.counters:
		gear.append(HeroCounters.level_name(counter, hero.counters[counter]))
	hero_gear_label.text = "Hero gear: " + (", ".join(gear) if gear.size() > 0 else "none yet")


func _on_boss_health_changed(current: float, maximum: float) -> void:
	boss_health_bar.max_value = maximum
	boss_health_bar.value = current
	boss_health_label.text = "Boss  %d / %d" % [ceili(current), ceili(maximum)]


func _on_mana_changed(current: float, maximum: float) -> void:
	mana_bar.max_value = maximum
	mana_bar.value = current
	mana_label.text = "Mana  %d / %d" % [floori(current), floori(maximum)]


func _on_rage_changed(current: float) -> void:
	rage_bar.value = current
	if _boss.enrage_left > 0.0:
		rage_label.text = "ENRAGED  %ds" % ceili(_boss.enrage_left)
	elif current >= 100.0:
		rage_label.text = "Rage  FULL - jump in!"
	else:
		rage_label.text = "Rage  %d%%" % floori(current)


func _on_hero_health_changed(current: float, maximum: float) -> void:
	hero_health_bar.max_value = maximum
	hero_health_bar.value = current
	hero_health_label.text = "Hero  %d / %d" % [ceili(current), ceili(maximum)]


func _on_phase_changed(_phase) -> void:
	# Horde: the buttons give ORDERS. Boss fight: they summon troops.
	minion_buttons.visible = _game.phase == _game.Phase.BOSS or _game.phase == _game.Phase.HORDES
	_update_phase_text()


func _update_phase_text() -> void:
	match _game.phase:
		_game.Phase.HORDES:
			var wm: WaveManager = _game.wave_manager
			phase_label.text = "THE HORDE: %d demons    Boss jumps in: %d s    Horde comes from the %s\n[WASD] walk the sideline    [1-4] orders    [Left click] jump in now" % [
				wm.spawned_total, ceili(wm.time_left), _game.horde_control.gate_name()]
		_game.Phase.BOSS:
			phase_label.text = ""
		_:
			phase_label.text = ""


func _spell_text() -> String:
	var parts: Array[String] = []
	for spell in [["dash", "Space  Dash"], ["breath", "Right click  Hellfire"], ["fire_rain", "Q  Fire Rain"], ["fear_roar", "E  Fear Roar"]]:
		if spell[0] in ["dash", "breath"] or _boss.has_spell(spell[0]):
			var left: float = _boss.spell_cooldowns[spell[0]]
			parts.append("%s: %s" % [spell[1], "READY" if left <= 0.0 else "%ds" % ceili(left)])
	return "    ".join(parts)
