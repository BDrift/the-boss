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


## Called once by main.gd when the game starts.
func setup(game, boss: Boss) -> void:
	_boss = boss
	boss.health_changed.connect(_on_boss_health_changed)
	boss.mana_changed.connect(_on_mana_changed)
	game.round_started.connect(_on_round_started)
	_on_boss_health_changed(boss.health, boss.max_health)
	_on_mana_changed(boss.mana, boss.max_mana)
	_build_minion_buttons()


func _process(_delta: float) -> void:
	if _boss == null:
		return
	slam_bar.value = 1.0 - _boss.get_slam_cooldown_ratio()
	# Grey out the buttons you can't afford, and keep the costs up to date
	# (upgrades can make minions cheaper).
	for i in _buttons.size():
		var type: String = MinionData.ORDER[i]
		var cost := _boss.get_minion_cost(type)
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
		button.pressed.connect(func(): _boss.try_summon(type))
		minion_buttons.add_child(button)
		_buttons.append(button)


func _on_round_started(round_number: int, hero: Hero) -> void:
	_hero = hero
	round_label.text = "Round %d" % round_number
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


func _on_hero_health_changed(current: float, maximum: float) -> void:
	hero_health_bar.max_value = maximum
	hero_health_bar.value = current
	hero_health_label.text = "Hero  %d / %d" % [ceili(current), ceili(maximum)]
