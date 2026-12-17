extends CanvasLayer
## The screen between rounds. Shows:
##  - how much damage the hero took from each of your sources,
##  - what the hero learned ("The hero learned from your skeletons - he found a holy sword!"),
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


func _ready() -> void:
	hide()


func show_round_end(round_number: int, damage_totals: Dictionary, top_source: String,
		counter: String, learn_message: String, choices: Array) -> void:
	title_label.text = "Hero %d defeated!" % round_number
	breakdown_label.text = _build_breakdown(damage_totals, top_source)
	if counter != "":
		learned_label.text = learn_message
		learned_label.add_theme_color_override("font_color", HeroCounters.INFO[counter]["color"])
		effect_label.text = HeroCounters.INFO[counter]["name"] + ": " + HeroCounters.INFO[counter]["effect"] \
			+ "\nYour best tactic will work worse now. Try something else!"
	else:
		learned_label.text = "The hero learned nothing this time."
		effect_label.text = ""

	current_choices = choices
	for child in choices_box.get_children():
		child.queue_free()
	for upgrade in choices:
		var button := Button.new()
		button.custom_minimum_size = Vector2(250, 110)
		button.text = "%s\n\n%s" % [upgrade["title"], upgrade["text"]]
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", 17)
		button.pressed.connect(choose.bind(upgrade["id"]))
		choices_box.add_child(button)
	show()


func choose(upgrade_id: String) -> void:
	hide()
	upgrade_chosen.emit(upgrade_id)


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
