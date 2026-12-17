extends Node2D
## The LOOK of the 2D arena, drawn in code (placeholder). Purely visual.
## Same size, hero door and horde gates as the 3D arena (scripts/arena.gd).
## Replace with a TileMapLayer or a big painted background image later.

const TILE := 2.0  # meters per floor tile
const WALL := 1.6  # wall thickness in meters

var _time := 0.0


func _ready() -> void:
	z_index = -10


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var px := Arena2D.PX
	var half := Arena2D.half_size()
	var wall := WALL * px
	# Outside (dark void with lava glow).
	draw_rect(Rect2(-half - Vector2(wall, wall) * 6, (half + Vector2(wall, wall) * 6) * 2), Color(0.05, 0.01, 0.02))
	draw_rect(Rect2(-half - Vector2(wall, wall) * 2.2, (half + Vector2(wall, wall) * 2.2) * 2), Color(0.35 + 0.05 * sin(_time * 1.5), 0.08, 0.02))
	# Walls.
	draw_rect(Rect2(-half - Vector2(wall, wall), (half + Vector2(wall, wall)) * 2), Color(0.2, 0.16, 0.17))
	# Floor tiles (checker of two stone tones, with a little noise).
	var tile := TILE * px
	var nx := int(ceil(half.x * 2 / tile))
	var ny := int(ceil(half.y * 2 / tile))
	for ix in nx:
		for iy in ny:
			var pos := -half + Vector2(ix, iy) * tile
			var size := Vector2(minf(tile, half.x - pos.x), minf(tile, half.y - pos.y))
			var shade := 0.16 + 0.02 * float((ix + iy) % 2) + 0.015 * float((ix * 7 + iy * 13) % 3)
			draw_rect(Rect2(pos, size), Color(shade, shade * 0.86, shade * 0.82))
			draw_rect(Rect2(pos, size), Color(0, 0, 0, 0.25), false, 2.0)
	# A summoning circle in the middle.
	draw_arc(Vector2.ZERO, 5.0 * px, 0, TAU, 96, Color(0.6, 0.1, 0.08, 0.5), 6.0, true)
	draw_arc(Vector2.ZERO, 4.4 * px, 0, TAU, 96, Color(0.6, 0.1, 0.08, 0.35), 3.0, true)
	for i in 5:
		var a := Vector2.from_angle(-PI / 2 + i * TAU / 5) * 4.4 * px
		var b := Vector2.from_angle(-PI / 2 + (i + 2) * TAU / 5) * 4.4 * px
		draw_line(a, b, Color(0.6, 0.1, 0.08, 0.35), 3.0, true)
	# Hero door (north wall).
	var door := Arena2D.hero_door()
	draw_rect(Rect2(door.x - 1.6 * px, -half.y - wall, 3.2 * px, wall), Color(0.85, 0.7, 0.35))
	draw_rect(Rect2(door.x - 1.3 * px, -half.y - wall, 2.6 * px, wall * 0.8), Color(0.35, 0.22, 0.1))
	# Horde gates (red glow).
	for gate3 in Arena.GATES:
		var g := Arena2D.to_2d(gate3)
		var glow := Color(0.9, 0.2 + 0.05 * sin(_time * 3.0), 0.05, 0.9)
		if absf(g.x) > half.x - 2 * px:
			var x := -half.x - wall if g.x < 0 else half.x
			draw_rect(Rect2(x, g.y - 1.5 * px, wall, 3.0 * px), glow)
		else:
			draw_rect(Rect2(g.x - 1.5 * px, half.y, 3.0 * px, wall), glow)
	# Braziers in the corners.
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var c: Vector2 = corner * (half - Vector2(1.2, 1.2) * px)
		draw_circle(c, 0.55 * px, Color(0.25, 0.22, 0.22))
		var flicker := 0.3 * px + sin(_time * 9.0 + c.x) * 0.06 * px
		draw_circle(c + Vector2(0, -0.2 * px), flicker, Color(1, 0.55, 0.1, 0.9))
		draw_circle(c + Vector2(0, -0.25 * px), flicker * 0.5, Color(1, 0.9, 0.5))
