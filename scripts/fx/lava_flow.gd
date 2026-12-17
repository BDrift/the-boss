extends MeshInstance3D
## Slowly scrolls the lava texture so the lava around the arena seems to flow.

@export var speed: Vector2 = Vector2(0.004, 0.002)


func _process(delta: float) -> void:
	var mat := get_surface_override_material(0) as StandardMaterial3D
	if mat:
		mat.uv1_offset += Vector3(speed.x, speed.y, 0.0) * delta
