class_name UiWidgets
## Small drawn pieces shared by the menus (main menu, planning screen, the altar).
## Everything is drawn in code, so there are no image files to keep in sync.
## Colours come from ui_style.gd (autoload UiStyle).


## Rising embers for a menu background (a CanvasLayer or Control parent).
static func embers(area: Vector2, amount: int = 60) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(area.x * 0.55, 20)
	p.position = Vector2(area.x / 2.0, area.y + 30)
	p.direction = Vector2(0, -1)
	p.spread = 18.0
	p.gravity = Vector2(0, -6)
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 85.0
	p.angular_velocity_min = -40.0
	p.angular_velocity_max = 40.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 4.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.55, 0.2, 0.0))
	ramp.set_color(1, Color(0.8, 0.12, 0.08, 0.0))
	ramp.add_point(0.15, Color(1.0, 0.65, 0.25, 0.9))
	ramp.add_point(0.7, Color(0.9, 0.25, 0.1, 0.55))
	p.color_ramp = ramp
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = mat
	return p


## The big rune circle behind the altar (slowly turning).
class AltarEmblem extends Control:
	var color: Color = Color(0.62, 0.11, 0.14, 0.22)
	var _t: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) * 0.46
		var gold := Color(UiStyle.GOLD, color.a * 0.6)
		draw_arc(c, r, 0, TAU, 128, color, 2.0)
		draw_arc(c, r * 0.94, 0, TAU, 128, color, 1.0)
		draw_arc(c, r * 0.62, 0, TAU, 96, gold, 1.0)
		draw_arc(c, r * 0.3, 0, TAU, 64, color, 1.0)
		# A slowly turning seven-pointed star.
		var pts := PackedVector2Array()
		for i in 8:
			var a := _t * 0.04 + TAU * float(i * 3 % 7) / 7.0 - PI / 2.0
			pts.append(c + Vector2.from_angle(a) * r * 0.94)
		draw_polyline(pts, color, 1.0)
		# Runes (small marks) around the ring, turning the other way.
		for i in 36:
			var a := -_t * 0.03 + TAU * i / 36.0
			var p := c + Vector2.from_angle(a) * r * 0.97
			var q := c + Vector2.from_angle(a) * r * (0.97 - (0.05 if i % 3 == 0 else 0.025))
			draw_line(p, q, color, 2.0)
		for i in 7:
			var a := _t * 0.04 + TAU * i / 7.0 - PI / 2.0
			draw_circle(c + Vector2.from_angle(a) * r * 0.62, 4.0, gold)


## One remembered counter: a sigil with a letter, its level and its name.
class MemoryChip extends HBoxContainer:
	var counter: String = ""
	var level: int = 1
	var is_new: bool = false
	var show_name: bool = true

	func _ready() -> void:
		add_theme_constant_override("separation", 8)
		var info: Dictionary = HeroCounters.INFO.get(counter, {})
		var sigil := Sigil.new()
		sigil.counter = counter
		sigil.level = level
		sigil.glow = is_new
		sigil.custom_minimum_size = Vector2(34, 40)
		add_child(sigil)
		if show_name:
			var box := VBoxContainer.new()
			box.add_theme_constant_override("separation", -2)
			box.alignment = BoxContainer.ALIGNMENT_CENTER
			var name_label := UiStyle.title(String(info.get("name", counter)).to_upper(), 14, UiStyle.counter_color(counter), true)
			name_label.add_theme_constant_override("shadow_outline_size", 0)
			box.add_child(name_label)
			var lvl := UiStyle.body(("NEW  ·  " if is_new else "") + "Level %d" % level, 12, UiStyle.GOLD if is_new else UiStyle.MUTED, is_new)
			box.add_child(lvl)
			add_child(box)
		tooltip_text = "%s (level %d)\n%s" % [info.get("name", counter), level, Pronouns.fit(info.get("effect", ""))]
		mouse_filter = Control.MOUSE_FILTER_STOP


class Sigil extends Control:
	var counter: String = ""
	var level: int = 1
	var glow: bool = false
	var _t: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if glow:
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var color := UiStyle.counter_color(counter)
		var c := Vector2(size.x / 2.0, size.x / 2.0)
		var r := size.x / 2.0 - 2.0
		if glow:
			draw_circle(c, r + 3.0 + 2.0 * sin(_t * 4.0), Color(color, 0.25))
		draw_circle(c, r, Color(0.05, 0.04, 0.06, 0.95))
		draw_arc(c, r, 0, TAU, 32, color, 2.0)
		var letter: String = HeroMemoryView.LETTER.get(counter, "?")
		draw_string(UiStyle.title_bold, c + Vector2(-r, 6), letter, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 17, color)
		for k in level:
			draw_circle(Vector2(c.x + (k - (level - 1) / 2.0) * 7.0, size.y - 3.0), 2.2, color)


## A row of memory chips for the hero's counters (+ innate ones).
static func memory_strip(counters: Dictionary, newest: String = "", show_names: bool = true) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18 if show_names else 6)
	for counter in counters:
		var chip := MemoryChip.new()
		chip.counter = counter
		chip.level = maxi(int(counters[counter]), 1)
		chip.is_new = counter == newest
		chip.show_name = show_names
		row.add_child(chip)
	if counters.is_empty():
		var none := UiStyle.body(Pronouns.fit("He remembers nothing yet."), 15, UiStyle.MUTED)
		row.add_child(none)
	return row


## A drop of blood (the run currency) or a soul flame (the forever currency).
class CurrencyIcon extends Control:
	var soul: bool = false

	func _ready() -> void:
		custom_minimum_size = Vector2(18, 24)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Vector2(size.x / 2.0, size.y * 0.62)
		var color := UiStyle.SOUL if soul else UiStyle.BLOOD_BRIGHT
		var pts := PackedVector2Array([Vector2(c.x, 1.0)])
		for i in 13:
			var a := -0.25 * PI + 1.5 * PI * i / 12.0
			pts.append(c + Vector2(cos(a), sin(a)) * size.x * 0.45)
		draw_colored_polygon(pts, color)
		draw_circle(c + Vector2(-2.5, -1.5), 2.0, Color(1, 1, 1, 0.35))


## "icon + number" for blood or souls.
static func currency(amount: int, soul: bool = false, size: int = 24) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var icon := CurrencyIcon.new()
	icon.soul = soul
	row.add_child(icon)
	var label := UiStyle.number(str(amount), size, UiStyle.SOUL if soul else UiStyle.BONE_BRIGHT)
	label.name = "Amount"
	row.add_child(label)
	return row


## Damage per source as thin bars (biggest first).
class DamageBars extends VBoxContainer:
	var totals: Dictionary = {}
	var top_source: String = ""

	func _ready() -> void:
		add_theme_constant_override("separation", 7)
		var total := 0.0
		for s in totals:
			total += totals[s]
		var sources := totals.keys().filter(func(s): return totals[s] > 0.0)
		sources.sort_custom(func(a, b): return totals[a] > totals[b])
		for s in sources.slice(0, 6):
			var share: float = totals[s] / maxf(total, 1.0)
			var row := VBoxContainer.new()
			row.add_theme_constant_override("separation", 2)
			var head := HBoxContainer.new()
			var name_label := UiStyle.body(MinionData.display_name(s), 15, UiStyle.GOLD if s == top_source else UiStyle.BONE, s == top_source)
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			head.add_child(name_label)
			head.add_child(UiStyle.number("%d%%" % roundi(share * 100.0), 15, UiStyle.GOLD if s == top_source else UiStyle.MUTED))
			row.add_child(head)
			var bar := Bar.new()
			bar.value = share
			bar.color = UiStyle.GOLD if s == top_source else UiStyle.BLOOD
			bar.custom_minimum_size = Vector2(0, 6)
			row.add_child(bar)
			add_child(row)

	class Bar extends Control:
		var value: float = 0.0
		var color: Color = Color.WHITE
		var _shown: float = 0.0

		func _ready() -> void:
			var tween := create_tween()
			tween.tween_property(self, "_shown", value, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.3)

		func _process(_delta: float) -> void:
			queue_redraw()

		func _draw() -> void:
			draw_rect(Rect2(Vector2.ZERO, size), Color(UiStyle.IRON, 0.9))
			draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * _shown, size.y)), color)


## A small chalice (the blood shop's offerings).
class Chalice extends Control:
	var color: Color = Color.WHITE

	func _ready() -> void:
		custom_minimum_size = Vector2(34, 44)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var bone := UiStyle.BONE.darkened(0.15)
		# Cup
		var cup := PackedVector2Array([Vector2(w * 0.1, h * 0.12), Vector2(w * 0.9, h * 0.12), Vector2(w * 0.72, h * 0.5), Vector2(w * 0.28, h * 0.5)])
		draw_colored_polygon(cup, bone)
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.16, h * 0.16), Vector2(w * 0.84, h * 0.16), Vector2(w * 0.78, h * 0.26), Vector2(w * 0.22, h * 0.26)]), color)
		# Stem and foot
		draw_rect(Rect2(w * 0.45, h * 0.5, w * 0.1, h * 0.3), bone)
		draw_rect(Rect2(w * 0.25, h * 0.8, w * 0.5, h * 0.08), bone)
		# A drip
		draw_circle(Vector2(w * 0.3, h * 0.38), 2.0, color)
