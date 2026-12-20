// LAVA CRACKS in the floor (Effects.spawn_ground_cracks).
// The mesh is a set of jagged ribbons. UV.x goes across a ribbon (0..1),
// UV.y is how far from the impact (0 = centre, 1 = the tips).
//   reveal  0 -> 1 : the cracks race out from the centre
//   heat    1 -> 0 : white-hot -> orange -> deep red -> cold
//   scorch  true   : the wide dark burnt edge instead of the glowing core
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float reveal = 1.0;
uniform float heat = 1.0;
uniform float fade = 1.0;
uniform bool scorch = false;
uniform bool glow = false;      // wide soft orange halo around the lava
uniform float seed = 0.0;

float hash(float n) { return fract(sin(n) * 43758.5453); }
float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i + seed), hash(i + 1.0 + seed), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);        // 0 in the middle, 1 at the edge
	float along = UV.y;
	// The crack front: a soft edge that moves out with "reveal".
	float front = smoothstep(reveal, reveal - 0.06, along);
	// Thinner towards the tips.
	float taper = 1.0 - smoothstep(0.55, 1.0, along) * 0.6;
	if (glow) {
		float soft = 1.0 - smoothstep(0.0, 1.0 * taper, across);
		float h = clamp(heat, 0.0, 1.0);
		ALBEDO = mix(vec3(0.9, 0.12, 0.02), vec3(2.0, 0.6, 0.08), h);
		ALPHA = soft * soft * front * h * 0.45 * fade;
	} else if (scorch) {
		float edge = 1.0 - smoothstep(0.35 * taper, 1.0 * taper, across);
		ALBEDO = vec3(0.025, 0.012, 0.01);
		ALPHA = edge * front * 0.8 * fade;
	} else {
		float core = 1.0 - smoothstep(0.25 * taper, 0.7 * taper, across);
		// Lava pulses and flows outwards along the crack.
		float flow = noise1(along * 14.0 - TIME * 3.5) * 0.5 + noise1(along * 31.0 + TIME * 1.7) * 0.5;
		float h = clamp(heat * (0.75 + 0.45 * flow) - along * 0.25 * (1.0 - heat), 0.0, 1.0);
		vec3 cold = vec3(0.25, 0.02, 0.01);
		vec3 red = vec3(1.6, 0.18, 0.03);
		vec3 orange = vec3(2.6, 0.85, 0.12);
		vec3 white = vec3(3.0, 1.9, 0.7);
		vec3 col = mix(cold, red, smoothstep(0.0, 0.35, h));
		col = mix(col, orange, smoothstep(0.3, 0.7, h));
		col = mix(col, white, smoothstep(0.88, 1.0, h) * (1.0 - across) * (1.0 - across));
		ALBEDO = col;
		ALPHA = core * front * clamp(h * 1.6 + 0.15, 0.0, 1.0) * fade;
	}
}
