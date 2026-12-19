extends Node3D
## Makes a torch or brazier fire flicker: the light changes strength in an
## uneven, living way (with short dips, like a draught), the light point
## wobbles a little, and the flame meshes wobble. Torches and braziers also
## get soft flames and embers drifting up (made from code). Purely visual.

@export var base_energy: float = 2.2
## How strong the flicker is (0 = steady light, 0.3 = wild).
@export var flicker_strength: float = 0.22
## How far the light point wobbles (m). Makes the light on the floor move.
@export var wobble: float = 0.04
## Add flames + embers from code. Leave on "auto": torches and braziers get
## them, other props (treasure, skull lamp) don't.
@export_enum("auto", "on", "off") var flame_particles: String = "auto"

var _time: float = 0.0
var _dip: float = 0.0
var _light_home: Vector3
@onready var _light: OmniLight3D = get_node_or_null("Light")
@onready var _flames: Node3D = get_node_or_null("Flames")


func _ready() -> void:
	_time = randf() * 10.0
	if _light:
		_light_home = _light.position
	var wants := flame_particles == "on"
	if flame_particles == "auto":
		var path := scene_file_path.to_lower()
		wants = _flames == null and ("torch" in path or "brazier" in path)
	if wants and _light:
		_add_fire(_light.position + Vector3(0, -0.12, 0))


func _process(delta: float) -> void:
	_time += delta
	# Three waves at odd speeds never repeat in a visible way.
	var flicker := sin(_time * 11.0) * 0.45 + sin(_time * 17.3 + 1.3) * 0.3 + sin(_time * 4.1) * 0.25
	# Now and then a short dip (a draught).
	if _dip <= 0.0 and randf() < delta * 0.25:
		_dip = 1.0
	_dip = maxf(_dip - delta * 3.0, 0.0)
	var energy := 1.0 + flicker * flicker_strength - _dip * 0.35
	if _light:
		_light.light_energy = base_energy * energy
		_light.position = _light_home + Vector3(sin(_time * 7.3), sin(_time * 5.1) * 0.5, cos(_time * 6.7)) * wobble
	if _flames:
		_flames.scale = Vector3(1.0 + flicker * 0.06, 1.0 + flicker * 0.15, 1.0 + flicker * 0.06)
		_flames.rotation.y += delta * 1.5


## Soft additive flames and a few embers drifting up.
func _add_fire(at: Vector3) -> void:
	var size := clampf(scale.y * 0.5, 0.25, 1.5)
	var flame := CPUParticles3D.new()
	flame.name = "FireParticles"
	flame.amount = 14
	flame.lifetime = 0.55
	flame.position = at
	flame.local_coords = false
	flame.direction = Vector3.UP
	flame.spread = 12.0
	flame.initial_velocity_min = 0.5 * size
	flame.initial_velocity_max = 1.1 * size
	flame.gravity = Vector3(0, 1.2, 0)
	flame.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flame.emission_sphere_radius = 0.06 * size
	flame.scale_amount_min = 0.7
	flame.scale_amount_max = 1.2
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.6))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1, 0.1))
	flame.scale_amount_curve = shrink
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.45, 0.9))
	ramp.add_point(0.4, Color(1.0, 0.45, 0.1, 0.7))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.6, 0.1, 0.02, 0.0))
	flame.color_ramp = ramp
	flame.mesh = _quad(0.32 * size, Effects.soft_circle_texture())
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flame)
	var embers := CPUParticles3D.new()
	embers.name = "Embers"
	embers.amount = 5
	embers.lifetime = 2.2
	embers.position = at + Vector3(0, 0.15, 0)
	embers.local_coords = false
	embers.direction = Vector3.UP
	embers.spread = 30.0
	embers.initial_velocity_min = 0.6
	embers.initial_velocity_max = 1.4
	embers.gravity = Vector3(0.15, 0.25, 0)
	embers.scale_amount_min = 0.5
	embers.scale_amount_max = 1.0
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.7, 0.3, 1.0))
	fade.set_color(1, Color(1.0, 0.3, 0.05, 0.0))
	embers.color_ramp = fade
	embers.mesh = _quad(0.05, Effects.soft_circle_texture())
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(embers)


static var _quads: Dictionary = {}


## One shared glowing quad per size (PERFORMANCE: torches share it).
static func _quad(size: float, texture: Texture2D) -> QuadMesh:
	var key := snappedf(size, 0.01)
	if _quads.has(key):
		return _quads[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = texture
	mat.albedo_color = Color(1.25, 0.95, 0.75)
	mat.disable_receive_shadows = true
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = mat
	_quads[key] = quad
	return quad
