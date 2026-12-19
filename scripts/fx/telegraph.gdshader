// Ground warning ("telegraph") for attacks: a see-through rune circle, fan or
// strip on the floor. Used by Effects.spawn_telegraph_circle/cone/line.
// - A thin GLOWING EDGE shows exactly where the attack reaches.
// - A bright TIMING RING grows from the attacker outwards. When it reaches
//   the edge, the blow lands.
// - Faint moving RUNES inside. The inside stays mostly see-through, so the
//   floor and the figures are always visible.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

// 0 = circle, 1 = cone (fan), 2 = line (strip).
uniform int shape = 0;
// Circle and cone: how far it reaches (m). Cone: half the opening angle (radians).
uniform float radius = 3.0;
uniform float half_angle = 0.8;
// Line: width (x) and length (y) in meters. The strip starts at the node.
uniform vec2 line_size = vec2(2.0, 6.0);
// Where the mesh centre is, seen from the attack's start point.
uniform vec2 origin_offset = vec2(0.0);
uniform vec4 color : source_color = vec4(1.0, 0.3, 0.1, 1.0);
// 0 -> 1 while the attack winds up (the timing ring).
uniform float progress = 0.0;
// 0 -> 1 -> 0 at the moment the blow lands.
uniform float flash = 0.0;
// Overall see-through-ness (fades in and out).
uniform float fade = 1.0;

varying vec2 local;

void vertex() {
	local = VERTEX.xz + origin_offset;
}

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.21);
}

void fragment() {
	vec2 p = local;
	float r = length(p);
	float ang = atan(p.x, p.y);
	// e = distance to the outline in meters (positive inside).
	// f = how far along the fill direction we are (0 at the attacker, 1 at the end).
	float e;
	float f;
	float size;
	if (shape == 0) {
		e = radius - r;
		f = r / radius;
		size = radius;
	} else if (shape == 1) {
		e = min(radius - r, (half_angle - abs(ang)) * max(r, 0.05));
		f = r / radius;
		size = radius;
	} else {
		e = min(line_size.x * 0.5 - abs(p.x), min(p.y, line_size.y - p.y));
		f = p.y / line_size.y;
		size = line_size.y;
	}
	if (e < -0.25) {
		discard;
	}
	float aa = max(fwidth(e), 0.002);
	float inside = smoothstep(-aa, aa, e);
	// Glowing edge: crisp line + soft glow just inside and a little halo outside.
	float edge_line = inside * (1.0 - smoothstep(0.0, 0.09, e));
	float edge_glow = inside * exp(-max(e, 0.0) * 4.5);
	float halo = (1.0 - inside) * exp(e * 16.0);

	// Filled part behind the timing ring: brighter close to the ring.
	float front = clamp(progress, 0.0, 1.0);
	float filled = inside * (1.0 - smoothstep(front - 0.004, front + 0.004, f));
	float fill_a = filled * mix(0.04, 0.17, clamp(f / max(front, 0.001), 0.0, 1.0));
	// The timing ring itself.
	float band_d = (f - front) * size;
	float band = inside * exp(-band_d * band_d * 22.0) * step(0.001, front);

	// Runes: a few rotating rings with marks (circle/cone) or chevrons that
	// run forward (line).
	float rune = 0.0;
	if (shape == 2) {
		float chevron = fract(p.y * 0.55 - abs(p.x) * 0.6 - TIME * 1.6);
		rune = smoothstep(0.08, 0.0, abs(chevron - 0.5) - 0.38);
		rune *= smoothstep(0.0, 0.35, e);
	} else {
		float ring1 = 1.0 - smoothstep(0.0, 0.035, abs(r - size * 0.72));
		float ring2 = 1.0 - smoothstep(0.0, 0.03, abs(r - size * 0.42));
		// Short glyph marks between the rings, turning slowly.
		float turn = ang + TIME * 0.35;
		float slots = 14.0 + floor(size * 3.0);
		float cell = floor(turn / 6.2832 * slots);
		float in_cell = fract(turn / 6.2832 * slots);
		float glyph_r = mix(size * 0.47, size * 0.67, hash(cell));
		float glyph = step(0.35, hash(cell + 7.0)) * (1.0 - smoothstep(0.0, 0.05, abs(r - glyph_r)))
				* step(0.15, in_cell) * step(in_cell, 0.75);
		float ticks = step(0.92, fract(turn / 6.2832 * slots)) * step(size * 0.74, r) * step(r, size * 0.9);
		rune = max(max(ring1, ring2 * 0.8), max(glyph, ticks * 0.8));
		if (shape == 1) {
			// The fan gets arcs that run outwards instead of glyphs.
			float arc = fract(r * 0.9 - TIME * 1.4);
			rune = max(ring1 * 0.7, smoothstep(0.06, 0.0, abs(arc - 0.5) - 0.42));
		}
		rune *= smoothstep(0.0, 0.25, e);
	}

	vec3 hot = mix(color.rgb, vec3(1.0, 0.95, 0.85), 0.35);
	vec3 col = color.rgb * 0.9;
	float a = inside * 0.05 + fill_a + rune * 0.16 * inside;
	col = mix(col, hot * 1.6, clamp(rune * 0.3 + band, 0.0, 1.0));
	// The edge glows (values above 1 bloom with the world's glow).
	col += color.rgb * edge_glow * 1.8 + hot * edge_line * 2.2;
	a += edge_line * 0.9 + edge_glow * 0.25 + band * 0.7 + halo * 0.35;
	// The moment it lands: a quick bright pulse (not a solid white sheet).
	col += hot * flash * 1.5 * inside;
	a += flash * 0.35 * inside;
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0) * fade * color.a;
}
