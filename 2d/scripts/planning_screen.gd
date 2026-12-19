extends CanvasLayer
## THE HERO ARRIVES: shown at the start of every round (the game is paused).
## Who he is, what he remembers from you, how strong he is, which demons your
## horde will bring, and (in the first rounds) how to fight. ENTER THE ARENA starts it.

## Sent when you press ENTER THE ARENA (the array is empty: you don't plan waves any more).
signal plan_confirmed(waves: Array)

var _boss: Boss
var _root: Control


func _ready() -> void:
	hide()


func open(round_number: int, hero: Hero, boss: Boss) -> void:
	_boss = boss
	if _root:
		_root.queue_free()
	_build(round_number, hero)
	show()
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.35)


func confirm() -> void:
	if not visible:
		return
	hide()
	plan_confirmed.emit([])


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo \
			and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		confirm()


func _build(round_number: int, hero: Hero) -> void:
	var game = get_parent()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(UiStyle.ABYSS, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_root.add_child(UiStyle.vignette(0.95))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(UiStyle.IRON_LIGHT, Color(UiStyle.ABYSS_2, 0.97)))
	panel.custom_minimum_size = Vector2(980, 0)
	center.add_child(panel)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	panel.add_child(page)

	# Header: round, name, class.
	var over := UiStyle.overline("Round %d / %d   ·   %s" % [round_number, ChampionList.FINAL_ROUND,
		"A hero enters your dungeon" if round_number <= 1 else "The hero returns, stronger"], UiStyle.BLOOD_BRIGHT)
	over.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(over)
	var title := UiStyle.title(game.hero_full_name().to_upper(), 44, UiStyle.BONE_BRIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(title)
	var class_info: Dictionary = ChampionList.CLASSES[hero.hero_class]
	var sub_text := "The %s  ·  %s" % [class_info["name"], class_info["text"]]
	if not hero.traits.is_empty():
		sub_text = ChampionList.hero_title(hero.round_number, hero.traits) + "   ·   " + sub_text
	var sub := UiStyle.body(sub_text, 16, UiStyle.GOLD if not hero.traits.is_empty() else UiStyle.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(sub)
	page.add_child(UiStyle.divider(700))

	# Two columns: what he remembers / his strength.
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 40)
	page.add_child(cols)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	left.add_child(UiStyle.overline("He remembers"))
	var all := hero.innate.duplicate()
	all.merge(hero.counters, true)
	left.add_child(UiWidgets.memory_strip(all, game.last_learned))
	for counter in all:
		var info: Dictionary = HeroCounters.INFO[counter]
		var line := UiStyle.body("%s - %s" % [info["name"], info["effect"]], 14, UiStyle.BONE)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(520, 0)
		left.add_child(line)
	if not game.hero_scars.is_empty():
		var scars := UiStyle.body("Scars: " + "; ".join(game.hero_scars.slice(-3)), 13, Color(0.8, 0.45, 0.45))
		scars.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		scars.custom_minimum_size = Vector2(520, 0)
		left.add_child(scars)
	cols.add_child(left)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(300, 0)
	right.add_theme_constant_override("separation", 6)
	right.add_child(UiStyle.overline("His strength"))
	right.add_child(_stat_row("Health", "%d" % hero.max_health))
	right.add_child(_stat_row("Damage", "%.0f" % hero.damage))
	right.add_child(_stat_row("Dodge", "%d%%" % roundi(hero.dodge_chance * 100.0)))
	if game.hero_veteran > 0:
		right.add_child(_stat_row("Veteran", "+%d%%" % roundi(Hero.VETERAN_BONUS * 100 * game.hero_veteran)))
	for t in hero.traits:
		var info: Dictionary = ChampionList.TRAITS[t]
		var line := UiStyle.body("%s - %s" % [info["name"], info["text"]], 13, UiStyle.GOLD)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(300, 0)
		right.add_child(line)
	cols.add_child(right)

	page.add_child(UiStyle.divider(700))
	page.add_child(_horde_row(round_number))
	if round_number <= 2:
		page.add_child(_how_to_fight())

	var button := UiStyle.cta_button("ENTER THE ARENA", 340)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(confirm)
	page.add_child(button)


func _stat_row(label: String, value: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := UiStyle.body(label, 16, UiStyle.MUTED)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(UiStyle.number(value, 20))
	return row


## Which demons the horde brings, from your build (and any NEW demon this round).
func _horde_row(round_number: int) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var head := UiStyle.overline("Your horde")
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(head)
	var wm: WaveManager = get_parent().wave_manager
	wm._boss = _boss
	wm.round_number = round_number
	var weights := wm.get_weights()
	var total := 0.0
	for t in weights:
		total += weights[t]
	var text := UiStyle.rich(16)
	text.custom_minimum_size = Vector2(920, 0)
	var parts: Array[String] = []
	for t in weights:
		parts.append("[color=#%s]%s %d%%[/color]" % [MinionData.INFO[t]["color"].to_html(false), MinionData.INFO[t]["plural"], roundi(weights[t] / total * 100.0)])
	text.text = "[center]" + "     ".join(parts)
	for t in weights:
		if WaveManager.unlock_round_for(_boss, t) == round_number and round_number > 1:
			text.text += "\n[color=#%s][b]NEW DEMON: %s.[/b][/color] %s" % [MinionData.INFO[t]["color"].to_html(false), MinionData.INFO[t]["name"], MinionData.INFO[t]["text"]]
	text.text += "[/center]"
	if Features.duel_test_mode:
		text.text = "[center]He is small and fast: he circles you, shoots, LEAPS at you and ROLLS out of your attacks. Every roll costs him [b]STAMINA[/b].\n" \
			+ "Use [b]LAVA[/b] and the walls to cut off his escape. Out of stamina (or knocked down) with 6+ marks: [b]SLAM[/b] for an [color=#d49b35][b]EXECUTION[/b][/color].\n" \
			+ "After each attack you are stuck in RECOVERY for a moment - that is when he dives in. Space DASH cancels an attack.\n" \
			+ "Hitting him fills your RAGE: full rage makes you bigger and your attacks larger. At half health he gets a SECOND WIND (shield + Sword Rain).\n" \
			+ "[color=#7a6f64]WASD move  ·  Left click x3 Combo  ·  Right click Slam  ·  Q / E / R your 3 chosen attacks (buy and swap them at The Altar)  ·  Space Dash  ·  1 Imp Rush[/color][/center]"
	box.add_child(text)
	return box


func _how_to_fight() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var head := UiStyle.overline("How to fight", UiStyle.GOLD)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(head)
	var text := UiStyle.rich(15)
	text.custom_minimum_size = Vector2(920, 0)
	text.text = "[center]Your demons [b]MARK[/b] the hero with every hit (the red diamonds at his feet). " \
		+ "Your [b]REAP[/b] (left click) uses up all marks for bonus damage. At 6+ marks the ring turns gold: " \
		+ "Reap now for an [color=#d49b35][b]EXECUTION[/b][/color].\n" \
		+ "When he winds up a heavy strike (red cone), [b]DASH[/b] out (Space) or Reap him to punish it.\n" \
		+ "[color=#7a6f64]WASD move   ·   Left click Reap   ·   Space Dash   ·   Right click Hellfire   ·   1-4 Orders   ·   Shift: Shift Gates (toward the mouse)[/color][/center]"
	box.add_child(text)
	return box
