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
	# Read in 2 seconds: 1) NAME, 2) what he remembers (sigils), 3) ONE line of counterplay.
	# Everything else (stats, horde, how to fight) is small, below, or folded away.
	var game = get_parent()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(UiStyle.ABYSS, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_root.add_child(UiStyle.vignette(0.95))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(UiStyle.IRON_LIGHT, Color(UiStyle.ABYSS_2, 0.97)))
	panel.custom_minimum_size = Vector2(940, 0)
	center.add_child(panel)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	panel.add_child(page)
	var reveal: Array = []

	# 1. WHO.
	var over := UiStyle.overline("Round %d / %d   ·   %s" % [round_number, ChampionList.FINAL_ROUND,
		"A hero arrives" if round_number <= 1 else "The hero returns"], UiStyle.BLOOD_BRIGHT)
	over.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(over)
	var title := UiStyle.title(game.hero_full_name().to_upper(), 48, UiStyle.BONE_BRIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(title)
	reveal.append(title)
	var class_info: Dictionary = ChampionList.CLASSES[hero.hero_class]
	var sub_text: String = String(class_info["name"]).to_upper()
	if not hero.traits.is_empty():
		sub_text = ChampionList.hero_title(hero.round_number, hero.traits).to_upper() + "   ·   " + sub_text
	var sub := UiStyle.overline(sub_text, UiStyle.GOLD if not hero.traits.is_empty() else UiStyle.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(sub)

	# 2. WHAT HE REMEMBERS.
	var mem := VBoxContainer.new()
	mem.add_theme_constant_override("separation", 4)
	var mem_head := UiStyle.overline(Pronouns.fit("He remembers"))
	mem_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mem.add_child(mem_head)
	if Features.duel_test_mode:
		var names := []
		for kind in game.hero_adaptations:
			names.append(HeroAdapt.display_name(kind))
		var line := UiStyle.title("  ·  ".join(names) if not names.is_empty() else "Nothing yet", 20, UiStyle.BONE if not names.is_empty() else UiStyle.MUTED, false)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mem.add_child(line)
	else:
		var all := hero.innate.duplicate()
		all.merge(hero.counters, true)
		var strip := UiWidgets.memory_strip(all, game.last_learned)
		strip.alignment = BoxContainer.ALIGNMENT_CENTER
		mem.add_child(strip)
	page.add_child(mem)
	reveal.append(mem)

	# 3. ONE LINE OF COUNTERPLAY.
	var tip_box := PanelContainer.new()
	tip_box.add_theme_stylebox_override("panel", UiStyle.panel_box(UiStyle.GOLD.darkened(0.35), Color(UiStyle.ABYSS, 0.9)))
	var tip := UiStyle.body(Pronouns.fit(_counterplay(hero, game)), 18, UiStyle.BONE_BRIGHT)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(860, 0)
	tip_box.add_child(tip)
	page.add_child(tip_box)
	reveal.append(tip_box)

	# Details: small and quiet.
	var stats := [ "Health %d" % hero.max_health, "Damage %.0f" % hero.damage ]
	if not Features.duel_test_mode:
		stats.append("Dodge %d%%" % roundi(hero.dodge_chance * 100.0))
	if game.hero_veteran > 0:
		stats.append("Veteran +%d%%" % roundi(Hero.VETERAN_BONUS * 100 * game.hero_veteran))
	for t in hero.traits:
		stats.append(ChampionList.TRAITS[t]["name"])
	var stat_line := UiStyle.body("   ·   ".join(stats), 13, UiStyle.MUTED)
	stat_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(stat_line)
	if not game.hero_scars.is_empty():
		var scars := UiStyle.body(Pronouns.fit("Scars: " + "; ".join(game.hero_scars.slice(-2))), 12, Color(0.75, 0.45, 0.45))
		scars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		scars.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		scars.custom_minimum_size = Vector2(860, 0)
		page.add_child(scars)
	if not Features.duel_test_mode:
		page.add_child(_horde_row(round_number))

	# How to fight: always folded away, so the card reads in 2 seconds (name, memory, tip).
	# In round 1 the button is highlighted, and the HUD shows the controls for the first 10 s.
	var guide := _how_to_fight() if not Features.duel_test_mode else _horde_row(round_number)
	guide.visible = false
	var first := round_number <= 1
	var toggle_text := "How to fight  -  first run? Read this  (%s)" if first else "How to fight  (%s)"
	var toggle := UiStyle.quiet_button(toggle_text % "show", 14 if first else 13)
	if first:
		toggle.add_theme_color_override("font_color", UiStyle.BONE_BRIGHT)
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	toggle.pressed.connect(func():
		guide.visible = not guide.visible
		toggle.text = toggle_text % ("hide" if guide.visible else "show"))
	page.add_child(toggle)
	page.add_child(guide)

	var button := UiStyle.cta_button("ENTER THE ARENA", 340)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(confirm)
	page.add_child(button)

	# Reveal in order: name, memory, counterplay.
	for i in reveal.size():
		var c: Control = reveal[i]
		c.modulate.a = 0.0
		var tw := c.create_tween()
		tw.tween_interval(0.12 + 0.18 * i)
		tw.tween_property(c, "modulate:a", 1.0, 0.25)


## ONE sentence: how to beat THIS hero.
func _counterplay(hero: Hero, game) -> String:
	if Features.duel_test_mode:
		var line := ""
		match hero.hero_class:
			"knight": line = "He LEAPS at you from range: step out of the red circle, then punish the landing."
			"ranger": line = "He shoots VOLLEYS from afar: cut off his lanes with lava and close in."
			"cleric": line = "He HEALS with Holy Nova: any hit breaks it - stay on him."
			"berserker": line = "Hurt, he RUSHES you: bait him into your Smash."
			_: line = "He rolls out of your attacks: drain his stamina, then Slam."
		if not game.hero_adaptations.is_empty():
			line += "  He reads your %s - use something else." % HeroAdapt.display_name(game.hero_adaptations.back())
		return line
	var newest: String = game.last_learned
	if newest != "" and HeroCounters.INFO.has(newest):
		return "He carries %s now - lean on other demons than the ones it counters." % HeroCounters.INFO[newest]["name"]
	return "Let your demons MARK him, then Reap. Dash out of his red cone."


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
	var head := UiStyle.overline("How to fight" if Features.duel_test_mode else "Your horde")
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
	text.text = Pronouns.fit(text.text)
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
	text.text = Pronouns.fit(text.text)
	box.add_child(text)
	return box
