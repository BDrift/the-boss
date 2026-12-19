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
var _guard_bar: Control
var _adapt_strip: Control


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
	if Features.duel_test_mode:
		($BossPanel/SlamRow/SlamText as Label).text = "Cleave (left click)"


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
	if Features.duel_test_mode:
		if not _buttons.is_empty():
			var hc: HordeControl = _game.horde_control
			var left: float = hc.cooldowns["imp"]
			_buttons[0].disabled = left > 0.0 or not hc.active
			_buttons[0].text = "1  Imp Rush\n%s" % ("READY" if left <= 0.0 else "%ds" % ceili(left))
		return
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
	if Features.duel_test_mode:
		# Duel test: ONE tactical command on a cooldown.
		var rush := Button.new()
		rush.custom_minimum_size = Vector2(170, 64)
		rush.focus_mode = Control.FOCUS_NONE
		rush.add_theme_font_size_override("font_size", 18)
		rush.add_theme_color_override("font_color", MinionData.INFO["imp"]["color"])
		rush.pressed.connect(func():
			_game.horde_control.give_order("imp"))
		minion_buttons.add_child(rush)
		_buttons.append(rush)
		return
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
		_memory_row = null
	if Features.duel_test_mode:
		_setup_duel_bars(hero)
		return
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
			if Features.duel_test_mode:
				phase_label.text = "Left click x3 combo  ·  Right click Slam  ·  Q / E / R your attacks  ·  Space dash (cancels)  ·  1 Imp Rush\nHit him to build RAGE  ·  Out of stamina or knocked down + 6 marks: SLAM = EXECUTION  ·  F5 reset  F6 adapt  F7 setup"
			elif _game.round_number <= 2:
				phase_label.text = "Demons MARK him. Left click REAP uses the marks (6+ = EXECUTION).\nSpace: dash out of red cones   ·   1-4: orders   ·   Shift: move the main gate to the mouse"
			else:
				phase_label.text = "Main gate: %s" % _game.horde_control.gate_name()
		_:
			phase_label.text = ""


func _spell_text() -> String:
	var parts: Array[String] = []
	if Features.duel_test_mode:
		var spells := [["heavy", "Right click  Slam"]]
		for i in _boss.attack_slots.size():
			var id: String = _boss.attack_slots[i]
			spells.append([id, "%s  %s" % [BossAttacks.KEYS[i], BossAttacks.name_of(id)]])
		spells.append(["dash", "Space  Dash"])
		for spell in spells:
			var left: float = _boss.spell_cooldowns.get(spell[0], 0.0)
			parts.append("%s: %s" % [spell[1], "READY" if left <= 0.0 else "%.1fs" % left])
		if _boss.is_recovering():
			parts.append("RECOVERING")
		return "    ".join(parts)
	var hc: HordeControl = _game.horde_control
	parts.append("Shift  Gates: %s" % ("READY" if hc.shift_cooldown <= 0.0 else "%ds" % ceili(hc.shift_cooldown)))
	for spell in [["dash", "Space  Dash"], ["breath", "Right click  Hellfire"], ["fire_rain", "Q  Fire Rain"], ["fear_roar", "E  Fear Roar"]]:
		if spell[0] in ["dash", "breath"] or _boss.has_spell(spell[0]):
			var left: float = _boss.spell_cooldowns[spell[0]]
			parts.append("%s: %s" % [spell[1], "READY" if left <= 0.0 else "%ds" % ceili(left)])
	return "    ".join(parts)


## Duel test: guard bar and the 3-slot adaptation strip, right under the hero's health.
func _setup_duel_bars(hero: Hero) -> void:
	if _marks_bar == null:
		_marks_bar = _MarksBar.new()
		_marks_bar.custom_minimum_size = Vector2(0, 26)
		hero_health_bar.add_sibling(_marks_bar)
		_guard_bar = _GuardBar.new()
		_guard_bar.custom_minimum_size = Vector2(0, 16)
		hero_health_bar.add_sibling(_guard_bar)
		_adapt_strip = _AdaptStrip.new()
		_adapt_strip.custom_minimum_size = Vector2(0, 40)
		hero_health_bar.add_sibling(_adapt_strip)
	_marks_bar.hero = hero
	_guard_bar.hero = hero
	_adapt_strip.hero = hero


## The hero's STAMINA (blue). Every roll costs some. Empty = EXHAUSTED: he can't roll.
class _GuardBar extends Control:
	var hero: Hero

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if hero == null or not is_instance_valid(hero) or hero.is_dead:
			return
		var w := size.x
		var r := Rect2(Vector2(0, 3), Vector2(w, size.y - 6))
		draw_rect(r, Color(0.05, 0.05, 0.08, 0.9))
		var p := clampf(hero.stamina / maxf(hero.stamina_max, 1.0), 0.0, 1.0)
		var col := Color(0.45, 0.65, 1.0)
		if hero.is_exhausted():
			col = Color(0.4, 0.4, 0.5)
			p = 0.0
		draw_rect(Rect2(r.position, Vector2(w * p, r.size.y)), col)
		var cost_x := w * Hero.ROLL_COST / maxf(hero.stamina_max, 1.0)
		var x := cost_x
		while x < w:
			draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(0, 0, 0, 0.5), 1.0)
			x += cost_x
		draw_rect(r, Color(UiStyle.IRON_LIGHT, 0.9), false, 1.0)
		var text := "EXHAUSTED - CAN'T ROLL" if hero.is_exhausted() else "Stamina (rolls)"
		if hero.phase_two:
			text += "   ·   PHASE 2  ·  SHIELD %d/%d" % [hero.shield, Hero.SHIELD_CHARGES]
		draw_string(UiStyle.title_bold, Vector2(4, size.y - 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.9) if hero.is_exhausted() else Color(0.05, 0.05, 0.1, 0.95))


## HE ADAPTS: 3 slots. A slot fills when he has seen the same attack 3 times in a row.
class _AdaptStrip extends Control:
	var hero: Hero
	var _t: float = 0.0
	var _known: Array = []
	var _flash: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		_flash = maxf(_flash - delta, 0.0)
		if hero and is_instance_valid(hero) and hero.adaptations != _known:
			if hero.adaptations.size() > 0 and (_known.is_empty() or hero.adaptations.back() != _known.back() or hero.adaptations.size() != _known.size()):
				_flash = 2.5
			_known = hero.adaptations.duplicate()
		queue_redraw()

	func _draw() -> void:
		if hero == null or not is_instance_valid(hero):
			return
		var slot_w := 150.0
		var gap := 8.0
		var total := HeroAdapt.MAX_SLOTS * slot_w + (HeroAdapt.MAX_SLOTS - 1) * gap
		var x0 := size.x / 2.0 - total / 2.0
		for i in HeroAdapt.MAX_SLOTS:
			var r := Rect2(Vector2(x0 + i * (slot_w + gap), 4), Vector2(slot_w, size.y - 8))
			draw_rect(r, Color(0.06, 0.05, 0.07, 0.92))
			if i < _known.size():
				var kind: String = _known[i]
				var col := HeroAdapt.color(kind)
				var newest := i == _known.size() - 1 and _flash > 0.0
				if newest:
					draw_rect(r.grow(2), Color(col, 0.35 + 0.3 * sin(_t * 10.0)), false, 2.0)
				draw_rect(Rect2(r.position, Vector2(4, r.size.y)), col)
				draw_string(UiStyle.title_bold, r.position + Vector2(10, r.size.y / 2.0 + 5), HeroAdapt.display_name(kind), HORIZONTAL_ALIGNMENT_LEFT, slot_w - 14, 13, col.lightened(0.25))
			else:
				draw_string(UiStyle.body_font, r.position + Vector2(slot_w / 2.0 - 6, r.size.y / 2.0 + 5), "—", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiStyle.MUTED)
			draw_rect(r, Color(UiStyle.IRON_LIGHT, 0.8), false, 1.0)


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
