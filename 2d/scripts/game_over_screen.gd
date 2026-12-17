extends CanvasLayer
## Shown when the boss dies: rounds survived, what the hero had learned,
## and a button to play again.

@onready var rounds_label: Label = %RoundsLabel
@onready var gear_label: Label = %GearLabel
@onready var restart_button: Button = %RestartButton
@onready var souls_label: Label = %SoulsLabel
@onready var menu_button: Button = %MenuButton


func _ready() -> void:
	hide()
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(func():
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))


func show_game_over(rounds_survived: int, hero_counters: Dictionary, souls_earned: int) -> void:
	souls_label.text = "+%d souls  (you have %d)    Best: %d rounds\nSpend souls at the Dark Altar in the main menu." % [
		souls_earned, Progress.souls, Progress.best_rounds]
	rounds_label.text = "You survived %d round%s" % [rounds_survived, "" if rounds_survived == 1 else "s"]
	var gear: Array[String] = []
	for counter in hero_counters:
		gear.append(HeroCounters.level_name(counter, hero_counters[counter]))
	gear_label.text = "The hero had learned: " + (", ".join(gear) if gear.size() > 0 else "nothing")
	show()


func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()
