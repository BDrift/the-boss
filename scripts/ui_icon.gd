class_name UiIcon
extends Control
## Simple drawn icons for the menus (no image files needed).
## Set "icon" to one of the names below and "color" to its colour.
##   book, drum, drop, portal, crown, coin, shield, hammer, banner, flame,
##   chain, horns, cards, arrows, rune, divider, pips
## "emblem" = true draws a diamond frame behind it (for big card icons).
## "text" is written in the middle (used for roman numerals on shields).
## "pips": "level" of "max_level" small diamonds are filled.

@export var icon: String = "rune"
@export var color: Color = Color(0.96, 0.76, 0.42)
@export var emblem: bool = false
@export var text: String = ""
@export var level: int = 0
@export var max_level: int = 0
@export var dim: bool = false

var _c := Vector2.ZERO   # centre
var _r := 1.0            # half the icon size in pixels


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


## Changes the colour (e.g. on hover) and redraws.
func set_color(new_color: Color) -> void:
	color = new_color
	queue_redraw()


func _draw() -> void:
	_c = size / 2.0
	_r = minf(size.x, size.y) / 2.0
	var col := color.darkened(0.45) if dim else color
	match icon:
		"divider":
			_draw_divider(col)
			return
		"pips":
			_draw_pips(col)
			return
	if emblem:
		_draw_emblem(col)
		_r *= 0.5
	var fill := Color(col.darkened(0.7), 0.95)
	match icon:
		"book": _book(col, fill)
		"drum": _drum(col, fill)
		"drop": _drop(col, fill)
		"portal": _portal(col)
		"crown": _crown(col, fill)
		"coin": _coin(col)
		"shield": _shield(col, fill)
		"hammer": _hammer(col, fill)
		"banner": _banner(col, fill)
		"flame": _flame(col, fill)
		"chain": _chain(col)
		"horns": _horns(col, fill)
		"cards": _cards(col, fill)
		"arrows": _arrows(col)
		_: _rune(col, fill)
	if text != "":
		var font := UiStyle.title_font(900)
		var font_size := int(_r * 0.8)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, _c + Vector2(-w / 2.0, font_size * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col.lightened(0.3))


# ------------------------------------------------------------ helpers

## Point from icon space (-1..1) to pixels.
func _p(x: float, y: float) -> Vector2:
	return _c + Vector2(x, y) * _r


func _pts(coords: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		out.append(_p(coords[i], coords[i + 1]))
	return out


## Filled shape with a glowing outline.
func _shape(points: PackedVector2Array, line: Color, fill: Color) -> void:
	if fill.a > 0.0:
		draw_colored_polygon(points, fill)
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, Color(line, 0.25), _w() * 3.0, true)
	draw_polyline(closed, line, _w(), true)


func _line(a: Vector2, b: Vector2, col: Color) -> void:
	draw_line(a, b, Color(col, 0.25), _w() * 3.0, true)
	draw_line(a, b, col, _w(), true)


func _ring(center: Vector2, radius: float, col: Color, from: float = 0.0, to: float = TAU) -> void:
	draw_arc(center, radius, from, to, 48, Color(col, 0.25), _w() * 3.0, true)
	draw_arc(center, radius, from, to, 48, col, _w(), true)


func _w() -> float:
	return maxf(1.5, _r * 0.07)


# ------------------------------------------------------------ frames

func _draw_emblem(col: Color) -> void:
	# A diamond with a second, thinner diamond inside, and a soft glow.
	draw_circle(_c, _r * 0.78, Color(col, 0.06))
	var outer := _pts([0, -0.98, 0.98, 0, 0, 0.98, -0.98, 0])
	draw_colored_polygon(outer, Color(0.03, 0.02, 0.02, 0.9))
	var closed := outer.duplicate()
	closed.append(outer[0])
	draw_polyline(closed, Color(col, 0.35), 1.5, true)
	var inner := _pts([0, -0.86, 0.86, 0, 0, 0.86, -0.86, 0])
	inner.append(inner[0])
	draw_polyline(inner, Color(col, 0.75), 2.0, true)
	for d in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:
		draw_circle(_c + d * _r * 0.98, 3.0, col)


func _draw_divider(col: Color) -> void:
	var mid := size.y / 2.0
	var half := size.x / 2.0
	var steps := 24
	for i in steps:
		var t0 := float(i) / steps
		var t1 := float(i + 1) / steps
		var alpha := 1.0 - t0
		draw_line(Vector2(half + 10 + t0 * (half - 10), mid), Vector2(half + 10 + t1 * (half - 10), mid), Color(col, alpha * 0.8), 1.0)
		draw_line(Vector2(half - 10 - t0 * (half - 10), mid), Vector2(half - 10 - t1 * (half - 10), mid), Color(col, alpha * 0.8), 1.0)
	var d := 5.0
	draw_colored_polygon(PackedVector2Array([Vector2(half, mid - d), Vector2(half + d, mid), Vector2(half, mid + d), Vector2(half - d, mid)]), col)


func _draw_pips(col: Color) -> void:
	if max_level <= 0:
		return
	var d := minf(size.y * 0.42, 8.0)
	var gap := d * 3.2
	var start := size.x / 2.0 - gap * (max_level - 1) / 2.0
	for i in max_level:
		var p := Vector2(start + gap * i, size.y / 2.0)
		var diamond := PackedVector2Array([p + Vector2(0, -d), p + Vector2(d, 0), p + Vector2(0, d), p + Vector2(-d, 0)])
		if i < level:
			draw_circle(p, d * 1.4, Color(col, 0.18))
			draw_colored_polygon(diamond, col)
		else:
			diamond.append(diamond[0])
			draw_polyline(diamond, Color(col, 0.55), 1.5, true)


# ------------------------------------------------------------ icons

func _book(col: Color, fill: Color) -> void:
	_shape(_pts([0, -0.45, -0.75, -0.62, -0.75, 0.5, 0, 0.66]), col, fill)
	_shape(_pts([0, -0.45, 0.75, -0.62, 0.75, 0.5, 0, 0.66]), col, fill)
	for k in 3:
		var y := -0.3 + k * 0.25
		_line(_p(-0.6, y - 0.1), _p(-0.15, y), Color(col, 0.6))
		_line(_p(0.15, y), _p(0.6, y - 0.1), Color(col, 0.6))
	draw_circle(_p(0, -0.85), _r * 0.1, col)


func _drum(col: Color, fill: Color) -> void:
	_shape(_pts([-0.65, -0.3, 0.65, -0.3, 0.65, 0.55, -0.65, 0.55]), col, fill)
	var top := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		top.append(_p(cos(a) * 0.65, -0.3 + sin(a) * 0.18))
	_shape(top, col, fill.lightened(0.1))
	for x in [-0.4, 0.0, 0.4]:
		_line(_p(x - 0.2, -0.1), _p(x + 0.2, 0.5), Color(col, 0.7))
	_line(_p(-0.9, -0.95), _p(-0.2, -0.4), col)
	_line(_p(0.9, -0.95), _p(0.2, -0.4), col)


func _drop(col: Color, fill: Color) -> void:
	var points := PackedVector2Array([_p(0, -0.9)])
	for i in 21:
		var a := lerpf(-0.15 * PI, 1.15 * PI, i / 20.0)
		points.append(_p(cos(a) * 0.55, 0.25 + sin(a) * 0.55))
	_shape(points, col, Color(0.45, 0.04, 0.03, 0.95))
	draw_circle(_p(-0.2, 0.15), _r * 0.1, Color(1, 1, 1, 0.5))


func _portal(col: Color) -> void:
	for k in 4:
		var radius := _r * (0.85 - k * 0.2)
		var start := k * 0.9
		_ring(_c, radius, Color(col, 1.0 - k * 0.18), start, start + TAU * 0.78)
	draw_circle(_c, _r * 0.14, col)


func _crown(col: Color, fill: Color) -> void:
	_shape(_pts([-0.75, 0.45, -0.85, -0.45, -0.4, -0.05, 0, -0.7, 0.4, -0.05, 0.85, -0.45, 0.75, 0.45]), col, fill)
	_shape(_pts([-0.75, 0.45, 0.75, 0.45, 0.75, 0.65, -0.75, 0.65]), col, fill)
	for p in [Vector2(-0.85, -0.45), Vector2(0, -0.7), Vector2(0.85, -0.45)]:
		draw_circle(_p(p.x, p.y - 0.08), _r * 0.09, col)
	draw_circle(_p(0, 0.2), _r * 0.11, Color(0.9, 0.2, 0.15))


func _coin(col: Color) -> void:
	draw_circle(_c, _r * 0.85, Color(col, 0.2))
	draw_circle(_c, _r * 0.78, col.darkened(0.15))
	draw_circle(_c, _r * 0.58, col.darkened(0.35))
	draw_arc(_c, _r * 0.78, 0, TAU, 40, col.lightened(0.35), _w(), true)
	draw_arc(_c, _r * 0.58, 0, TAU, 40, col.lightened(0.15), maxf(1.0, _w() * 0.6), true)
	draw_circle(_p(-0.3, -0.35), _r * 0.12, Color(1, 1, 0.9, 0.6))


func _shield(col: Color, fill: Color) -> void:
	_shape(_pts([-0.7, -0.75, 0.7, -0.75, 0.7, 0.05, 0.35, 0.6, 0, 0.88, -0.35, 0.6, -0.7, 0.05]), col, fill)
	_shape(_pts([-0.52, -0.58, 0.52, -0.58, 0.52, 0.0, 0.25, 0.45, 0, 0.66, -0.25, 0.45, -0.52, 0.0]), Color(col, 0.5), Color(0, 0, 0, 0))


func _hammer(col: Color, fill: Color) -> void:
	_shape(_pts([-0.07, -0.35, 0.07, -0.35, 0.07, 0.9, -0.07, 0.9]), col, fill)
	_shape(_pts([-0.7, -0.8, 0.7, -0.8, 0.7, -0.3, -0.7, -0.3]), col, fill)
	_line(_p(-0.95, -0.55), _p(-0.8, -0.55), col)
	_line(_p(0.8, -0.55), _p(0.95, -0.55), col)


func _banner(col: Color, fill: Color) -> void:
	_line(_p(-0.6, -0.95), _p(-0.6, 0.95), col)
	_shape(_pts([-0.55, -0.8, 0.7, -0.8, 0.7, 0.55, 0.075, 0.2, -0.55, 0.55]), col, Color(0.4, 0.05, 0.04, 0.95))
	draw_circle(_p(0.075, -0.3), _r * 0.18, Color(col, 0.8))


func _flame(col: Color, fill: Color) -> void:
	var outer := _pts([0, -0.95, 0.35, -0.45, 0.6, -0.1, 0.62, 0.35, 0.4, 0.75, 0, 0.88, -0.4, 0.75, -0.62, 0.35, -0.5, -0.05, -0.3, 0.1, -0.25, -0.35])
	_shape(outer, col, Color(0.55, 0.12, 0.03, 0.95))
	var inner := _pts([0, -0.25, 0.25, 0.15, 0.3, 0.5, 0, 0.7, -0.3, 0.5, -0.2, 0.15])
	_shape(inner, col.lightened(0.3), Color(1.0, 0.7, 0.25, 0.9))


func _chain(col: Color) -> void:
	for k in 3:
		var center := _p(-0.55 + k * 0.55, -0.35 + k * 0.35)
		var points := PackedVector2Array()
		for i in 26:
			var a := TAU * i / 25.0
			var v := Vector2(cos(a) * 0.42, sin(a) * 0.24).rotated(0.56)
			points.append(center + v * _r)
		draw_polyline(points, Color(col, 0.25), _w() * 3.0, true)
		draw_polyline(points, col, _w() * 1.3, true)


func _horns(col: Color, fill: Color) -> void:
	_shape(_pts([-0.15, -0.2, -0.55, -0.45, -0.85, -0.95, -0.95, -0.4, -0.6, 0.0, -0.3, 0.1]), col, fill)
	_shape(_pts([0.15, -0.2, 0.55, -0.45, 0.85, -0.95, 0.95, -0.4, 0.6, 0.0, 0.3, 0.1]), col, fill)
	_shape(_pts([-0.45, -0.15, 0.45, -0.15, 0.5, 0.35, 0.25, 0.85, -0.25, 0.85, -0.5, 0.35]), col, fill)
	draw_circle(_p(-0.2, 0.25), _r * 0.11, Color(1, 0.35, 0.1))
	draw_circle(_p(0.2, 0.25), _r * 0.11, Color(1, 0.35, 0.1))


func _cards(col: Color, fill: Color) -> void:
	for k in 3:
		var angle := (k - 1) * 0.32
		var corners := [Vector2(-0.38, -0.6), Vector2(0.38, -0.6), Vector2(0.38, 0.6), Vector2(-0.38, 0.6)]
		var points := PackedVector2Array()
		for corner in corners:
			var v: Vector2 = (corner + Vector2(0, 0.25)).rotated(angle) - Vector2(0, 0.25)
			points.append(_p(v.x, v.y + 0.15))
		_shape(points, col, fill.lightened(0.05 * k))
	draw_circle(_p(0, 0.1), _r * 0.13, col)


func _arrows(col: Color) -> void:
	for k in 3:
		var x := -0.65 + k * 0.5
		var points := _pts([x, -0.55, x + 0.45, 0, x, 0.55])
		draw_polyline(points, Color(col, 0.25), _w() * 3.0, true)
		draw_polyline(points, Color(col, 0.45 + k * 0.27), _w() * 1.4, true)


func _rune(col: Color, fill: Color) -> void:
	_shape(_pts([0, -0.8, 0.6, 0, 0, 0.8, -0.6, 0]), col, fill)
	_line(_p(0, -0.5), _p(0, 0.5), col)
	_line(_p(-0.3, -0.1), _p(0.3, 0.1), col)
