class_name Atmosphere
extends Node3D
## Air in the dungeon: slow dust motes and a few glowing embers that float
## around the part of the arena the camera looks at. Purely visual.
## main.gd adds it. Change the numbers below to get more or less.

## How many dust motes and embers are in the air around the camera.
@export var dust_amount: int = 70
@export var ember_amount: int = 26
## Size of the box around the camera's view where they float (m).
@export var area := Vector3(26.0, 4.0, 18.0)

var _dust: CPUParticles3D
var _embers: CPUParticles3D


func _ready() -> void:
	top_level = true
	_dust = _make(dust_amount, 9.0, Color(0.95, 0.8, 0.65, 0.22), 0.07, 0.12)
	_embers = _make(ember_amount, 6.0, Color(1.0, 0.5, 0.15, 0.95), 0.06, 0.5)
	_embers.gravity = Vector3(0.05, 0.18, 0.0)
	var flicker := Gradient.new()
	flicker.set_color(0, Color(1, 1, 1, 0))
	flicker.add_point(0.15, Color(1.0, 0.85, 0.5, 1))
	flicker.add_point(0.55, Color(1.0, 0.5, 0.15, 0.8))
	flicker.set_color(flicker.get_point_count() - 1, Color(1, 0.2, 0.05, 0))
	_embers.color_ramp = flicker
	_embers.mesh = _quad(0.06, Color(2.4, 1.1, 0.35), true)


func _make(amount: int, life: float, color: Color, size: float, speed: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = area * 0.5
	p.position.y = area.y * 0.5 + 0.2
	p.direction = Vector3(1, 0.2, 0.3)
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	p.gravity = Vector3(0.02, 0.01, 0.0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.3, Color(1, 1, 1, 1))
	fade.add_point(0.7, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	p.mesh = _quad(size, color, false)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func _quad(size: float, color: Color, glow: bool) -> QuadMesh:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = Effects.soft_circle_texture()
	mat.albedo_color = color
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = mat
	return quad


func _process(_delta: float) -> void:
	# Follow the point on the floor the camera looks at.
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var forward := -camera.global_transform.basis.z
	if absf(forward.y) < 0.05:
		return
	var t := -camera.global_position.y / forward.y
	var ground := camera.global_position + forward * t
	global_position = Vector3(ground.x, 0.0, ground.z)
