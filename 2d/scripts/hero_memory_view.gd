class_name HeroMemoryView
extends Node2D
## What you can READ on the hero during the fight (a child of the hero, made in hero.gd):
##  - MARKS: small blood diamonds in a ring at his feet, one per mark the demons put on him.
##    At Hero.EXECUTE_AT marks the ring turns gold and pulses: REAP NOW for an Execution.
##  - MEMORY SIGILS: one coloured sigil above his head for every counter he remembers
##    (shield, holy sword, bow...). A sigil flashes when that counter does something,
##    so you see exactly what he learned from you.
##  - SCARS: red slashes for every scar line a Reap broke this round.

const LETTER := {"holy_sword": "S", "antidote": "A", "hammer": "H", "bow": "B", "shield": "D",
	"spear": "P", "lantern": "L", "fire_ward": "F"}

var _hero: Hero
var _t: float = 0.0
var _flash: Dictionary = {}
var _font: Font


func _ready() -> void:
	_hero = get_parent() as Hero
	z_index = 5
	_font = UiStyle.title_bold if UiStyle and UiStyle.title_bold else ThemeDB.fallback_font
	if _hero:
		_hero.counter_triggered.connect(func(c): _flash[c] = 1.0)


func _process(delta: float) -> void:
	_t += delta
	for c in _flash.keys():
		_flash[c] = maxf(_flash[c] - delta * 1.6, 0.0)
	visible = _hero != null and not _hero.is_dead
	queue_redraw()


func _draw() -> void:
	if _hero == null:
		return
	var px := Arena.PX
	_draw_marks(px)
	_draw_sigils(px)


func _draw_marks(px: float) -> void:
	var marks := _hero.mark_count()
	var ready := _hero.can_be_executed()
	var r := (_hero.body_radius + 0.55) * px
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	if marks > 0.05:
		var ring_color := Color(1.0, 0.75, 0.2, 0.55 + 0.35 * sin(_t * 10.0)) if ready else Color(0.62, 0.1, 0.14, 0.45)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, ring_color, 3.0 if ready else 2.0)
		if ready:
			draw_arc(Vector2.ZERO, r * (1.15 + 0.08 * sin(_t * 10.0)), 0.0, TAU, 48, Color(1.0, 0.8, 0.3, 0.3), 2.0)
	var whole := int(floor(marks))
	var slots := int(Hero.MAX_MARKS)
	for i in slots:
		var a := -PI / 2.0 + TAU * i / slots
		var p := Vector2.from_angle(a) * r
		var filled := i < whole
		var partial := i == whole and marks - whole > 0.05
		if not filled and not partial:
			continue
		var s := 7.0 if filled else 4.0
		var col := Color(1.0, 0.8, 0.3) if ready else Color(0.86, 0.16, 0.2)
		if partial:
			col.a = 0.5
		var d := PackedVector2Array([p + Vector2(0, -s), p + Vector2(s * 0.7, 0), p + Vector2(0, s), p + Vector2(-s * 0.7, 0)])
		draw_colored_polygon(d, col)
	draw_set_transform(Vector2.ZERO)


func _draw_sigils(px: float) -> void:
	var all := _hero.innate.duplicate()
	all.merge(_hero.counters, true)
	var scars := _hero.scars_taken()
	if all.is_empty() and scars == 0:
		return
	var height := 3.1 * px * _hero.scale.y
	var size := 13.0
	var gap := 32.0
	var n := all.size()
	var x0 := -(n - 1) * gap / 2.0
	var i := 0
	for counter in all:
		var c := Vector2(x0 + i * gap, -height)
		var color := UiStyle.counter_color(counter)
		var f: float = _flash.get(counter, 0.0)
		if f > 0.0:
			draw_circle(c, size * (1.4 + f), Color(color, 0.35 * f))
		draw_circle(c, size, Color(0.05, 0.04, 0.06, 0.88))
		draw_arc(c, size, 0.0, TAU, 28, color.lerp(Color.WHITE, f), 2.0 + 2.0 * f)
		var letter: String = LETTER.get(counter, "?")
		draw_string(_font, c + Vector2(-6, 6), letter, HORIZONTAL_ALIGNMENT_CENTER, 12, 16, color.lerp(Color.WHITE, f))
		# Level pips under the sigil.
		var level: int = maxi(int(all[counter]), 1)
		for k in level:
			draw_circle(c + Vector2((k - (level - 1) / 2.0) * 6.0, size + 5.0), 2.0, color)
		i += 1
	# Scars this round: red slashes next to the sigils.
	for k in scars:
		var sx := (n * gap) / 2.0 + 10.0 + k * 9.0 if n > 0 else (k - (scars - 1) / 2.0) * 9.0
		var base := Vector2(sx, -height)
		draw_line(base + Vector2(-4, -9), base + Vector2(4, 9), Color(0.85, 0.12, 0.15), 3.0)
