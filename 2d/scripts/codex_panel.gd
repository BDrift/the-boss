extends PanelContainer
## THE CODEX (main menu): your demons, what the hero learns from each of them,
## and your best runs. Everything is read from the game's own lists, so it is
## always up to date.

signal closed


func _ready() -> void:
	custom_minimum_size = Vector2(760, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var title := UiStyle.title("CODEX", 34, UiStyle.BONE_BRIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var best := UiStyle.body("Best: %d rounds survived    ·    Runs: %d    ·    Wins: %d" % [Progress.best_rounds, Progress.runs_played, Progress.wins], 15, UiStyle.MUTED)
	best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(best)
	box.add_child(UiStyle.divider(600))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroll.add_child(list)
	list.add_child(UiStyle.overline("Your demons  ·  and the scar each one leaves", UiStyle.BLOOD_BRIGHT))
	for troop_type in MinionData.all_types():
		var info: Dictionary = MinionData.INFO[troop_type]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var left := VBoxContainer.new()
		left.custom_minimum_size = Vector2(190, 0)
		left.add_theme_constant_override("separation", -2)
		left.add_child(UiStyle.title(String(info["name"]).to_upper(), 18, info["color"]))
		var unlock := MinionData.unlock_round(troop_type)
		left.add_child(UiStyle.body("From round %d" % unlock if unlock > 1 else "From the start", 12, UiStyle.MUTED))
		row.add_child(left)
		var right := VBoxContainer.new()
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var text := UiStyle.body(info["text"], 14, UiStyle.BONE)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(480, 0)
		right.add_child(text)
		var counter: String = HeroCounters.COUNTER_FOR_SOURCE.get(troop_type, "")
		if counter != "":
			var c := UiStyle.body("The hero learns: %s - %s" % [HeroCounters.INFO[counter]["name"], HeroCounters.INFO[counter]["effect"]], 13, UiStyle.counter_color(counter))
			c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			c.custom_minimum_size = Vector2(480, 0)
			right.add_child(c)
		row.add_child(right)
		list.add_child(row)
	list.add_child(UiStyle.divider(600))
	list.add_child(UiStyle.overline("Your own Reap", UiStyle.BLOOD_BRIGHT))
	var boss_text := UiStyle.body("Hurt him most with your own attacks and he learns: %s - %s" % [HeroCounters.INFO["shield"]["name"], HeroCounters.INFO["shield"]["effect"]], 14, UiStyle.counter_color("shield"))
	boss_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boss_text.custom_minimum_size = Vector2(680, 0)
	list.add_child(boss_text)
	var back := UiStyle.quiet_button("Back", 18)
	back.custom_minimum_size = Vector2(200, 46)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): closed.emit())
	box.add_child(back)
