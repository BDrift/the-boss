class_name SlashArc
extends Node2D
## A quick bright arc for sword swings (made by Effects.spawn_slash).

var reach: float = 60.0
var half_angle: float = 1.2
var color: Color = Color.WHITE
var _t: float = 0.0
const LIFE := 0.16


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := _t / LIFE
	var points := PackedVector2Array()
	var steps := 14
	var outer := reach * (0.75 + 0.25 * k)
	var inner := outer * 0.55
	for i in steps + 1:
		var a := lerpf(-half_angle, half_angle, float(i) / steps)
		points.append(Vector2.from_angle(a) * outer)
	for i in range(steps, -1, -1):
		var a := lerpf(-half_angle, half_angle, float(i) / steps)
		points.append(Vector2.from_angle(a) * inner)
	draw_colored_polygon(points, Color(color, 0.6 * (1.0 - k)))
