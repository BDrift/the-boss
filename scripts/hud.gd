extends CanvasLayer
## The in-game HUD: boss health, mana, claw and slam cooldowns, hero health, round number,
## the hero's learned counters, and the four minion buttons (with costs).
## You can click the buttons or press 1-4.
## During the horde phase a big rage meter sits at the bottom of the screen;
## when it is full, "RAGE FULL! PRESS F TO TRANSFORM" pulses above it.

var _boss: Boss
var _hero: Hero
var _buttons: Array[Button] = []

@onready var boss_health_bar: ProgressBar = %BossHealthBar
@onready var boss_health_label: Label = %BossHealthLabel
@onready var mana_bar: ProgressBar = %ManaBar
@onready var mana_label: Label = %ManaLabel
@onready var slam_bar: ProgressBar = %SlamBar
@onready var claw_bar: ProgressBar = %ClawBar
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
# "Chip" bars: a light bar behind a health bar that shows the health just
# lost, then slides down after a moment (like in most action games).
var _chip_bars: Dictionary = {}  # health bar -> chip bar
# Red glow around the screen edges: grows with rage, throbs when the boss is low.
var _vignette: ColorRect
var _vignette_mat: ShaderMaterial
var _vignette_time: float = 0.0

const VIGNETTE_SHADER := """
shader_type canvas_item;
uniform float intensity = 0.0;
uniform vec4 tint : source_color = vec4(0.9, 0.05, 0.02, 1.0);
void fragment() {
	vec2 d = UV - vec2(0.5);
	float edge = smoothstep(0.42, 0.85, length(d * vec2(1.0, 1.3)));
	COLOR = vec4(tint.rgb, edge * intensity);
}
"""

var _game


## Called once by main.gd when the game starts.
func setup(game, boss: Boss) -> void:
	_game = game
	_boss = boss
	game.phase_changed.connect(_on_phase_changed)
	_add_chip_bar(boss_health_bar)
	_add_chip_bar(hero_health_bar)
	_add_vignette()
	boss.health_changed.connect(_on_boss_health_changed)
	boss.mana_changed.connect(_on_mana_changed)
	boss.rage_changed.connect(_on_rage_changed)
	boss.troop_soul.connect(_on_troop_soul)
	boss.order_given.connect(_on_order_given)
	_build_horde_controls()
	rage_call.text = "RAGE FULL!  PRESS F TO TRANSFORM"
	_on_rage_changed(boss.rage)
	game.round_started.connect(_on_round_started)
	_on_boss_health_changed(boss.health, boss.max_health)
	_on_mana_changed(boss.mana, boss.max_mana)
	_build_minion_buttons()


func _process(delta: float) -> void:
	if _boss == null:
		return
	_update_horde_rage(delta)
	_update_horde_controls()
	_update_vignette(delta)
	slam_bar.value = 1.0 - _boss.get_slam_cooldown_ratio()
	claw_bar.value = 1.0 - _boss.get_claw_cooldown_ratio()
	# Claws and slam only exist in the full demon form.
	slam_bar.get_parent().visible = not _boss.normal_form
	claw_bar.get_parent().visible = not _boss.normal_form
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
	round_label.text = "Round %d / %d" % [round_number, ProgressionList.RUN_ROUNDS]
	if hero.is_champion:
		round_label.text += "  -  THE CHAMPION"
	elif round_number % ProgressionList.ELITE_EVERY == 0:
		round_label.text += "  -  ELITE"
	hero.health_changed.connect(_on_hero_health_changed)
	_on_hero_health_changed(hero.health, hero.max_health)
	var gear: Array[String] = []
	for counter in hero.counters:
		gear.append(HeroCounters.level_name(counter, hero.counters[counter]))
	hero_gear_label.text = "Hero habits: " + (", ".join(gear) if gear.size() > 0 else "none yet")


func _on_boss_health_changed(current: float, maximum: float) -> void:
	_set_health_bar(boss_health_bar, current, maximum)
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
		rage_label.text = "Rage  FULL - press F!"
	else:
		rage_label.text = "Rage  %d%%" % floori(current)


func _on_hero_health_changed(current: float, maximum: float) -> void:
	_set_health_bar(hero_health_bar, current, maximum)
	hero_health_label.text = "Hero  %d / %d" % [ceili(current), ceili(maximum)]


func _on_phase_changed(_phase) -> void:
	# The summon buttons are only useful while the boss is in the arena.
	minion_buttons.visible = _game.phase == _game.Phase.BOSS
	# The big rage meter only during the horde phase.
	horde_rage.visible = _game.phase == _game.Phase.HORDES
	if _horde_controls:
		_horde_controls.visible = horde_rage.visible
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
	var alive := get_tree().get_nodes_in_group("minions").size()
	var seconds := int(wm.time_running)
	horde_info_label.text = "Demons fighting: %d     Horde time %d:%02d     [Space] send a pack now" % [
		alive, seconds / 60, seconds % 60]


## Shows the pulsing "RAGE FULL! PRESS F TO TRANSFORM" text while you may transform.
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


# ---------------------------------------------------------------- Toasts

## A short message that pops in at the top of the screen and fades (set bonuses...).
func toast(text: String, color: Color = Color.WHITE) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"Header"
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.position.y = 110.0 + 44.0 * _toasts
	_toasts += 1
	label.pivot_offset = label.size / 2.0
	label.scale = Vector2(1.6, 1.6)
	label.modulate.a = 0.0
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 1.0, 0.2)
	tween.tween_interval(3.0)
	tween.tween_property(label, "modulate:a", 0.0, 0.6)
	tween.tween_callback(func():
		_toasts = maxi(_toasts - 1, 0)
		label.queue_free())


var _toasts: int = 0


# ---------------------------------------------------------------- Horde controls

## The row of buttons above the rage meter in the horde phase (normal form).
## Few buttons on purpose: you lead the horde by WALKING (demons in your ring
## follow you; stand still and they attack). Built in code so it is easy to
## add buttons.
var _horde_controls: HBoxContainer
var _shove_button: Button
var _command_button: Button
var _sacrifice_button: Button
var _drums_button: Button
var _gate_button: Button
var _transform_button: Button


func _build_horde_controls() -> void:
	_horde_controls = HBoxContainer.new()
	_horde_controls.alignment = BoxContainer.ALIGNMENT_CENTER
	_horde_controls.add_theme_constant_override("separation", 6)
	add_child(_horde_controls)
	_horde_controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE)
	_horde_controls.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_horde_controls.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_horde_controls.offset_bottom = -104.0
	_horde_controls.offset_top = -152.0
	_shove_button = _horde_button(Color(1, 0.75, 0.5))
	_shove_button.pressed.connect(func(): _boss.try_shove())
	_command_button = _horde_button(Color(1, 0.4, 0.25))
	_command_button.pressed.connect(func(): _boss.try_command_roar())
	_sacrifice_button = _horde_button(Color(0.9, 0.15, 0.2))
	_sacrifice_button.pressed.connect(func(): _boss.try_sacrifice())
	# War Drums only shows when it is unlocked in the Throne Room.
	if Progress.is_unlocked("war_drums"):
		_drums_button = _horde_button(Color(1, 0.6, 0.2))
		_drums_button.pressed.connect(func(): _boss.try_war_drums())
	_horde_controls.add_child(VSeparator.new())
	_gate_button = _horde_button(Color(0.8, 0.75, 0.6))
	_gate_button.pressed.connect(func(): _game.wave_manager.cycle_gate())
	_transform_button = _horde_button(Color(1, 0.3, 0.15))
	_transform_button.pressed.connect(func():
		if _boss.is_rage_full():
			_game.transform_boss()
		else:
			flash_rage_not_full())
	_horde_controls.visible = false


func _horde_button(color: Color) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(124, 46)
	button.focus_mode = Control.FOCUS_NONE  # Keys never "press" a focused button.
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_color_override("font_color", color.lightened(0.35))
	_horde_controls.add_child(button)
	return button


func _update_horde_controls() -> void:
	if _horde_controls == null or not _horde_controls.visible:
		return
	var cd: Dictionary = _boss.ability_cooldowns
	_set_ability_button(_shove_button, "Left click  Shove\npush him in!", cd["shove"])
	_set_ability_button(_command_button, "Right click  Roar\ndemons near you attack", cd["command"])
	_set_ability_button(_sacrifice_button, "E  Sacrifice\ndemons near you", cd["sacrifice"])
	if _drums_button:
		_set_ability_button(_drums_button, "R  War Drums\nALL demons charge", cd["war_drums"])
	var gate: int = _game.wave_manager.chosen_gate
	_gate_button.text = "Tab  Gate\n%s" % ("all gates" if gate < 0 else WaveManager.GATE_NAMES[gate])
	_transform_button.text = "F  TRANSFORM\n%s" % ("READY!" if _boss.is_rage_full() else "rage %d%%" % floori(_boss.rage))
	_transform_button.modulate = Color(1.3, 1.1, 1.0) if _boss.is_rage_full() else Color(1, 1, 1, 0.5)


func _set_ability_button(button: Button, text: String, cooldown_left: float) -> void:
	if cooldown_left > 0.0:
		button.text = text.get_slice("\n", 0) + "\n%ds" % ceili(cooldown_left)
		button.modulate = Color(1, 1, 1, 0.45)
	else:
		button.text = text
		button.modulate = Color.WHITE


## Shouts for the orders the demons near you carry out (command roar).
const ORDER_SHOUTS := {"command": "RIP HIM APART!"}


func _on_order_given(order: String) -> void:
	if order == "command":
		UiJuice.punch(_command_button, 0.15)
	elif order == "war_drums" and _drums_button:
		UiJuice.punch(_drums_button, 0.15)
	var hero := get_tree().get_first_node_in_group("hero") as Node3D
	if hero and ORDER_SHOUTS.has(order):
		Effects.spawn_text(hero.get_parent(), hero.global_position + Vector3(0, 4.2, 0), ORDER_SHOUTS[order],
			Color(1, 0.55, 0.35), 56)


# ---------------------------------------------------------------- Juice

## Souls: every demon that dies in the horde phase sends a glowing spark from
## where it died into the big rage meter, which pulses when it arrives.
## At most this many fly at once (the rage counts either way).
const MAX_SOULS_IN_FLIGHT := 28
var _souls_in_flight: int = 0
var _soul_texture: GradientTexture2D


func _on_troop_soul(world_position: Vector3, is_large: bool) -> void:
	if not horde_rage.visible or _souls_in_flight >= MAX_SOULS_IN_FLIGHT:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.is_position_behind(world_position):
		return
	var start := camera.unproject_position(world_position + Vector3(0, 1.0, 0))
	var bar_rect := big_rage_bar.get_global_rect()
	# Land on the bar where it is filled up to (that is where the rage grows).
	var fill := clampf(big_rage_bar.value / 100.0, 0.03, 0.97)
	var target := bar_rect.position + Vector2(bar_rect.size.x * fill, bar_rect.size.y * 0.5)
	if _soul_texture == null:
		_soul_texture = GradientTexture2D.new()
		_soul_texture.fill = GradientTexture2D.FILL_RADIAL
		_soul_texture.fill_from = Vector2(0.5, 0.5)
		_soul_texture.fill_to = Vector2(0.5, 0.0)
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 0.95, 0.8, 1))
		gradient.set_color(1, Color(1, 0.2, 0.05, 0))
		gradient.add_point(0.35, Color(1, 0.45, 0.15, 0.9))
		_soul_texture.gradient = gradient
	var soul := TextureRect.new()
	soul.texture = _soul_texture
	soul.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	soul.stretch_mode = TextureRect.STRETCH_SCALE
	soul.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var size := 34.0 if is_large else 20.0
	soul.size = Vector2(size, size)
	soul.pivot_offset = soul.size * 0.5
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	soul.material = glow
	add_child(soul)
	_souls_in_flight += 1
	# Curves up first, then swoops down into the bar.
	var control := start.lerp(target, 0.3) + Vector2(randf_range(-160, 160), -randf_range(120, 260))
	var duration := randf_range(0.55, 0.8)
	var tween := soul.create_tween()
	tween.tween_method(func(t: float):
		var a := start.lerp(control, t)
		var b := control.lerp(target, t)
		soul.position = a.lerp(b, t) - soul.size * 0.5
		soul.scale = Vector2.ONE * lerpf(1.0, 0.6, t), 0.0, 1.0, duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func():
		_souls_in_flight -= 1
		soul.queue_free()
		_pulse_rage_bar(is_large))


## The rage bar brightens for a moment when a soul hits it.
func _pulse_rage_bar(big: bool) -> void:
	var tween := big_rage_bar.create_tween()
	tween.tween_property(big_rage_bar, "modulate", Color(1.8, 1.3, 1.1) if big else Color(1.35, 1.15, 1.05), 0.04)
	tween.tween_property(big_rage_bar, "modulate", Color.WHITE, 0.2)
	if big:
		UiJuice.punch(horde_rage, 0.04)

## Puts a light "chip" bar behind a health bar (see _chip_bars above).
func _add_chip_bar(bar: ProgressBar) -> void:
	var chip := ProgressBar.new()
	chip.show_percentage = false
	chip.show_behind_parent = true
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.set_anchors_preset(Control.PRESET_FULL_RECT)
	chip.add_theme_stylebox_override("background", bar.get_theme_stylebox("background"))
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1, 0.92, 0.75)
	fill.set_corner_radius_all(4)
	chip.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	bar.add_child(chip)
	_chip_bars[bar] = chip


## Updates a health bar: the bar drops at once, the chip behind it follows
## after a short pause, and the bar flashes when it takes a big hit.
func _set_health_bar(bar: ProgressBar, current: float, maximum: float) -> void:
	var chip: ProgressBar = _chip_bars.get(bar)
	var lost := bar.value - current
	bar.max_value = maximum
	bar.value = current
	if chip == null:
		return
	chip.max_value = maximum
	if current >= chip.value or lost < 0.0:
		chip.value = current  # Healing or a new round: no chip.
		return
	if chip.has_meta("tween"):
		(chip.get_meta("tween") as Tween).kill()
	var tween := create_tween()
	tween.tween_interval(0.35)
	tween.tween_property(chip, "value", current, 0.4).set_ease(Tween.EASE_IN)
	chip.set_meta("tween", tween)
	if lost >= maximum * 0.02:
		var flash := create_tween()
		flash.tween_property(bar, "modulate", Color(2.0, 2.0, 2.0), 0.04)
		flash.tween_property(bar, "modulate", Color.WHITE, 0.18)


func _add_vignette() -> void:
	_vignette = ColorRect.new()
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = VIGNETTE_SHADER
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = shader
	_vignette_mat.set_shader_parameter("intensity", 0.0)
	_vignette.material = _vignette_mat
	add_child(_vignette)
	move_child(_vignette, 0)  # Behind all the bars and text.


func _update_vignette(delta: float) -> void:
	_vignette_time += delta
	var goal := 0.0
	if _game.phase == _game.Phase.HORDES:
		# Grows with your rage, and throbs when it is full.
		goal = _boss.rage / 100.0 * 0.22
		if _boss.is_rage_full():
			goal = 0.38 + 0.14 * sin(_vignette_time * 6.0)
	elif _game.phase == _game.Phase.BOSS and _boss.health < _boss.max_health * 0.3:
		# Heartbeat when the boss is close to death.
		var beat := pow(maxf(sin(_vignette_time * 7.0), 0.0), 8.0)
		goal = 0.3 + 0.35 * beat
	var current: float = _vignette_mat.get_shader_parameter("intensity")
	_vignette_mat.set_shader_parameter("intensity", lerpf(current, goal, 1.0 - exp(-8.0 * delta)))
