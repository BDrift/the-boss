extends Node3D
## Horror torch flicker: a restless flame that now and then gutters and
## almost dies before catching again. Put on a wall_torch prop by FpsLevel.

@export var base_energy: float = 2.4

var _light: OmniLight3D
var _time: float = 0.0
var _gutter: float = 0.0
var _gutter_timer: float = 0.0


func setup() -> void:
	_light = get_node_or_null("Light") as OmniLight3D
	_time = randf() * 20.0
	_gutter_timer = randf_range(3.0, 14.0)
	set_process(true)


func _process(delta: float) -> void:
	if _light == null:
		return
	_time += delta
	_gutter_timer -= delta
	if _gutter_timer <= 0.0:
		_gutter = 1.0
		_gutter_timer = randf_range(4.0, 16.0)
	_gutter = maxf(_gutter - delta * 2.2, 0.0)
	var flicker := sin(_time * 13.0) * 0.45 + sin(_time * 23.7) * 0.3 + sin(_time * 6.1) * 0.25
	flicker += randf_range(-0.15, 0.15)
	var dip := 1.0 - 0.75 * sin(_gutter * PI)
	_light.light_energy = base_energy * (1.0 + flicker * 0.22) * dip
