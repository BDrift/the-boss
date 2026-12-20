class_name Callouts
extends CanvasLayer
## Combat callouts ("OPEN!", "BLOCKED", "GUARD BROKEN!", "PUNISHED!"...) drawn
## as crisp screen text that follows a point in the world.
## - They never pile on top of each other: a new one moves up until it is free.
## - The same text again soon after just "pops" the old one (with x2, x3).
## - They never cover the hero's body: they move above his head.
## - A colour hierarchy tells you at a glance what it means:
##     GOLD  = YOUR CHANCE (he is open, punish him!)
##     RED   = DANGER (he does something nasty)
##     GREY  = small info (blocked, dodged)
## Effects.spawn_text() sends its text here when a Callouts layer exists (main.gd adds one).

## Colours of the hierarchy.
const CHANCE_COLOR := Color(1.0, 0.84, 0.3)
const DANGER_COLOR := Color(1.0, 0.32, 0.22)
const MINOR_COLOR := Color(0.72, 0.78, 0.88)

## Texts that mean "your chance" (gold, big).
const CHANCE_WORDS := ["OPEN!", "PUNISHED!", "PUNISH!", "GUARD BROKEN!", "BACKSTAB!", "STAGGERED", "STUNNED",
	"PARRY!", "INTERRUPTED!", "SIGIL BROKEN!", "FROM BEHIND!", "NO SHIELD!", "CHAINED!", "PULLED!",
	"THROUGH!", "FLANKED!", "BRUTE OPENS HIM UP!", "CHAINED - CAN'T BLOCK!"]
## Texts that mean "danger" (red).
const DANGER_WORDS := ["UNPARRYABLE!", "HEAVY!", "ENRAGED!", "RIPOSTE", "SECOND WIND", "POTION!",
	"HEALING SIGIL - BREAK IT!", "PHASE 2: NEW ATTACKS!"]
## Texts that are small info (grey, small, short).
const MINOR_WORDS := ["BLOCKED", "DODGED", "dodge", "sidestep", "too far", "staggered"]

## Most callouts on screen at once. Extra ones push the oldest small ones away.
const MAX_ON_SCREEN := 4

static var instance: Callouts

var _items: Array = []


func _ready() -> void:
	instance = self
	layer = 1


func _exit_tree() -> void:
	if instance == self:
		instance = null


## Returns false when it can't show it (no camera, point behind the camera).
static func show_text(world_pos: Vector3, text: String, color: Color, size: int) -> bool:
	if instance == null or not is_instance_valid(instance):
		return false
	return instance._add(world_pos, text, color, size)


## Which group a text is in: 1 chance, 2 danger, 3 minor, 0 = big banner / other.
static func tier_of(text: String, size: int) -> int:
	if text in CHANCE_WORDS:
		return 1
	# The hero's attack names are danger too ("SHIELD CHARGE").
	if text in DANGER_WORDS or text.begins_with("ENRAGED") or text.begins_with("HE ADAPTS") \
			or text.begins_with("HE READS") or text in HeroTypes.ATTACK_NAMES.values():
		return 2
	if text in MINOR_WORDS or text == text.to_lower():
		return 3
	# Everything else (your own attack names, banners) keeps its own colour.
	return 0


func _add(world_pos: Vector3, text: String, color: Color, size: int) -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.is_position_behind(world_pos):
		return false
	var tier := tier_of(text, size)
	# The hero already shows this word above his head (e.g. OPEN!): no copy.
	for hero in get_tree().get_nodes_in_group("hero"):
		var state_label = hero.get("_state_label")
		if state_label is Label3D and state_label.visible and state_label.text.begins_with(text.trim_suffix("!")):
			return true
	# The same text still on screen: pop it again instead of a second one.
	for item in _items:
		if item.text == text and item.age < item.life * 0.7 and item.anchor.distance_to(world_pos) < 3.0:
			item.count += 1
			item.label.text = "%s  x%d" % [text, item.count]
			item.age = minf(item.age, 0.1)
			item.pop = 1.0
			return true
	var look := _look(tier, color, size)
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var settings := LabelSettings.new()
	settings.font = UiStyle.title_font(800) if tier != 3 else UiStyle.body_font(true)
	var screen_h := get_viewport().get_visible_rect().size.y
	settings.font_size = roundi(look["size"] * screen_h / 720.0)
	settings.font_color = look["color"]
	settings.outline_size = maxi(4, roundi(settings.font_size * 0.16))
	settings.outline_color = Color(0.04, 0.01, 0.02, 0.95)
	settings.shadow_size = roundi(settings.font_size * 0.35)
	settings.shadow_color = Color(look["color"].darkened(0.6), 0.45) if tier != 3 else Color(0, 0, 0, 0.5)
	settings.shadow_offset = Vector2.ZERO
	label.label_settings = settings
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.reset_size()
	label.pivot_offset = label.size / 2.0
	var item := {
		"label": label, "text": text, "anchor": world_pos, "tier": tier,
		"age": 0.0, "life": look["life"], "pop": 1.0, "count": 1, "lift": 0.0,
	}
	# Too many on screen: the oldest less important one leaves early.
	if _items.size() >= MAX_ON_SCREEN:
		var victim = null
		for other in _items:
			if victim == null or other.tier > victim.tier or (other.tier == victim.tier and other.age > victim.age):
				victim = other
		victim.age = maxf(victim.age, victim.life - 0.12)
	_items.append(item)
	_place(item, camera)
	return true


## Size, colour and how long it stays, for each group.
func _look(tier: int, color: Color, size: int) -> Dictionary:
	match tier:
		1:
			return {"size": 27, "color": CHANCE_COLOR, "life": 1.1}
		2:
			return {"size": 21, "color": color.lerp(DANGER_COLOR, 0.5), "life": 1.2}
		3:
			return {"size": 15, "color": MINOR_COLOR, "life": 0.55}
	# Banners and other texts keep their own colour; size from the caller.
	return {"size": clampf(size * 0.3, 16.0, 30.0), "color": color, "life": 1.3}


## Finds a free spot: start at the anchor, then move up past other callouts
## and past the hero's body.
func _place(item: Dictionary, camera: Camera3D) -> void:
	var label: Label = item.label
	var base := _screen_point(item, camera)
	var lift := 0.0
	var blocked := _protected_rects(camera)
	for other in _items:
		if other != item:
			blocked.append(_rect_of(other))
	for i in 12:
		var rect := Rect2(base + Vector2(-label.size.x / 2.0, -label.size.y - lift), label.size).grow(9.0)
		var hit := false
		for r in blocked:
			if rect.intersects(r):
				hit = true
				lift += rect.end.y - r.position.y + 2.0
				break
		if not hit:
			break
	# Pushed above the top edge (it would be clamped back ON TOP of the others):
	# look for a free spot BELOW the anchor instead.
	var top := get_viewport().get_visible_rect().size.y * 0.11
	if base.y - label.size.y - lift < top:
		lift = 0.0
		for i in 12:
			var rect := Rect2(base + Vector2(-label.size.x / 2.0, -label.size.y - lift), label.size).grow(9.0)
			var hit := false
			for r in blocked:
				if rect.intersects(r):
					hit = true
					lift -= r.end.y - rect.position.y + 2.0
					break
			if not hit:
				break
	item.lift = lift
	_apply(item, base)


func _screen_point(item: Dictionary, camera: Camera3D) -> Vector2:
	return camera.unproject_position(item.anchor)


func _rect_of(item: Dictionary) -> Rect2:
	var label: Label = item.label
	return Rect2(label.position, label.size)


## The hero's body on screen (feet to just above his status text).
func _protected_rects(camera: Camera3D) -> Array:
	var rects := []
	for hero in get_tree().get_nodes_in_group("hero"):
		if not (hero is Node3D) or hero.get("is_dead"):
			continue
		var feet := camera.unproject_position(hero.global_position)
		var head := camera.unproject_position(hero.global_position + Vector3(0, 3.3, 0))
		var height := absf(feet.y - head.y)
		rects.append(Rect2(Vector2(head.x - height * 0.3, head.y), Vector2(height * 0.6, height)))
	return rects


func _apply(item: Dictionary, base: Vector2) -> void:
	var label: Label = item.label
	var t: float = item.age / item.life
	# Rises a little, pops in, fades out at the end.
	var rise := 26.0 * ease(t, 0.4)
	var pos := base + Vector2(-label.size.x / 2.0, -label.size.y - item.lift - rise)
	# Always inside the screen, below the health bars at the top.
	var screen := get_viewport().get_visible_rect().size
	var top := screen.y * 0.11
	pos.x = clampf(pos.x, 8.0, maxf(screen.x - label.size.x - 8.0, 8.0))
	pos.y = clampf(pos.y, top, maxf(screen.y * 0.8 - label.size.y, top))
	label.position = pos
	var pop: float = item.pop
	label.scale = Vector2.ONE * (1.0 + 0.35 * pop * pop)
	label.modulate.a = clampf((1.0 - t) / 0.3, 0.0, 1.0) * clampf(item.age / 0.05 + 0.3, 0.0, 1.0)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	# Callouts move on during hit-stop and slow motion (not slowed down).
	var real := delta * Effects.base_time_scale / maxf(Engine.time_scale, 0.01)
	real = minf(real, 0.1)
	for item in _items.duplicate():
		item.age += real
		item.pop = maxf(item.pop - real * 8.0, 0.0)
		if item.age >= item.life or camera == null:
			item.label.queue_free()
			_items.erase(item)
			continue
		_apply(item, _screen_point(item, camera))


## Removes all callouts (a new round starts).
func clear() -> void:
	for item in _items:
		item.label.queue_free()
	_items.clear()
