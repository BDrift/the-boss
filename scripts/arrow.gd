class_name Arrow
extends Node3D
## A simple arrow shot by the hero's bow. Flies to its target and hurts it.
## Made in code (a thin box) so it needs no scene file.

var target: Unit
var damage: float = 10.0
var speed: float = 22.0


static func shoot(parent: Node, from: Vector3, at: Unit, dmg: float) -> void:
	var arrow := Arrow.new()
	arrow.target = at
	arrow.damage = dmg
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.06, 0.06, 0.7)
	mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.75, 0.4)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material_override = mat
	arrow.add_child(mesh)
	parent.add_child(arrow)
	arrow.global_position = from


func _physics_process(delta: float) -> void:
	if not is_instance_valid(target) or target.is_dead:
		queue_free()
		return
	var goal := target.global_position + Vector3(0, _target_height(), 0)
	var to_goal := goal - global_position
	if to_goal.length() < speed * delta + 0.2:
		target.take_damage(damage, "hero")
		queue_free()
		return
	look_at(goal)
	global_position += to_goal.normalized() * speed * delta


func _target_height() -> float:
	if target.model:
		return target.model.position.y + 0.5
	return 0.5
