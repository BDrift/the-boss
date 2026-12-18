class_name AltarCard
extends Control
## One upgrade card on the altar. Drawn in code:
## an obsidian card with an iron frame and a rarity-coloured inner frame, a family
## sigil, the title, the text and TAG PIPS (how many cards of this family you will
## have after taking it, towards the synergies at 3 and 5).
##
## flip_in(delay) shows the back first and turns the card over.
## Hover tilts it a little. Click -> "picked" signal.

signal picked(card: AltarCard)

const SIZE := Vector2(250, 350)

var upgrade: Dictionary = {}
var boss: Boss
var chosen: bool = false
var dimmed: bool = false

var _face_up: bool = false
var _hover: bool = false
var _flare: float = 0.0
var _t: float = 0.0
var _content: VBoxContainer


func _ready() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = SIZE / 2.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	_build_content()
	_content.visible = false


func _rarity_color() -> Color:
	return UpgradeList.RARITY_COLOR.get(upgrade.get("rarity", "common"), UiStyle.BONE)


func _family() -> String:
	return String(upgrade.get("tag", ""))


func _build_content() -> void:
	_content = VBoxContainer.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.position = Vector2(22, 106)
	_content.size = Vector2(SIZE.x - 44, SIZE.y - 150)
	_content.add_theme_constant_override("separation", 8)
	add_child(_content)
	var title := UiStyle.title(String(upgrade.get("title", "?")), 21, UiStyle.BONE_BRIGHT, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(SIZE.x - 44, 0)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(title)
	var text := UiStyle.body(Upgrades.describe(upgrade), 15, UiStyle.BONE)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(SIZE.x - 44, 0)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(text)
	if boss and int(upgrade.get("max", 1)) > 1:
		var level := UiStyle.body("Level %d / %d" % [boss.upgrade_level(upgrade["id"]) + 1, upgrade["max"]], 13, UiStyle.MUTED)
		level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		level.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_content.add_child(level)


## Shows the back, then turns the card over after "delay" seconds.
func flip_in(delay: float) -> void:
	_face_up = false
	_content.visible = false
	modulate.a = 0.0
	scale = Vector2(1.0, 1.0)
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_property(self, "modulate:a", 1.0, 0.15)
	tween.tween_property(self, "scale:x", 0.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(func():
		_face_up = true
		_content.visible = true
		queue_redraw())
	tween.tween_property(self, "scale:x", 1.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# A synergy step (3 or 5 cards of this family): a short ash-to-gold flare.
	if _completes_tier():
		tween.tween_property(self, "_flare", 1.0, 0.25)
		tween.tween_property(self, "_flare", 0.35, 0.6)


func _completes_tier() -> bool:
	if boss == null or _family() == "":
		return false
	var after := boss.tag_count(_family()) + int(upgrade.get("counts", 1))
	for tier in SynergyList.TIERS:
		if boss.tag_count(_family()) < tier and after >= tier:
			return true
	return false


func set_chosen(value: bool) -> void:
	chosen = value
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE * (1.06 if value else 1.0), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


func set_dimmed(value: bool) -> void:
	dimmed = value
	create_tween().tween_property(self, "modulate", Color(0.55, 0.52, 0.55) if value else Color.WHITE, 0.2)


func _on_hover(on: bool) -> void:
	_hover = on
	if not _face_up:
		return
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "rotation", deg_to_rad(-1.6) if on else 0.0, 0.16)
	if not chosen:
		tween.tween_property(self, "scale", Vector2.ONE * (1.04 if on else 1.0), 0.16)


func _gui_input(event: InputEvent) -> void:
	if not _face_up:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		picked.emit(self)
		accept_event()


func _process(delta: float) -> void:
	_t += delta
	if _hover or chosen or _flare > 0.0:
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, SIZE)
	if not _face_up:
		_draw_back(r)
		return
	var rarity := _rarity_color()
	var gold := UiStyle.GOLD
	# Glow behind (hover, chosen, synergy flare).
	var glow := 0.0
	if _hover:
		glow = 0.35
	if chosen:
		glow = 0.6 + 0.15 * sin(_t * 4.0)
	glow = maxf(glow, _flare)
	if glow > 0.0:
		var gc := gold if (chosen or _flare > 0.0) else rarity
		for i in 4:
			var grow := 4.0 + i * 5.0
			_draw_frame(r.grow(grow), Color(gc, glow * 0.18 / (i + 1)), 6.0)
	# Body
	draw_rect(r, UiStyle.ABYSS_2)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 92)), Color(rarity, 0.12))
	# Frames: outer iron, inner rarity colour, corner diamonds.
	_draw_frame(r, UiStyle.IRON_LIGHT, 2.0)
	var inner := r.grow(-7)
	_draw_frame(inner, Color(rarity, 0.85) if not chosen else gold, 1.5)
	for corner in [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]:
		_diamond(corner, 5.0, gold if chosen else rarity)
	# Rarity name and the family sigil.
	var rarity_name := String(upgrade.get("rarity", "")).to_upper()
	draw_string(UiStyle.title_bold, Vector2(0, 30), rarity_name, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 12, rarity)
	var family := _family()
	var fam_color := SynergyList.family_color(family) if family != "" else UiStyle.BONE
	var sc := Vector2(SIZE.x / 2.0, 66)
	draw_circle(sc, 22, UiStyle.ABYSS)
	draw_arc(sc, 22, 0, TAU, 40, fam_color, 2.0)
	draw_arc(sc, 27, 0, TAU, 40, Color(fam_color, 0.35), 1.0)
	var letter := SynergyList.family_name(family).left(1).to_upper() if family != "" else "?"
	draw_string(UiStyle.title_bold, sc + Vector2(-22, 9), letter, HORIZONTAL_ALIGNMENT_CENTER, 44, 24, fam_color)
	# Divider under the header.
	draw_line(Vector2(40, 96), Vector2(SIZE.x - 40, 96), Color(UiStyle.IRON_LIGHT, 0.9), 1.0)
	# Tag pips at the bottom: cards of this family after taking this one (towards 3 and 5).
	if family != "" and boss:
		var have := boss.tag_count(family)
		var after := have + int(upgrade.get("counts", 1))
		var y := SIZE.y - 30.0
		var label := "%s  %d/%d" % [SynergyList.family_name(family).to_upper(), mini(after, 5), 5]
		draw_string(UiStyle.title_bold, Vector2(0, y - 12), label, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 11, fam_color if after < 5 else gold)
		for i in 5:
			var p := Vector2(SIZE.x / 2.0 + (i - 2) * 16.0, y + 2)
			if i < have:
				_diamond(p, 5.0, fam_color)
			elif i < after:
				_diamond(p, 5.0, gold.lerp(Color.WHITE, 0.3 * (0.5 + 0.5 * sin(_t * 6.0))))
			else:
				_diamond_outline(p, 5.0, UiStyle.IRON_LIGHT)
	if chosen:
		_draw_stamp()


func _draw_back(r: Rect2) -> void:
	draw_rect(r, UiStyle.ABYSS)
	_draw_frame(r, UiStyle.IRON_LIGHT, 2.0)
	_draw_frame(r.grow(-9), Color(UiStyle.BLOOD, 0.7), 1.0)
	var c := r.get_center()
	draw_arc(c, 54, 0, TAU, 48, Color(UiStyle.BLOOD, 0.7), 2.0)
	draw_arc(c, 40, 0, TAU, 48, Color(UiStyle.GOLD, 0.35), 1.0)
	for i in 6:
		var a := TAU * i / 6.0 - PI / 2.0
		draw_line(c + Vector2.from_angle(a) * 40, c + Vector2.from_angle(a) * 54, Color(UiStyle.BLOOD, 0.7), 2.0)
	_diamond(c, 9.0, UiStyle.BLOOD)


func _draw_stamp() -> void:
	var c := Vector2(SIZE.x - 58, SIZE.y - 78)
	draw_set_transform(c, deg_to_rad(-14.0))
	var box := Rect2(Vector2(-52, -17), Vector2(104, 34))
	draw_rect(box, Color(UiStyle.BLOOD, 0.85))
	draw_rect(box, UiStyle.GOLD, false, 2.0)
	draw_string(UiStyle.title_bold, Vector2(-52, 7), "CHOSEN", HORIZONTAL_ALIGNMENT_CENTER, 104, 16, UiStyle.BONE_BRIGHT)
	draw_set_transform(Vector2.ZERO)


func _draw_frame(r: Rect2, color: Color, width: float) -> void:
	draw_rect(r, color, false, width)


func _diamond(p: Vector2, s: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)]), color)


func _diamond_outline(p: Vector2, s: float, color: Color) -> void:
	draw_polyline(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0), p + Vector2(0, -s)]), color, 1.0)
