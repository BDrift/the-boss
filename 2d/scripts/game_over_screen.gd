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
	menu_button.pressed.connect(func(): Transition.go("res://scenes/ui/main_menu.tscn"))
	# The new look (ui_style.gd): Cinzel titles, crimson main button.
	var title := get_node("Center/Panel/VBox/Title") as Label
	title.add_theme_font_override("font", UiStyle.title_bold)
	title.add_theme_color_override("font_color", UiStyle.BLOOD_BRIGHT)
	rounds_label.add_theme_font_override("font", UiStyle.title_bold)
	var cta := UiStyle.cta_button(restart_button.text, 300)
	for state in ["normal", "hover", "focus", "pressed", "disabled"]:
		restart_button.add_theme_stylebox_override(state, cta.get_theme_stylebox(state))
	cta.free()
	(get_node("Center/Panel") as PanelContainer).add_theme_stylebox_override("panel", UiStyle.panel_box())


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
	Transition.go("res://scenes/main.tscn")


## The run is won: the Chosen One is dead.
func show_victory(rounds: int, boss: Boss, souls_earned: int) -> void:
	var title := get_node("Center/Panel/VBox/Title") as Label
	var subtitle := get_node("Center/Panel/VBox/Subtitle") as Label
	title.text = "VICTORY!"
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	subtitle.text = "The Chosen One has fallen. The dungeon is yours."
	rounds_label.text = "You beat all %d heroes" % rounds
	var build: Array[String] = []
	for synergy in boss.synergies:
		build.append(synergy["title"])
	gear_label.text = "Your synergies: " + (", ".join(build) if build.size() > 0 else "none (a true generalist!)")
	souls_label.text = "+%d souls  (you have %d)    Wins: %d\nSpend souls at the Dark Altar in the main menu." % [
		souls_earned, Progress.souls, Progress.wins]
	restart_button.text = "Play again"
	show()
