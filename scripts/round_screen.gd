extends CanvasLayer
## The screen between rounds. Shows:
##  - which of your sources hurt the hero most (animated bars),
##  - what the hero learned ("The hero learned from your imps - he found a holy sword!"),
##  - your war spoils,
##  - upgrade cards to pick from (rarity colour + glow, dealt in like cards).
## The game is paused while this is open (this node keeps running because its
## Process Mode is set to "Always"). The look comes from scenes/ui/theme.tres.

signal upgrade_chosen(upgrade_id: String)

## Colour of each damage source in the bars (troops use their colour from minion_data.gd).
const SOURCE_COLOR := {"boss": Color(1.0, 0.35, 0.2)}

@onready var panel: Control = %Panel
@onready var title_label: Label = %TitleLabel
@onready var damage_box: VBoxContainer = %DamageBox
@onready var learned_card: PanelContainer = %LearnedCard
@onready var learned_label: Label = %LearnedLabel
@onready var effect_label: Label = %EffectLabel
@onready var spoils_label: Label = %SpoilsLabel
@onready var choices_box: HBoxContainer = %ChoicesBox

## The upgrades currently on screen (used by the automatic test).
var current_choices: Array = []
var _boss: Boss
var _reroll_button: Button
var _choosing: bool = false
# Rare and epic cards glow and pulse: [StyleBoxFlat, rarity colour] pairs.
var _glowing: Array = []
var _time: float = 0.0


func _ready() -> void:
	hide()


## Shows the war spoils line (called before show_round_end()).
func set_spoils(troop_share: float, spoils: float) -> void:
	spoils_label.text = "War spoils: your troops took %d%% of the hero's health   ->   +%d mana next round" % [
		roundi(troop_share * 100.0), spoils]


func show_round_end(round_number: int, damage_totals: Dictionary, top_source: String,
		counter: String, learn_message: String, choices: Array, boss: Boss) -> void:
	title_label.text = "Hero %d defeated!" % round_number
	_build_damage_bars(damage_totals, top_source)
	var learned_style := StyleBoxFlat.new()
	var theme_style := learned_card.get_theme_stylebox("panel", &"Card")
	if theme_style is StyleBoxFlat:
		learned_style = theme_style.duplicate()
	if counter != "":
		var color: Color = HeroCounters.INFO[counter]["color"]
		learned_label.text = learn_message
		learned_label.add_theme_color_override("font_color", color)
		effect_label.text = HeroCounters.INFO[counter]["name"] + ": " + HeroCounters.INFO[counter]["effect"] \
			+ "\nYour best tactic will work worse now. Try something else!"
		learned_style.border_color = color.darkened(0.2)
		learned_style.set_border_width_all(3)
		learned_style.shadow_color = Color(color, 0.25)
		learned_style.shadow_size = 18
		learned_style.shadow_offset = Vector2.ZERO
	else:
		learned_label.text = "The hero learned nothing this time."
		learned_label.remove_theme_color_override("font_color")
		effect_label.text = ""
	learned_card.add_theme_stylebox_override("panel", learned_style)

	_boss = boss
	_choosing = false
	show()
	UiJuice.pop_in(panel)
	# The title slams in, the "learned" card pops in a moment later.
	title_label.pivot_offset = title_label.size / 2.0
	title_label.scale = Vector2(2.0, 2.0)
	var tween := title_label.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(title_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	UiJuice.pop_in(learned_card, 0.35)
	_show_cards(choices)


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	# Rare and epic cards breathe: their glow grows and shrinks.
	for pair in _glowing:
		var style: StyleBoxFlat = pair[0]
		var color: Color = pair[1]
		var pulse := 0.5 + 0.5 * sin(_time * 3.0)
		style.shadow_color = Color(color, 0.25 + 0.35 * pulse)
		style.shadow_size = int(10 + 10 * pulse)


func _show_cards(choices: Array) -> void:
	current_choices = choices
	_glowing.clear()
	for child in choices_box.get_children():
		child.queue_free()
	var cards: Array = []
	for upgrade in choices:
		var card := _make_card(upgrade, _boss)
		choices_box.add_child(card)
		cards.append(card)
	UiJuice.deal_in(cards, 0.12)
	# Reroll button (only if the "Fate Weaver" perk gave rerolls).
	var game = get_parent()
	if _reroll_button == null:
		_reroll_button = Button.new()
		_reroll_button.custom_minimum_size = Vector2(240, 44)
		_reroll_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_reroll_button.pressed.connect(func(): _show_cards(game.reroll_upgrades()))
		choices_box.get_parent().add_child(_reroll_button)
	_reroll_button.text = "Reroll cards (%d left)" % game.rerolls_left
	_reroll_button.visible = game.rerolls_left > 0


## Picks an upgrade. The chosen card jumps, the others fade, then the next round starts.
func choose(upgrade_id: String) -> void:
	if _choosing:
		return
	_choosing = true
	Effects.play_sound(self, "upgrade_pick")
	for i in current_choices.size():
		if i >= choices_box.get_child_count():
			break
		var card := choices_box.get_child(i) as Control
		var tween := card.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		if current_choices[i]["id"] == upgrade_id:
			tween.tween_property(card, "scale", Vector2(1.18, 1.18), 0.12).set_trans(Tween.TRANS_BACK)
			tween.tween_property(card, "modulate", Color(1.6, 1.5, 1.3), 0.1)
		else:
			tween.tween_property(card, "modulate:a", 0.0, 0.2)
			tween.parallel().tween_property(card, "scale", Vector2(0.85, 0.85), 0.2)
	await get_tree().create_timer(0.4, true, false, true).timeout
	hide()
	upgrade_chosen.emit(upgrade_id)


## One clickable upgrade card: rarity ribbon, title, text and level pips.
func _make_card(upgrade: Dictionary, boss: Boss) -> Button:
	var color: Color = UpgradeList.RARITY_COLOR[upgrade["rarity"]]
	var button := Button.new()
	button.custom_minimum_size = Vector2(280, 330)
	button.focus_mode = Control.FOCUS_NONE
	var styles := {}
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.1, 0.06, 0.07, 0.98) if state == "normal" else Color(0.17, 0.08, 0.08, 0.98)
		style.border_color = color.darkened(0.25) if state == "normal" else color.lightened(0.2)
		style.set_border_width_all(3)
		style.border_width_top = 6
		style.set_corner_radius_all(12)
		style.shadow_color = Color(color, 0.0 if state == "normal" else 0.55)
		style.shadow_size = 0 if state == "normal" else 22
		button.add_theme_stylebox_override(state, style)
		styles[state] = style
	if upgrade["rarity"] != "common":
		_glowing.append([styles["normal"], color])
	button.pressed.connect(choose.bind(upgrade["id"]))

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 10)
	button.add_child(box)
	var rarity := Label.new()
	rarity.text = String(upgrade["rarity"]).to_upper()
	rarity.add_theme_color_override("font_color", color)
	rarity.add_theme_font_size_override("font_size", 15)
	var title := Label.new()
	title.text = upgrade["title"]
	title.theme_type_variation = &"Header"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1, 0.9, 0.75) if upgrade["rarity"] == "common" else color.lightened(0.35))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(248, 0)
	var line := HSeparator.new()
	var text := Label.new()
	text.text = Upgrades.describe(upgrade)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(248, 0)
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("font_size", 19)
	text.add_theme_color_override("font_color", Color(0.9, 0.86, 0.82))
	var level := Label.new()
	level.add_theme_font_size_override("font_size", 20)
	level.add_theme_color_override("font_color", color)
	if upgrade["max"] > 1:
		# Level pips: filled = the levels you will have after picking it.
		var have := boss.upgrade_level(upgrade["id"]) + 1
		level.text = "●".repeat(have) + "○".repeat(maxi(upgrade["max"] - have, 0))
	for node in [rarity, title, line, text, level]:
		if node is Label:
			node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(node)
	return button


## One animated bar per damage source, biggest first.
func _build_damage_bars(totals: Dictionary, top_source: String) -> void:
	# Keep the title (first child), remove the old bars.
	for child in damage_box.get_children():
		if child.get_index() > 0:
			child.queue_free()
	var total := 0.0
	for source in totals:
		total += totals[source]
	var sources := totals.keys()
	sources.sort_custom(func(a, b): return totals[a] > totals[b])
	for i in sources.size():
		var source: String = sources[i]
		var amount: float = totals[source]
		var share := amount / total if total > 0.0 else 0.0
		var color: Color = SOURCE_COLOR.get(source, Color.WHITE)
		if MinionData.INFO.has(source):
			color = MinionData.INFO[source]["color"]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var name_label := Label.new()
		name_label.text = MinionData.display_name(source)
		name_label.custom_minimum_size = Vector2(100, 0)
		name_label.add_theme_color_override("font_color", color)
		row.add_child(name_label)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(200, 22)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fill := StyleBoxFlat.new()
		fill.bg_color = color if source == top_source else color.darkened(0.4)
		fill.set_corner_radius_all(4)
		bar.add_theme_stylebox_override("fill", fill)
		bar.max_value = 1.0
		bar.value = 0.0
		row.add_child(bar)
		var number := Label.new()
		number.text = "%d  (%d%%)" % [amount, roundi(share * 100.0)]
		number.custom_minimum_size = Vector2(110, 0)
		number.add_theme_color_override("font_color", Color(1, 0.85, 0.4) if source == top_source else Color(0.75, 0.72, 0.7))
		row.add_child(number)
		damage_box.add_child(row)
		# The bars grow one after another.
		var tween := bar.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_interval(0.25 + 0.08 * i)
		tween.tween_property(bar, "value", share, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if top_source != "":
		var note := Label.new()
		note.text = "He learns from the biggest one."
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.add_theme_font_size_override("font_size", 15)
		note.add_theme_color_override("font_color", Color(0.65, 0.6, 0.58))
		damage_box.add_child(note)
