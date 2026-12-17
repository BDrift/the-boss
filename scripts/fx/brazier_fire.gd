extends Node3D
## Makes a brazier fire flicker: the light changes strength and the flame
## meshes wobble. Purely visual.

@export var base_energy: float = 2.2

var _time: float = 0.0
@onready var _light: OmniLight3D = get_node_or_null("Light")
@onready var _flames: Node3D = get_node_or_null("Flames")


func _ready() -> void:
	_time = randf() * 10.0


func _process(delta: float) -> void:
	_time += delta
	var flicker := sin(_time * 11.0) * 0.5 + sin(_time * 17.3) * 0.3 + sin(_time * 5.1) * 0.2
	if _light:
		_light.light_energy = base_energy * (1.0 + flicker * 0.18)
	if _flames:
		_flames.scale = Vector3(1.0 + flicker * 0.06, 1.0 + flicker * 0.15, 1.0 + flicker * 0.06)
		_flames.rotation.y += delta * 1.5
