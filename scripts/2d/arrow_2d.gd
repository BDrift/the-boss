class_name Arrow2D
extends Node2D
## The hero's bow arrow in 2D. Flies to its target and hurts it.

var target: Unit2D
var damage: float = 10.0
var speed: float = 22.0  # meters per second


static func shoot(parent: Node, from: Vector2, at: Unit2D, dmg: float) -> void:
	var arrow := Arrow2D.new()
	arrow.target = at
	arrow.damage = dmg
	arrow.z_index = 40
	parent.add_child(arrow)
	arrow.global_position = from


func _draw() -> void:
	draw_line(Vector2(-16, 0), Vector2(16, 0), Color(0.9, 0.75, 0.4), 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(20, 0), Vector2(12, -5), Vector2(12, 5)]), Color(0.85, 0.85, 0.9))


func _physics_process(delta: float) -> void:
	if not is_instance_valid(target) or target.is_dead:
		queue_free()
		return
	var goal := target.global_position + Vector2(0, -_target_height())
	var to_goal := goal - global_position
	var step := speed * Arena2D.PX * delta
	if to_goal.length() < step + 10.0:
		target.take_damage(damage, "hero")
		queue_free()
		return
	rotation = to_goal.angle()
	global_position += to_goal.normalized() * step


func _target_height() -> float:
	var lift := 0.0
	if target.model and target.model.get("lift") != null:
		lift = target.model.get("lift")
	return lift + 0.5 * Arena2D.PX
