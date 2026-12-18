extends CanvasLayer
## Shown when the boss dies: rounds survived, what the hero had learned,
## and a button to play again.

@onready var rounds_label: Label = %RoundsLabel
@onready var gear_label: Label = %GearLabel
@onready var restart_button: Button = %RestartButton
@onready var souls_label: Label = %SoulsLabel
@onready var menu_button: Button = %MenuButton
@onready var panel: Control = %Panel
@onready var title: Label = %Title
@onready var subtitle: Label = $Center/Panel/VBox/Subtitle


func _ready() -> void:
	hide()
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(func():
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))


## "won" = you beat the Champion of the last round (the run is won).
func show_game_over(rounds_survived: int, hero_counters: Dictionary, gold_earned: int, won: bool = false) -> void:
	souls_label.text = "+%d gold  (you have %d)    Best: %d / %d rounds\nSpend gold in the Throne Room in the main menu." % [
		gold_earned, Progress.gold, Progress.best_rounds, ProgressionList.RUN_ROUNDS]
	rounds_label.text = "You survived %d of %d rounds" % [rounds_survived, ProgressionList.RUN_ROUNDS]
	if won:
		title.text = "VICTORY"
		title.add_theme_color_override("font_color", Color(1, 0.82, 0.3))
		subtitle.text = "The Champion has fallen. The dungeon is yours."
		rounds_label.text = "All %d heroes defeated!" % ProgressionList.RUN_ROUNDS
		if Progress.max_oath() > Progress.active_oath():
			souls_label.text += "\nA new HERO'S OATH is open: swear it in the main menu for a harder run and more gold."
	var gear: Array[String] = []
	for counter in hero_counters:
		gear.append(HeroCounters.level_name(counter, hero_counters[counter]))
	gear_label.text = "The hero had learned: " + (", ".join(gear) if gear.size() > 0 else "nothing")
	show()
	UiJuice.pop_in(panel)
	# GAME OVER falls in big and heavy.
	title.pivot_offset = title.size / 2.0
	title.scale = Vector2(2.5, 2.5)
	title.modulate.a = 0.0
	var tween := title.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(title, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(title, "modulate:a", 1.0, 0.15)


func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()
