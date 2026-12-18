extends CanvasLayer
## The screen between rounds. Shows:
##  - how much damage the hero took from each of your sources,
##  - what the hero learned ("The hero learned from your imps - he found a holy sword!"),
##  - three random upgrades for you to pick from.
## The game is paused while this is open (this node keeps running because its
## Process Mode is set to "Always").

signal upgrade_chosen(upgrade_id: String)

@onready var title_label: Label = %TitleLabel
@onready var breakdown_label: RichTextLabel = %BreakdownLabel
@onready var learned_label: Label = %LearnedLabel
@onready var effect_label: Label = %EffectLabel
@onready var choices_box: HBoxContainer = %ChoicesBox

## The upgrades currently on screen (used by the automatic test).
var current_choices: Array = []
var _boss: Boss
var _reroll_button: Button


func _ready() -> void:
	hide()


var _spoils_label: Label


## Shows the war spoils line under the damage table (called before show_round_end()).
func set_spoils(troop_share: float, spoils: float) -> void:
	if _spoils_label == null:
		_spoils_label = Label.new()
		_spoils_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_spoils_label.add_theme_font_size_override("font_size", 18)
		_spoils_label.add_theme_color_override("font_color", Color(0.55, 0.75, 1.0))
		breakdown_label.add_sibling(_spoils_label)
	_spoils_label.text = "War spoils: your troops took %d%% of the hero's health  ->  +%d mana next round" % [
		roundi(troop_share * 100.0), spoils]


func show_round_end(round_number: int, damage_totals: Dictionary, top_source: String,
		counter: String, learn_message: String, choices: Array, boss: Boss) -> void:
	title_label.text = "Hero %d defeated!" % round_number
	breakdown_label.text = _build_breakdown(damage_totals, top_source)
	if counter != "":
		learned_label.text = learn_message
		learned_label.add_theme_color_override("font_color", HeroCounters.INFO[counter]["color"])
		effect_label.text = HeroCounters.INFO[counter]["name"] + ": " + HeroCounters.INFO[counter]["effect"] \
			+ "\nYour best tactic will work worse now. Try something else!"
	else:
		learned_label.text = learn_message
		learned_label.add_theme_color_override("font_color", Color(1, 0.6, 0.4))
		effect_label.text = ""

	_boss = boss
	_show_cards(choices)
	show()


func _show_cards(choices: Array) -> void:
	current_choices = choices
	for child in choices_box.get_children():
		child.queue_free()
	for upgrade in choices:
		choices_box.add_child(_make_card(upgrade, _boss))
	# Reroll button (only if the "Fate Weaver" perk gave rerolls).
	var game = get_parent()
	if _reroll_button == null:
		_reroll_button = Button.new()
		_reroll_button.custom_minimum_size = Vector2(220, 40)
		_reroll_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_reroll_button.pressed.connect(func(): _show_cards(game.reroll_upgrades()))
		choices_box.get_parent().add_child(_reroll_button)
	_reroll_button.text = "Reroll cards (%d left)" % game.rerolls_left
	_reroll_button.visible = game.rerolls_left > 0


func choose(upgrade_id: String) -> void:
	hide()
	upgrade_chosen.emit(upgrade_id)


## One clickable upgrade card: rarity-coloured border, title, text and level.
func _make_card(upgrade: Dictionary, boss: Boss) -> Button:
	var color: Color = UpgradeList.RARITY_COLOR[upgrade["rarity"]]
	var button := Button.new()
	button.custom_minimum_size = Vector2(250, 150)
	button.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.12, 0.07, 0.08, 0.97) if state == "normal" else Color(0.22, 0.1, 0.1, 0.97)
		box.border_color = color if state != "normal" else color.darkened(0.3)
		box.set_border_width_all(3 if state != "normal" else 2)
		box.set_corner_radius_all(8)
		button.add_theme_stylebox_override(state, box)
	button.pressed.connect(choose.bind(upgrade["id"]))
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	button.add_child(box)
	var rarity := Label.new()
	rarity.text = String(upgrade["rarity"]).to_upper()
	rarity.add_theme_color_override("font_color", color)
	rarity.add_theme_font_size_override("font_size", 13)
	var title := Label.new()
	title.text = upgrade["title"]
	title.add_theme_font_size_override("font_size", 21)
	var text := Label.new()
	text.text = Upgrades.describe(upgrade)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(225, 0)
	text.add_theme_font_size_override("font_size", 15)
	text.add_theme_color_override("font_color", Color(0.85, 0.82, 0.8))
	var level := Label.new()
	level.text = "Level %d / %d" % [boss.upgrade_level(upgrade["id"]) + 1, upgrade["max"]] if upgrade["max"] > 1 else ""
	level.add_theme_font_size_override("font_size", 13)
	level.add_theme_color_override("font_color", Color(0.6, 0.58, 0.55))
	for label in [rarity, title, text, level]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(label)
	return button


## Makes a small text "bar chart" of the damage per source, biggest first.
func _build_breakdown(totals: Dictionary, top_source: String) -> String:
	var total := 0.0
	for source in totals:
		total += totals[source]
	var sources := totals.keys()
	sources.sort_custom(func(a, b): return totals[a] > totals[b])
	var text := "[b]Damage dealt to the hero this round:[/b]\n[table=4]"
	for source in sources:
		var amount: float = totals[source]
		if amount <= 0.0 and source != "boss" and not MinionData.ORDER.has(source):
			continue
		var share := amount / total if total > 0.0 else 0.0
		var bar := "█".repeat(maxi(int(round(share * 30.0)), 1 if amount > 0.0 else 0))
		var color := "#dddddd"
		var note := ""
		if source == top_source:
			color = "#ffcc44"
			note = "  <- he learned from this"
		elif amount <= 0.0:
			color = "#777777"
		text += "[cell][color=%s]%s   [/color][/cell]" % [color, MinionData.display_name(source)]
		text += "[cell][color=%s]%s [/color][/cell]" % [color, bar]
		text += "[cell][color=%s]%d (%d%%)[/color][/cell]" % [color, amount, round(share * 100.0)]
		text += "[cell][color=%s]%s[/color][/cell]" % [color, note]
	text += "[/table]"
	return text
