class_name GroundCircle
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
		# Layered, see-through: a faint fill, a brighter band at the edge, a crisp rim,
		# a thin inner ring and small rune ticks. Units and the floor stay readable inside.
		var a := color.a
		draw_circle(Vector2.ZERO, radius, Color(color, a * 0.45), true, -1.0, true)
		draw_arc(Vector2.ZERO, radius * 0.9, 0, TAU, 64, Color(color, minf(a * 0.9, 0.6)), radius * 0.2, true)
		draw_arc(Vector2.ZERO, radius, 0, TAU, 72, Color(color.lightened(0.25), minf(a * 2.6, 0.95)), 2.5, true)
		draw_arc(Vector2.ZERO, radius * 0.72, 0, TAU, 56, Color(color, minf(a * 1.4, 0.6)), 1.2, true)
		for i in 12:
			var dir := Vector2.from_angle(TAU * i / 12.0)
			draw_line(dir * radius * 0.8, dir * radius * 0.93, Color(color.lightened(0.2), minf(a * 2.0, 0.8)), 2.0, true)
