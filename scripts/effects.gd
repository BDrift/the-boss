class_name Effects
## Very simple placeholder visual effects, made from code so they need no files.
## Replace these later with real particles if you want.


## A flat coloured disc on the ground that fades out. Used for the ground slam,
## the hero's spin attack, and so on.
static func spawn_ring(parent: Node, pos: Vector3, radius: float, color: Color, duration: float = 0.4) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.05
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.material_override = mat
	parent.add_child(ring)
	ring.global_position = pos + Vector3(0, 0.05, 0)
	var tween := ring.create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, duration)
	tween.tween_callback(ring.queue_free)


## A floating text (like "PARRY!" or a damage number) that rises and fades.
static func spawn_text(parent: Node, pos: Vector3, text: String, color: Color = Color.WHITE, size: int = 64) -> void:
	var label := Label3D.new()
	label.text = text
	label.modulate = color
	label.font_size = size
	label.outline_size = 12
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	parent.add_child(label)
	label.global_position = pos
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "global_position", pos + Vector3(0, 1.5, 0), 0.9)
	tween.tween_property(label, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tween.chain().tween_callback(label.queue_free)
