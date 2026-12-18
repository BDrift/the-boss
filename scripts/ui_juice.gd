extends Node
## UI JUICE (autoload, available everywhere as "UiJuice").
## Makes EVERY button in the game feel alive, without any code in the menus:
##  - hover: the button grows a little and plays "ui_hover"
##  - press: it squashes down, then bounces back and plays "ui_click"
## It does this by watching every node that enters the game (node_added).
## To leave a button alone, give it the metadata "no_juice" (any value).
##
## It also has helpers the menus use:
##  - UiJuice.pop_in(panel)        a panel pops open (small -> big, fades in)
##  - UiJuice.deal_in(cards)       cards fly in one after another
##  - UiJuice.punch(control)       a quick "boing" (e.g. when you buy something)
##  - UiJuice.shake(control)       a quick "no!" shake (e.g. not enough mana)

## How much bigger a button gets when the mouse is over it (1.05 = 5 %).
@export var hover_scale: float = 1.05
## How much it squashes when pressed.
@export var press_scale: float = 0.93


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.has_meta("no_juice"):
		# Wait one frame so the button's own script has set it up.
		_juice_button.call_deferred(node)


func _juice_button(button: BaseButton) -> void:
	if not is_instance_valid(button) or button.has_meta("juiced"):
		return
	button.set_meta("juiced", true)
	_center_pivot(button)
	button.resized.connect(_center_pivot.bind(button))
	button.mouse_entered.connect(_on_hover.bind(button, true))
	button.mouse_exited.connect(_on_hover.bind(button, false))
	button.button_down.connect(_on_down.bind(button))
	button.button_up.connect(_on_up.bind(button))


func _center_pivot(control: Control) -> void:
	if is_instance_valid(control):
		control.pivot_offset = control.size / 2.0


func _on_hover(button: BaseButton, entered: bool) -> void:
	if button.disabled:
		return
	_tween_scale(button, Vector2.ONE * (hover_scale if entered else 1.0), 0.12)
	if entered:
		Effects.play_sound(self, "ui_hover", -10.0, 0.05)


func _on_down(button: BaseButton) -> void:
	_tween_scale(button, Vector2.ONE * press_scale, 0.05)


func _on_up(button: BaseButton) -> void:
	if not is_instance_valid(button):
		return
	var hovered := button.get_global_rect().has_point(button.get_global_mouse_position())
	var tween := _new_tween(button)
	tween.tween_property(button, "scale", Vector2.ONE * (hover_scale + 0.06), 0.07)
	tween.tween_property(button, "scale", Vector2.ONE * (hover_scale if hovered else 1.0), 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Effects.play_sound(self, "ui_click", -4.0, 0.05)


func _tween_scale(control: Control, goal: Vector2, time: float) -> void:
	if not is_instance_valid(control):
		return
	_new_tween(control).tween_property(control, "scale", goal, time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## One running tween per control (a new one stops the old one).
func _new_tween(control: Control) -> Tween:
	if control.has_meta("juice_tween"):
		var old: Tween = control.get_meta("juice_tween")
		if old and old.is_valid():
			old.kill()
	var tween := control.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	control.set_meta("juice_tween", tween)
	return tween


# ---------------------------------------------------------------- Helpers for menus

## A panel pops open: starts a bit small and see-through, overshoots, settles.
func pop_in(control: Control, delay: float = 0.0) -> void:
	_center_pivot(control)
	control.scale = Vector2(0.85, 0.85)
	control.modulate.a = 0.0
	var tween := _new_tween(control)
	tween.tween_interval(delay)
	tween.tween_property(control, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(control, "modulate:a", 1.0, 0.18)


## Cards fly up into place one after another (like being dealt).
## Works inside containers because it only changes scale, rotation and colour.
func deal_in(controls: Array, gap: float = 0.09) -> void:
	for i in controls.size():
		var card: Control = controls[i]
		_center_pivot(card)
		card.scale = Vector2(0.4, 0.4)
		card.rotation = deg_to_rad(randf_range(-10.0, 10.0))
		card.modulate.a = 0.0
		var tween := _new_tween(card)
		tween.tween_interval(0.05 + gap * i)
		tween.tween_callback(func(): Effects.play_sound(self, "card_deal", -6.0, 0.1))
		tween.tween_property(card, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(card, "rotation", 0.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(card, "modulate:a", 1.0, 0.15)


## A quick "boing" (bigger, then back).
func punch(control: Control, amount: float = 0.12) -> void:
	_center_pivot(control)
	var tween := _new_tween(control)
	tween.tween_property(control, "scale", Vector2.ONE * (1.0 + amount), 0.06)
	tween.tween_property(control, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## A quick sideways shake ("no!").
func shake(control: Control) -> void:
	var tween := control.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	for offset in [10.0, -8.0, 6.0, -4.0, 0.0]:
		tween.tween_property(control, "rotation", deg_to_rad(offset * 0.4), 0.04)
