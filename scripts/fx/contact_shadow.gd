class_name ContactShadow
extends MeshInstance3D
## A soft dark spot on the floor right under a figure ("contact shadow"), so
## the boss and the hero look like they stand ON the floor instead of floating.
## It follows the figure and gets smaller and lighter when the model jumps.
## Added from code: ContactShadow.attach(unit). Its width = the unit's
## body_radius x "width_factor" (follows the boss when he grows).

## Darkness in the middle (0 - 1).
@export var strength: float = 0.62

static var _texture: GradientTexture2D

var _unit: Node3D
## Width compared to the unit's body radius.
var width_factor: float = 2.8
var _mat: StandardMaterial3D


static func attach(unit: Node3D, factor: float = 2.8) -> ContactShadow:
	var shadow := ContactShadow.new()
	shadow.name = "ContactShadow"
	shadow._unit = unit
	shadow.width_factor = factor
	unit.add_child(shadow)
	return shadow


func _ready() -> void:
	top_level = true
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	mesh = plane
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat.albedo_texture = _shadow_texture()
	_mat.albedo_color = Color(0, 0, 0, strength)
	_mat.disable_fog = true
	_mat.render_priority = 1
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _shadow_texture() -> GradientTexture2D:
	if _texture == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.add_point(0.35, Color(1, 1, 1, 0.8))
		gradient.add_point(0.7, Color(1, 1, 1, 0.25))
		gradient.set_color(gradient.get_point_count() - 1, Color(1, 1, 1, 0))
		_texture = GradientTexture2D.new()
		_texture.gradient = gradient
		_texture.fill = GradientTexture2D.FILL_RADIAL
		_texture.fill_from = Vector2(0.5, 0.5)
		_texture.fill_to = Vector2(1.0, 0.5)
		_texture.width = 64
		_texture.height = 64
	return _texture


func _process(_delta: float) -> void:
	if _unit == null or not is_instance_valid(_unit):
		queue_free()
		return
	visible = _unit.visible and not _unit.get("is_dead")
	# How high is the model off the floor (jumps, leaps)?
	var height := 0.0
	var model := _unit.get("model") as Node3D
	if model:
		height = maxf(model.global_position.y, 0.0)
	var lift := clampf(height / 3.0, 0.0, 0.7)
	global_position = Vector3(_unit.global_position.x, 0.035, _unit.global_position.z)
	global_rotation = Vector3.ZERO
	var radius: float = _unit.get("body_radius") if _unit.get("body_radius") != null else 0.5
	scale = Vector3.ONE * radius * width_factor * (1.0 - lift * 0.5)
	_mat.albedo_color.a = strength * (1.0 - lift)
