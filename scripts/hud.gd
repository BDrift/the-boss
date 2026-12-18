extends CanvasLayer
## The in-game HUD: boss health, mana, slam cooldown, hero health, round number,
## the hero's learned counters, and the four minion buttons (with costs).
## You can click the buttons or press 1-4.
## During the horde phase a big rage meter sits at the bottom of the screen;
## when it is full, "RAGE FULL! CLICK TO JUMP IN" pulses above it.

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
@onready var horde_rage: Control = %HordeRage
@onready var big_rage_bar: ProgressBar = %BigRageBar
@onready var big_rage_label: Label = %BigRageLabel
@onready var horde_info_label: Label = %HordeInfoLabel
@onready var rage_call: Label = %RageCall

var _rage_call_tween: Tween
var _shown_rage: float = 0.0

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


func _process(delta: float) -> void:
	if _boss == null:
		return
	_update_horde_rage(delta)
	slam_bar.value = 1.0 - _boss.get_slam_cooldown_ratio()
	spell_label.text = _spell_text()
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


func _on_rage_changed(current: float) -> void:
	rage_bar.value = current
	_update_rage_call()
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
	# The summon buttons are only useful while the boss is in the arena.
	minion_buttons.visible = _game.phase == _game.Phase.BOSS
	# The big rage meter only during the horde phase.
	horde_rage.visible = _game.phase == _game.Phase.HORDES
	phase_label.text = ""
	_shown_rage = _boss.rage
	_update_rage_call()


## The big rage meter at the bottom (horde phase). The bar slides smoothly
## towards the real rage value instead of jumping.
func _update_horde_rage(delta: float) -> void:
	if not horde_rage.visible:
		return
	_shown_rage = move_toward(_shown_rage, _boss.rage, maxf(40.0, absf(_boss.rage - _shown_rage) * 6.0) * delta)
	big_rage_bar.value = _shown_rage
	big_rage_label.text = "RAGE FULL!" if _boss.is_rage_full() else "RAGE  %d%%" % floori(_shown_rage)
	var wm: WaveManager = _game.wave_manager
	var info := "Your army: %d / %d packs sent" % [wm.packs_sent, wm.total_packs]
	if wm.has_more_packs():
		info += "    [Space] send the next pack now"
	elif wm.reinforcements_sent > 0:
		info += "    The dungeon sends free imps until your rage is full"
	horde_info_label.text = info


## Shows the pulsing "RAGE FULL! CLICK TO JUMP IN" text while you may jump in.
func _update_rage_call() -> void:
	var show_it: bool = _game != null and _game.phase == _game.Phase.HORDES and _boss.is_rage_full()
	if show_it == rage_call.visible:
		return
	rage_call.visible = show_it
	if _rage_call_tween:
		_rage_call_tween.kill()
	if not show_it:
		return
	# Pops in big, then keeps pulsing.
	rage_call.scale = Vector2(2.2, 2.2)
	rage_call.modulate = Color(1, 1, 1, 0)
	_rage_call_tween = create_tween()
	_rage_call_tween.tween_property(rage_call, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_rage_call_tween.parallel().tween_property(rage_call, "modulate:a", 1.0, 0.2)
	_rage_call_tween.tween_callback(_pulse_rage_call)


func _pulse_rage_call() -> void:
	_rage_call_tween = create_tween().set_loops()
	_rage_call_tween.tween_property(rage_call, "scale", Vector2(1.08, 1.08), 0.35).set_trans(Tween.TRANS_SINE)
	_rage_call_tween.parallel().tween_property(rage_call, "modulate", Color(1.4, 1.1, 1.0), 0.35)
	_rage_call_tween.tween_property(rage_call, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_SINE)
	_rage_call_tween.parallel().tween_property(rage_call, "modulate", Color.WHITE, 0.35)


## Called when you click before the rage meter is full: the bar shakes.
func flash_rage_not_full() -> void:
	var tween := create_tween()
	var start := horde_rage.position
	for i in 4:
		tween.tween_property(horde_rage, "position", start + Vector2(10 if i % 2 == 0 else -10, 0), 0.04)
	tween.tween_property(horde_rage, "position", start, 0.04)
	var label_tween := create_tween()
	big_rage_label.text = "NOT ANGRY ENOUGH YET!"
	label_tween.tween_property(big_rage_bar, "modulate", Color(1.6, 0.6, 0.6), 0.06)
	label_tween.tween_property(big_rage_bar, "modulate", Color.WHITE, 0.3)


func _spell_text() -> String:
	var parts: Array[String] = []
	for spell in [["fire_rain", "Q  Fire Rain"], ["fear_roar", "E  Fear Roar"]]:
		if _boss.has_spell(spell[0]):
			var left: float = _boss.spell_cooldowns[spell[0]]
			parts.append("%s: %s" % [spell[1], "READY" if left <= 0.0 else "%ds" % ceili(left)])
	return "    ".join(parts)
