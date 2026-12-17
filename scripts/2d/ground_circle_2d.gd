class_name GroundCircle2D
extends Node2D
## A filled circle drawn in code (rings on the ground, fireballs, the landing marker).

@export var radius: float = 40.0
@export var color: Color = Color(1, 0.5, 0.1, 0.5)
## 0 = filled. Above 0 = only an outline this many pixels wide.
@export var outline_width: float = 0.0


func _draw() -> void:
	if outline_width > 0.0:
		draw_arc(Vector2.ZERO, radius, 0, TAU, 64, color, outline_width, true)
	else:
		draw_circle(Vector2.ZERO, radius, color, true, -1.0, true)
		draw_arc(Vector2.ZERO, radius, 0, TAU, 64, Color(color, minf(color.a * 2.0, 1.0)), 3.0, true)
