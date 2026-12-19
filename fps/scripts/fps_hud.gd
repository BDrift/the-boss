class_name FpsHud
extends CanvasLayer
## Minimal HUD: crosshair (opens with spread, hit marker on hits), small
## health and shell readouts in the corners, a dark vignette that turns red
## when hurt, film grain, damage direction markers, wave messages, pause and
## the game over screen (R / click = instant restart).

var player: FpsPlayer
var game: Node

var _cross: Control
var _health_label: Label
var _health_bar: ColorRect
var _health_back: ColorRect
var _stamina_bar: ColorRect
var _ammo_label: Label
var _shells_row: Control
var _wave_label: Label
var _info_label: Label
var _toast_label: Label
var _center_label: Label
var _sub_label: Label
var _hint_label: Label
var _vignette: ColorRect
var _vig_mat: ShaderMaterial
var _overlay: ColorRect
var _pause_panel: Control
var _pause_title: Label
var _pause_sub: Label
var _dmg_markers: Array = []    # [angle_world, life]
var _hit_marker := 0.0
var _hit_kill := false
var _damage_flash := 0.0
var _center_time := 0.0
var _toast_time := 0.0
var _hint_time := 9.0
var _game_over := false

const VIGNETTE_SHADER := """
shader_type canvas_item;
uniform float damage = 0.0;
uniform float low_health = 0.0;
uniform float darkness = 0.6;
uniform float grain = 0.05;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = UV - 0.5;
	float d = length(uv * vec2(1.5, 1.0));
	float v = smoothstep(0.32, 0.95, d);
	float pulse = 0.75 + 0.25 * sin(TIME * 6.0);
	float red = clamp(damage + low_health * pulse * 0.7, 0.0, 1.0);
	vec3 col = mix(vec3(0.0), vec3(0.4, 0.0, 0.0), red);
	float a = v * darkness + v * red * 0.9 + damage * 0.12;
	float n = hash(UV * 931.0 + fract(TIME * 7.13)) - 0.5;
	col += n * grain * 3.0;
	a = max(a, abs(n) * grain);
	COLOR = vec4(col, clamp(a, 0.0, 0.95));
}
"""


func _ready() -> void:
	add_to_group("fps_hud")
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = VIGNETTE_SHADER
	_vig_mat = ShaderMaterial.new()
	_vig_mat.shader = sh
	_vignette.material = _vig_mat
	root.add_child(_vignette)

	_cross = Control.new()
	_cross.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(_draw_cross)
	root.add_child(_cross)

	# Bottom left: health
	_health_label = _label(root, 30, Color(0.85, 0.8, 0.75, 0.85))
	_health_label.position = Vector2(40, -96)
	_health_back = ColorRect.new()
	_health_back.color = Color(0, 0, 0, 0.45)
	_health_back.position = Vector2(40, -50)
	_health_back.size = Vector2(220, 6)
	root.add_child(_health_back)
	_health_bar = ColorRect.new()
	_health_bar.color = Color(0.7, 0.08, 0.05, 0.9)
	_health_bar.position = Vector2(40, -50)
	_health_bar.size = Vector2(220, 6)
	root.add_child(_health_bar)
	_stamina_bar = ColorRect.new()
	_stamina_bar.color = Color(0.8, 0.8, 0.75, 0.5)
	_stamina_bar.position = Vector2(40, -40)
	_stamina_bar.size = Vector2(220, 2)
	root.add_child(_stamina_bar)

	# Bottom right: shells
	_ammo_label = _label(root, 30, Color(0.9, 0.8, 0.6, 0.85))
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ammo_label.position = Vector2(-260, -96)
	_ammo_label.size = Vector2(220, 40)
	_shells_row = Control.new()
	_shells_row.position = Vector2(-260, -56)
	_shells_row.size = Vector2(220, 24)
	_shells_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shells_row.draw.connect(_draw_shells)
	root.add_child(_shells_row)

	# Top left: wave + kills
	_wave_label = _label(root, 20, Color(0.75, 0.25, 0.2, 0.85))
	_wave_label.position = Vector2(40, 30)
	_info_label = _label(root, 16, Color(0.7, 0.68, 0.65, 0.7))
	_info_label.position = Vector2(40, 58)

	# Centre messages
	_center_label = _label(root, 54, Color(0.8, 0.1, 0.05, 1.0))
	_center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_label.position = Vector2(-400, 170)
	_center_label.size = Vector2(800, 70)
	_sub_label = _label(root, 20, Color(0.8, 0.75, 0.7, 1.0))
	_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_label.position = Vector2(-400, 240)
	_sub_label.size = Vector2(800, 30)
	_toast_label = _label(root, 18, Color(0.85, 0.85, 0.7, 1.0))
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.position = Vector2(-200, 60)
	_toast_label.size = Vector2(400, 30)
	_hint_label = _label(root, 16, Color(0.75, 0.72, 0.68, 0.8))
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.position = Vector2(-450, -150)
	_hint_label.size = Vector2(900, 30)
	_hint_label.text = "WASD move   Shift sprint   Space jump   LMB fire   RMB both barrels   R reload   F flashlight   Esc pause"

	# Full-screen overlay for death / pause
	_overlay = ColorRect.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.color = Color(0, 0, 0, 0)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_overlay)
	_pause_panel = Control.new()
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_panel.visible = false
	root.add_child(_pause_panel)
	_pause_title = _label(_pause_panel, 48, Color(0.8, 0.75, 0.7))
	_pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_title.position = Vector2(-300, -80)
	_pause_title.size = Vector2(600, 60)
	_pause_title.text = "PAUSED"
	_pause_sub = _label(_pause_panel, 20, Color(0.7, 0.68, 0.65))
	_pause_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_sub.position = Vector2(-300, -10)
	_pause_sub.size = Vector2(600, 60)
	_pause_sub.text = "Esc  resume\nR  restart\nQ  quit"
	# Overlay must be above everything else
	root.move_child(_center_label, root.get_child_count() - 1)
	root.move_child(_sub_label, root.get_child_count() - 1)


func _label(parent: Control, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func bind(p: FpsPlayer, g: Node) -> void:
	player = p
	game = g
	player.damaged.connect(_on_damaged)
	player.hit_confirmed.connect(_on_hit)
	player.died.connect(_on_died)


func _process(delta: float) -> void:
	if player == null:
		return
	_layout()
	_damage_flash = maxf(_damage_flash - delta * 1.6, 0.0)
	_hit_marker = maxf(_hit_marker - delta * 4.0, 0.0)
	var lowh := clampf(1.0 - player.health / (player.max_health * 0.4), 0.0, 1.0)
	_vig_mat.set_shader_parameter("damage", _damage_flash)
	_vig_mat.set_shader_parameter("low_health", lowh if not player.is_dead else 0.0)
	_health_label.text = "%d" % ceili(player.health)
	_health_bar.size.x = 220.0 * player.health / player.max_health
	_stamina_bar.size.x = 220.0 * player.stamina / player.max_stamina
	_stamina_bar.visible = player.stamina < player.max_stamina - 0.5
	_ammo_label.text = ("RELOADING  " if player.is_reloading else "") + "%d / %d" % [player.mag, player.reserve]
	if player.mag == 0 and player.reserve == 0:
		_ammo_label.add_theme_color_override("font_color", Color(0.9, 0.2, 0.1, 0.9))
	else:
		_ammo_label.add_theme_color_override("font_color", Color(0.9, 0.8, 0.6, 0.85))
	if game:
		_wave_label.text = "WAVE %d" % game.get("wave")
		_info_label.text = "%d demons left    %d kills" % [game.call("demons_left"), player.kills]
	# Timed texts
	_center_time = maxf(_center_time - delta, 0.0)
	if not _game_over:
		var a := clampf(_center_time, 0.0, 1.0)
		_center_label.modulate.a = a
		_sub_label.modulate.a = a
	_toast_time = maxf(_toast_time - delta, 0.0)
	_toast_label.modulate.a = clampf(_toast_time, 0.0, 1.0)
	_hint_time = maxf(_hint_time - delta, 0.0)
	_hint_label.modulate.a = clampf(_hint_time / 2.0, 0.0, 1.0)
	for m in _dmg_markers:
		m[1] -= delta
	_dmg_markers = _dmg_markers.filter(func(m: Array) -> bool: return m[1] > 0.0)
	_cross.queue_redraw()
	_shells_row.queue_redraw()
	if _game_over:
		_overlay.color.a = minf(_overlay.color.a + delta * 0.6, 0.75)


func _unhandled_input(event: InputEvent) -> void:
	if _game_over:
		if (event is InputEventKey and event.pressed and event.physical_keycode == KEY_R) \
				or (event is InputEventMouseButton and event.pressed and _overlay.color.a > 0.4):
			_restart()
		return
	if event.is_action_pressed("fps_pause"):
		_set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()
	elif get_tree().paused and event is InputEventKey and event.pressed:
		if event.physical_keycode == KEY_R:
			_restart()
		elif event.physical_keycode == KEY_Q:
			get_tree().paused = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_tree().quit()


func _set_paused(p: bool) -> void:
	get_tree().paused = p
	_pause_panel.visible = p
	_overlay.color.a = 0.55 if p else 0.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if p else Input.MOUSE_MODE_CAPTURED


func _restart() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().reload_current_scene()


func show_message(title: String, sub: String = "", seconds: float = 3.0) -> void:
	_center_label.text = title
	_sub_label.text = sub
	_center_time = seconds


func toast(text: String) -> void:
	_toast_label.text = text
	_toast_time = 1.6


func _on_damaged(amount: float, from_pos: Vector3) -> void:
	_damage_flash = clampf(_damage_flash + amount / 30.0, 0.0, 1.0)
	var to := from_pos - player.global_position
	_dmg_markers.append([atan2(to.x, to.z), 1.2])


func _on_hit(killed: bool) -> void:
	_hit_marker = 1.0
	_hit_kill = killed


func _on_died() -> void:
	_game_over = true
	_center_label.modulate.a = 1.0
	_sub_label.modulate.a = 1.0
	_center_label.text = "YOU DIED"
	_center_label.add_theme_color_override("font_color", Color(0.75, 0.05, 0.02, 1.0))
	var w: int = game.get("wave") if game else 0
	_sub_label.text = "Wave %d    %d demons slain\n\nPress R or click to rise again" % [w, player.kills]
	_sub_label.size.y = 120
	_sub_label.add_theme_color_override("font_color", Color(0.8, 0.75, 0.7, 1.0))
	_hint_label.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _draw_cross() -> void:
	if player == null or player.is_dead:
		return
	var c := _cross.size * 0.5
	var gap := 6.0 + player.crosshair_spread * 26.0
	var col := Color(0.9, 0.88, 0.85, 0.7)
	if player.is_reloading:
		col.a = 0.3
	var l := 7.0
	_cross.draw_line(c + Vector2(gap, 0), c + Vector2(gap + l, 0), col, 2.0)
	_cross.draw_line(c - Vector2(gap, 0), c - Vector2(gap + l, 0), col, 2.0)
	_cross.draw_line(c + Vector2(0, gap), c + Vector2(0, gap + l), col, 2.0)
	_cross.draw_line(c - Vector2(0, gap), c - Vector2(0, gap + l), col, 2.0)
	_cross.draw_circle(c, 1.5, col)
	if _hit_marker > 0.0:
		var hc := Color(1.0, 0.2, 0.1, _hit_marker) if _hit_kill else Color(1, 1, 1, _hit_marker)
		var s := 10.0 + (1.0 - _hit_marker) * 4.0
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			_cross.draw_line(c + d * s * 0.5, c + d * s * 1.2, hc, 2.5)
	# Damage direction: red arcs around the centre pointing at the attacker.
	var yaw := player.global_rotation.y
	for m in _dmg_markers:
		var rel: float = m[0] - yaw
		# Screen angle: 0 = up (in front of you)
		var screen_ang := -rel + PI
		var a: float = clampf(m[1], 0.0, 1.0)
		var center_ang := screen_ang - PI * 0.5
		_cross.draw_arc(c, 120.0, center_ang - 0.35, center_ang + 0.35, 16, Color(0.85, 0.05, 0.02, a * 0.8), 6.0)


func _draw_shells() -> void:
	if player == null:
		return
	var w := 14.0
	var gap := 6.0
	var total := player.magazine_size
	var x0 := _shells_row.size.x - total * (w + gap)
	for i in total:
		var x := x0 + i * (w + gap)
		var loaded := i < player.mag
		var body := Color(0.65, 0.07, 0.04, 0.9) if loaded else Color(0.3, 0.3, 0.3, 0.25)
		var cap := Color(0.85, 0.65, 0.3, 0.9) if loaded else Color(0.3, 0.3, 0.3, 0.25)
		_shells_row.draw_rect(Rect2(x, 0, w, 17), body)
		_shells_row.draw_rect(Rect2(x, 17, w, 6), cap)


## Places everything from the window size every frame (works for any resolution).
func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	_health_label.position = Vector2(40, vs.y - 96)
	_health_back.position = Vector2(40, vs.y - 50)
	_health_bar.position = Vector2(40, vs.y - 50)
	_stamina_bar.position = Vector2(40, vs.y - 40)
	_ammo_label.position = Vector2(vs.x - 340, vs.y - 96)
	_ammo_label.size = Vector2(300, 40)
	_shells_row.position = Vector2(vs.x - 300, vs.y - 56)
	_shells_row.size = Vector2(260, 24)
	_center_label.position = Vector2(0, vs.y * 0.22)
	_center_label.size = Vector2(vs.x, 70)
	_sub_label.position = Vector2(0, vs.y * 0.22 + 72)
	_sub_label.size.x = vs.x
	_toast_label.position = Vector2(0, vs.y * 0.5 + 60)
	_toast_label.size = Vector2(vs.x, 30)
	_hint_label.position = Vector2(0, vs.y - 150)
	_hint_label.size = Vector2(vs.x, 30)
	_pause_title.position = Vector2(0, vs.y * 0.5 - 90)
	_pause_title.size = Vector2(vs.x, 60)
	_pause_sub.position = Vector2(0, vs.y * 0.5 - 20)
	_pause_sub.size = Vector2(vs.x, 100)
