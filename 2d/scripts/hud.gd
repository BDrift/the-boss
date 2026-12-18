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
var _memory_row: HBoxContainer
var _marks_bar: Control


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
	_restyle()


## The new look (ui_style.gd): thin iron-framed bars in the palette colours.
func _restyle() -> void:
	var colors := {boss_health_bar: UiStyle.BLOOD, mana_bar: Color("#4b5fa8"), rage_bar: Color("#c0461f"),
		slam_bar: UiStyle.GOLD, hero_health_bar: UiStyle.BONE.darkened(0.5)}
	for bar in colors:
		bar.add_theme_stylebox_override("background", UiStyle.bar_back())
		bar.add_theme_stylebox_override("fill", UiStyle.bar_fill(colors[bar]))
	for label in [boss_health_label, mana_label, rage_label, hero_health_label]:
		label.add_theme_font_override("font", UiStyle.numbers_font)
	round_label.add_theme_font_override("font", UiStyle.title_bold)
	round_label.add_theme_font_size_override("font_size", 24)
	# Long lines wrap instead of making the boss panel wider than the screen space it has.
	spell_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	phase_label.add_theme_font_size_override("font_size", 17)
	phase_label.add_theme_color_override("font_color", UiStyle.BONE)
	phase_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _process(_delta: float) -> void:
	if _game and _game.phase == _game.Phase.BOSS:
		_update_phase_text()
	if _boss == null:
		return
	slam_bar.value = 1.0 - _boss.get_slam_cooldown_ratio()
	spell_label.text = _spell_text() + "    Blood: %d" % int(_boss.blood)
	# Grey out the orders you can't give, and keep the costs and cooldowns up to date.
	var ordering: bool = true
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
			_game.horde_control.give_order(type))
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
	# The hero's memory (what he learned from you) as sigils, and the marks meter.
	if _memory_row:
		_memory_row.queue_free()
	var all := hero.innate.duplicate()
	all.merge(hero.counters, true)
	_memory_row = UiWidgets.memory_strip(all, _game.last_learned, true)
	_memory_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_gear_label.get_parent().add_child(_memory_row)
	hero_gear_label.visible = false
	if _marks_bar == null:
		_marks_bar = _MarksBar.new()
		_marks_bar.custom_minimum_size = Vector2(0, 26)
		hero_health_bar.add_sibling(_marks_bar)
	_marks_bar.hero = hero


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
	else:
		rage_label.text = "Rage  %d%%" % floori(current)


func _on_hero_health_changed(current: float, maximum: float) -> void:
	hero_health_bar.max_value = maximum
	hero_health_bar.value = current
	hero_health_label.text = "Hero  %d / %d" % [ceili(current), ceili(maximum)]


func _on_phase_changed(_phase) -> void:
	# Horde: the buttons give ORDERS. Boss fight: they summon troops.
	minion_buttons.visible = _game.phase == _game.Phase.BOSS
	_update_phase_text()


func _update_phase_text() -> void:
	match _game.phase:
		_game.Phase.BOSS:
			# A short reminder in the first rounds.
			if _game.round_number <= 2:
				phase_label.text = "Demons MARK him. Left click REAP uses the marks (6+ = EXECUTION).\nSpace: dash out of red cones   ·   1-4: orders   ·   Shift: move the main gate to the mouse"
			else:
				phase_label.text = "Main gate: %s" % _game.horde_control.gate_name()
		_:
			phase_label.text = ""


func _spell_text() -> String:
	var parts: Array[String] = []
	var hc: HordeControl = _game.horde_control
	parts.append("Shift  Gates: %s" % ("READY" if hc.shift_cooldown <= 0.0 else "%ds" % ceili(hc.shift_cooldown)))
	for spell in [["dash", "Space  Dash"], ["breath", "Right click  Hellfire"], ["fire_rain", "Q  Fire Rain"], ["fear_roar", "E  Fear Roar"]]:
		if spell[0] in ["dash", "breath"] or _boss.has_spell(spell[0]):
			var left: float = _boss.spell_cooldowns[spell[0]]
			parts.append("%s: %s" % [spell[1], "READY" if left <= 0.0 else "%ds" % ceili(left)])
	return "    ".join(parts)


## MARKS on the hero: 10 diamonds. Gold and pulsing when an Execution is ready.
class _MarksBar extends Control:
	var hero: Hero
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		if hero == null or not is_instance_valid(hero) or hero.is_dead:
			return
		var marks := hero.mark_count()
		var ready := hero.can_be_executed()
		var n := int(Hero.MAX_MARKS)
		var gap := 20.0
		var x0 := size.x / 2.0 - (n - 1) * gap / 2.0 - 40.0
		var y := size.y / 2.0
		for i in n:
			var p := Vector2(x0 + i * gap, y)
			var s := 7.0
			var pts := PackedVector2Array([p + Vector2(0, -s), p + Vector2(s * 0.75, 0), p + Vector2(0, s), p + Vector2(-s * 0.75, 0)])
			if i < floori(marks):
				var col := UiStyle.GOLD.lerp(Color.WHITE, 0.25 + 0.25 * sin(_t * 9.0)) if ready else UiStyle.BLOOD_BRIGHT
				draw_colored_polygon(pts, col)
			else:
				pts.append(pts[0])
				draw_polyline(pts, Color(UiStyle.IRON_LIGHT, 0.9), 1.0)
			if i == int(Hero.EXECUTE_AT) - 1:
				draw_line(p + Vector2(gap / 2.0, -9), p + Vector2(gap / 2.0, 9), Color(UiStyle.GOLD, 0.6), 1.0)
		var label := "EXECUTE!" if ready else "MARKS"
		draw_string(UiStyle.title_bold, Vector2(x0 + n * gap + 2.0, y + 6), label, HORIZONTAL_ALIGNMENT_LEFT, 120, 15, UiStyle.GOLD if ready else UiStyle.MUTED)
