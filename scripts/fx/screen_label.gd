class_name ScreenLabel
extends Label
## Draws a Label3D as crisp SCREEN text instead (same text, colour, size and
## visibility, every frame). Why: the arena's depth fog also fogs 3D text, and
## a Label3D has no "ignore fog" switch. The Label3D stays in the scene (so all
## code that changes it keeps working) but is made fully transparent.
## Use: ScreenLabel.mirror(my_label3d)

const LAYER := 2
static var _layer: CanvasLayer

var source: Label3D
## Screen font size = the Label3D's font_size times this.
var size_factor: float = 0.5


static func mirror(label: Label3D, factor: float = 0.5) -> ScreenLabel:
	if label == null or not label.is_inside_tree():
		return null
	if _layer == null or not is_instance_valid(_layer):
		_layer = CanvasLayer.new()
		_layer.layer = LAYER
		_layer.name = "ScreenLabels"
		# Deferred: at game start the root is still busy adding the main scene.
		label.get_tree().root.add_child.call_deferred(_layer)
	var screen := ScreenLabel.new()
	screen.source = label
	screen.size_factor = factor
	screen.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	screen.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_theme_font_override("font", UiStyle.title_font(800))
	screen.add_theme_constant_override("outline_size", maxi(roundi(label.outline_size * factor), 4))
	screen.add_theme_color_override("font_outline_color", label.outline_modulate)
	_layer.add_child(screen)
	label.transparency = 1.0
	label.tree_exiting.connect(screen.queue_free)
	return screen


func _process(_delta: float) -> void:
	if source == null or not is_instance_valid(source):
		queue_free()
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or not source.is_visible_in_tree() or source.text == "" \
			or camera.is_position_behind(source.global_position):
		visible = false
		return
	visible = true
	text = source.text
	modulate = source.modulate
	add_theme_font_size_override("font_size", maxi(roundi(source.font_size * size_factor * source.scale.x), 8))
	size = get_minimum_size()
	pivot_offset = size / 2.0
	position = camera.unproject_position(source.global_position) - size / 2.0
