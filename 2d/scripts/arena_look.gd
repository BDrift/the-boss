extends Node2D
## The LOOK of the arena, drawn in code (placeholder). Purely visual.
## Size, hero door and horde gates come from scripts/arena.gd.
## Replace with a TileMapLayer or a big painted background image later.

const TILE := 2.0  # meters per floor tile
const WALL := 1.6  # wall thickness in meters

var _time := 0.0


var _vignette: Texture2D
var _glow: Texture2D


func _ready() -> void:
	z_index = -10
	# Soft round textures made in code: a dark vignette, and a glow for the light sources.
	var vg := Gradient.new()
	vg.set_color(0, Color(0, 0, 0, 0.0))
	vg.set_color(1, Color(0, 0, 0, 0.55))
	vg.add_point(0.55, Color(0, 0, 0, 0.0))
	_vignette = _radial(vg)
	var gg := Gradient.new()
	gg.set_color(0, Color(1, 1, 1, 1))
	gg.set_color(1, Color(1, 1, 1, 0))
	gg.add_point(0.35, Color(1, 1, 1, 0.45))
	_glow = _radial(gg)
	var lights := _Lights.new()
	lights.look = self
	add_child(lights)


static func _radial(g: Gradient) -> Texture2D:
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 256
	t.height = 256
	return t


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var px := Arena.PX
	var half := Arena.half_size()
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
			# Soft floor: only a whisper of checker, so the figures and telegraphs pop.
			var shade := 0.145 + 0.006 * float((ix + iy) % 2) + 0.007 * float((ix * 7 + iy * 13) % 3)
			draw_rect(Rect2(pos, size), Color(shade, shade * 0.88, shade * 0.86))
			draw_rect(Rect2(pos, size), Color(0, 0, 0, 0.1), false, 1.0)
	# Darker toward the walls (draws the eye to the fight in the middle).
	draw_texture_rect(_vignette, Rect2(-half * 1.25, half * 2.5), false)
	# A summoning circle in the middle.
	draw_arc(Vector2.ZERO, 5.0 * px, 0, TAU, 96, Color(0.6, 0.1, 0.08, 0.5), 6.0, true)
	draw_arc(Vector2.ZERO, 4.4 * px, 0, TAU, 96, Color(0.6, 0.1, 0.08, 0.35), 3.0, true)
	for i in 5:
		var a := Vector2.from_angle(-PI / 2 + i * TAU / 5) * 4.4 * px
		var b := Vector2.from_angle(-PI / 2 + (i + 2) * TAU / 5) * 4.4 * px
		draw_line(a, b, Color(0.6, 0.1, 0.08, 0.35), 3.0, true)
	# Hero door (north wall).
	var door := Arena.hero_door()
	draw_rect(Rect2(door.x - 1.6 * px, -half.y - wall, 3.2 * px, wall), Color(0.85, 0.7, 0.35))
	draw_rect(Rect2(door.x - 1.3 * px, -half.y - wall, 2.6 * px, wall * 0.8), Color(0.35, 0.22, 0.1))
	# Horde gates (red glow).
	for gate in Arena.GATES:
		var g := Arena.to_px(gate)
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


## Warm light from the braziers, the gates and the hero door (added on top of the floor).
class _Lights extends Node2D:
	var look
	var _t: float = 0.0

	func _ready() -> void:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat
		z_index = 1  # Still under the units (they sit higher), above the floor.
		z_as_relative = true

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _light(pos: Vector2, radius_m: float, color: Color) -> void:
		var r := radius_m * Arena.PX
		draw_texture_rect(look._glow, Rect2(pos - Vector2(r, r), Vector2(r, r) * 2.0), false, color)

	func _draw() -> void:
		var px := Arena.PX
		var half := Arena.half_size()
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var c: Vector2 = corner * (half - Vector2(1.2, 1.2) * px)
			var f := 0.85 + 0.15 * sin(_t * 7.0 + c.x * 0.01) * sin(_t * 3.1 + c.y)
			_light(c, 7.5 * f, Color(1.0, 0.5, 0.15, 0.2))
		for gate in Arena.GATES:
			_light(Arena.to_px(gate), 4.5, Color(0.9, 0.15, 0.05, 0.16 + 0.03 * sin(_t * 2.5)))
		_light(Arena.hero_door(), 5.0, Color(0.9, 0.75, 0.4, 0.12))
		_light(Vector2.ZERO, 6.0, Color(0.6, 0.08, 0.05, 0.07 + 0.02 * sin(_t * 1.2)))
