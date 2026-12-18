extends CanvasLayer
## SCENE TRANSITIONS (autoload "Transition"): a blood-ink wipe.
## Transition.go("res://scenes/main.tscn") floods the screen with dark red ink,
## changes the scene behind it, then the ink drains away.
## Transition.flash() does only the ink in-and-out (between rounds).

const DURATION := 0.55

var _rect: ColorRect
var _busy: bool = false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
// 0 = no ink, 1 = the screen is covered.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ink : source_color = vec4(0.32, 0.02, 0.04, 1.0);
uniform vec4 deep : source_color = vec4(0.047, 0.039, 0.055, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
	return v;
}
void fragment() {
	vec2 uv = UV;
	// The ink seeps in from the left edge, with ragged, dripping fingers.
	float n = fbm(uv * vec2(5.0, 9.0)) * 0.55 + fbm(uv * 22.0) * 0.12;
	float front = progress * 1.75 - 0.35;
	float edge = front - (uv.x * 0.9 + n * 0.6);
	float a = smoothstep(-0.02, 0.03, edge);
	float rim = smoothstep(0.0, 0.08, edge) * (1.0 - smoothstep(0.08, 0.35, edge));
	vec3 col = mix(deep.rgb, ink.rgb, 0.35 + rim * 0.9);
	COLOR = vec4(col, a);
}
"""
	mat.shader = shader
	_rect.material = mat
	add_child(_rect)
	_set_progress(0.0)


func _set_progress(p: float) -> void:
	(_rect.material as ShaderMaterial).set_shader_parameter("progress", p)
	_rect.visible = p > 0.0


## Wipe to another scene.
func go(scene_path: String) -> void:
	if _busy:
		return
	_busy = true
	await _cover()
	get_tree().paused = false
	get_tree().change_scene_to_file(scene_path)
	await get_tree().process_frame
	await get_tree().process_frame
	await _uncover()
	_busy = false


## Ink in, call "middle" (while the screen is covered), ink out.
func flash(middle: Callable = Callable()) -> void:
	if _busy:
		if middle.is_valid():
			middle.call()
		return
	_busy = true
	await _cover()
	if middle.is_valid():
		middle.call()
	await get_tree().process_frame
	await _uncover()
	_busy = false


func _cover() -> void:
	var tween := create_tween().set_ignore_time_scale(true)
	tween.tween_method(_set_progress, 0.0, 1.0, DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tween.finished


func _uncover() -> void:
	var tween := create_tween().set_ignore_time_scale(true)
	tween.tween_method(_set_progress, 1.0, 0.0, DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tween.finished


## Developer helper: saves a screenshot after "seconds" and quits (survives scene changes).
func debug_shot(path: String, seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
