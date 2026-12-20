class_name FamilyIcon
## The ICON of a card family (tag), drawn in code so no image files are needed.
## FamilyIcon.draw(canvas, center, size, family, color) draws it on any Control/Node2D
## inside its _draw(). "size" is roughly the icon's radius in pixels.
##   boss    horned crown       swarm   three imp wings     poison  drop
##   brute   cracked boulder    flyer   feathered wing      beast   claw marks
##   fire    flame              horde   three spears        mana    crystal
##   spell   rune star


static func draw(ci: CanvasItem, c: Vector2, s: float, family: String, color: Color) -> void:
	var dark := Color(0.04, 0.03, 0.05, 0.9)
	match family:
		"boss":
			# Crown band with three points, and two curved horns.
			var crown := PackedVector2Array([
				c + Vector2(-0.6, 0.55) * s, c + Vector2(-0.6, -0.15) * s, c + Vector2(-0.3, 0.2) * s,
				c + Vector2(0.0, -0.45) * s, c + Vector2(0.3, 0.2) * s, c + Vector2(0.6, -0.15) * s,
				c + Vector2(0.6, 0.55) * s])
			ci.draw_colored_polygon(crown, color)
			for side in [-1.0, 1.0]:
				var pts := PackedVector2Array()
				for i in 7:
					var t := i / 6.0
					pts.append(c + Vector2(side * (0.55 + 0.45 * sin(t * PI * 0.6)), 0.1 - 0.85 * t) * s)
				ci.draw_polyline(pts, color, maxf(s * 0.13, 1.5), true)
			ci.draw_circle(c + Vector2(0, 0.3) * s, s * 0.1, dark)
		"swarm":
			# Three small bat-like imp wings.
			for o in [Vector2(-0.5, 0.32), Vector2(0.5, 0.32), Vector2(0.0, -0.36)]:
				var p: Vector2 = c + o * s
				var w := s * 0.56
				var wing := PackedVector2Array([
					p + Vector2(0, -0.15) * w, p + Vector2(0.55, -0.55) * w, p + Vector2(1.0, -0.1) * w,
					p + Vector2(0.65, 0.05) * w, p + Vector2(0.4, 0.35) * w, p + Vector2(0, 0.15) * w,
					p + Vector2(-0.4, 0.35) * w, p + Vector2(-0.65, 0.05) * w, p + Vector2(-1.0, -0.1) * w,
					p + Vector2(-0.55, -0.55) * w])
				ci.draw_colored_polygon(wing, color)
		"poison":
			# A drop with a highlight.
			ci.draw_circle(c + Vector2(0, 0.25) * s, s * 0.5, color)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -0.8) * s, c + Vector2(0.44, 0.02) * s, c + Vector2(-0.44, 0.02) * s]), color)
			ci.draw_circle(c + Vector2(-0.18, 0.18) * s, s * 0.12, Color(1, 1, 1, 0.45))
		"brute":
			# A heavy cracked boulder.
			var rock := PackedVector2Array([
				c + Vector2(-0.7, 0.45) * s, c + Vector2(-0.75, -0.1) * s, c + Vector2(-0.4, -0.6) * s,
				c + Vector2(0.25, -0.65) * s, c + Vector2(0.72, -0.2) * s, c + Vector2(0.7, 0.45) * s])
			ci.draw_colored_polygon(rock, color)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-0.1, -0.62) * s, c + Vector2(0.05, -0.15) * s,
				c + Vector2(-0.15, 0.1) * s, c + Vector2(0.1, 0.45) * s]), dark, maxf(s * 0.1, 1.5))
		"flyer":
			# A wing: four feathers fanning out.
			for i in 4:
				var a := deg_to_rad(-150.0 + i * 28.0)
				var base := c + Vector2(0.45, 0.45) * s
				var tip := base + Vector2.from_angle(a) * s * (1.25 - i * 0.12)
				var side := Vector2.from_angle(a + PI / 2.0) * s * 0.13
				ci.draw_colored_polygon(PackedVector2Array([base + side, tip, base - side]), color)
		"beast":
			# Three claw slashes.
			for i in 3:
				var off := (i - 1) * 0.38
				var pts := PackedVector2Array()
				for k in 6:
					var t := k / 5.0
					pts.append(c + Vector2(off - 0.35 + 0.7 * t, -0.7 + 1.4 * t + 0.12 * sin(t * PI)) * s)
				ci.draw_polyline(pts, color, maxf(s * 0.16 * (1.0 - absf(off) * 0.4), 1.5), true)
		"fire":
			# A flame with a darker core.
			var outer := PackedVector2Array([
				c + Vector2(0, -0.85) * s, c + Vector2(0.3, -0.35) * s, c + Vector2(0.55, -0.45) * s,
				c + Vector2(0.6, 0.2) * s, c + Vector2(0.35, 0.6) * s, c + Vector2(-0.35, 0.6) * s,
				c + Vector2(-0.6, 0.2) * s, c + Vector2(-0.45, -0.25) * s, c + Vector2(-0.25, -0.1) * s])
			ci.draw_colored_polygon(outer, color)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -0.15) * s, c + Vector2(0.25, 0.3) * s,
				c + Vector2(0, 0.55) * s, c + Vector2(-0.25, 0.3) * s]), dark)
		"horde":
			# Three spears.
			for i in 3:
				var x := (i - 1) * 0.45
				var y := -0.2 if i == 1 else 0.0
				ci.draw_line(c + Vector2(x, 0.75) * s, c + Vector2(x, y - 0.3) * s, color, maxf(s * 0.11, 1.5))
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(x, y - 0.8) * s, c + Vector2(x + 0.15, y - 0.3) * s,
					c + Vector2(x - 0.15, y - 0.3) * s]), color)
		"mana":
			# A faceted crystal.
			var gem := PackedVector2Array([c + Vector2(0, -0.85) * s, c + Vector2(0.5, -0.2) * s,
				c + Vector2(0, 0.85) * s, c + Vector2(-0.5, -0.2) * s])
			ci.draw_colored_polygon(gem, color)
			ci.draw_line(c + Vector2(-0.5, -0.2) * s, c + Vector2(0.5, -0.2) * s, dark, 1.5)
			ci.draw_line(c + Vector2(0, -0.85) * s, c + Vector2(0, 0.85) * s, Color(dark, 0.5), 1.0)
		"spell":
			# A five-pointed rune star.
			var pts := PackedVector2Array()
			for i in 6:
				pts.append(c + Vector2.from_angle(-PI / 2.0 + i * TAU * 2.0 / 5.0) * s * 0.8)
			ci.draw_polyline(pts, color, maxf(s * 0.11, 1.5), true)
			ci.draw_arc(c, s * 0.85, 0, TAU, 32, Color(color, 0.6), 1.0)
		_:
			ci.draw_circle(c, s * 0.3, color)
