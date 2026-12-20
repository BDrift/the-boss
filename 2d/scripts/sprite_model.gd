class_name SpriteModel
extends Node2D
## The LOOK of a unit: animated sprites rendered from the 3D figures.
## The pictures are in res://sprites/figures/<kind>/ and are made by the Blender script
## tools/sprites/render_sprites.py (in the folder above this project). Run that script again
## when the 3D figures change, and this node shows the new pictures by itself.
##
## Each figure has 8 directions and the animations "idle", "walk" and "attack".
## The game calls these on the Model (same as on the old placeholder):
##   set_facing(dir), play_attack(windup), set_gear(counters)
## If the pictures are missing, the old placeholder drawing is shown instead.

@export_enum("boss", "hero", "imp", "minion", "brute", "gargoyle") var kind: String = "imp"
## The figure this model really is, when it BORROWS the renders of "kind" because it has no
## 8-way renders of its own yet (e.g. a hellhound drawn with the imp renders, tinted).
## Never silent: a warning says so once. Put renders in res://sprites/figures/<stands_in_for>/
## and they are used automatically.
@export var stands_in_for: String = ""

@export_group("Feel")
## How fast the PICTURE turns to a new facing, in radians per second (the unit itself
## may already face there: this only smooths the 8-way picture).
@export var turn_speed: float = 14.0
## A new 8-way picture is only chosen once the facing is this many degrees past the
## edge of the current one, so it never flickers between two directions.
@export var facing_hysteresis_deg: float = 9.0
## Squash and stretch strength (0.06 = 6 %), on steps, wind-ups, impacts and hits.
@export var squash_amount: float = 0.06
## Up-and-down bob per step, in meters, at full walking speed (synced to real ground speed).
@export var stride_bob: float = 0.06
## Meters walked per step (sets how fast the bob goes).
@export var stride_length: float = 0.9
## Wind-up pull-back and the follow-through lunge of an attack, in meters.
@export var anticipation: float = 0.18
@export var follow_through: float = 0.3
## Lean (radians) when knocked back hard.
@export var knock_lean: float = 0.12
@export_group("")
## Makes the figure bigger or smaller on screen (1 = the same size as in the 3D game).
@export var figure_scale: float = 1.0
## Size of the shadow in pixels when the Model is not inside a unit (e.g. the main menu).
@export var radius_px: float = 24.0
## Flyers: how high above the ground the body floats, in meters (-1 = same as in the 3D game).
@export var hover_height: float = -1.0
## How far the flyers bob up and down, in meters.
@export var hover_bob: float = 0.15

## Loaded pictures, shared by all units of the same kind: kind -> {"frames", "meta"}.
static var _cache: Dictionary = {}
static var _warned: Dictionary = {}

var _sprite: AnimatedSprite2D
var _gear_layer: Node2D
var _meta: Dictionary = {}
var _dir: int = 0
var _anim: String = "idle"
var _attacking: bool = false
var _gear: Dictionary = {}
var _time: float = 0.0
var _radius: float = 24.0
## How high the body floats above its shadow, in pixels (arrows aim at this height).
var lift: float = 0.0
var _up_scale: float = 0.575
var _sprite_height: float = 80.0
var _base_scale: Vector2 = Vector2.ONE
## Smoothed picture facing (radians, atan2(x, y) like the 8-way index) and its target.
var _vis_angle: float = 0.0
var _target_angle: float = 0.0
var _has_angle: bool = false
var _face: Vector2 = Vector2.DOWN
var _stride_phase: float = 0.0
## Attack pose: time since play_attack (-1 = none) and its wind-up.
var _attack_t: float = -1.0
var _attack_windup: float = 0.2
var _lean: float = 0.0


func _ready() -> void:
	_time = randf() * 10.0
	_radius = radius_px
	var unit := get_parent() as Unit
	if unit:
		_radius = unit.body_radius * Arena.PX
	var data := {}
	if stands_in_for != "":
		data = _load(stands_in_for)
		if data.is_empty():
			if not _warned.has(stands_in_for):
				_warned[stands_in_for] = true
				push_warning("SpriteModel: '%s' has no 8-way renders of its own (res://sprites/figures/%s/) - borrowing the '%s' renders." % [stands_in_for, stands_in_for, kind])
	if data.is_empty():
		data = _load(kind)
	if data.is_empty():
		# Never hide a missing render silently: say so once per figure.
		if not _warned.has(kind):
			_warned[kind] = true
			push_warning("SpriteModel: no 8-way renders for '%s' in res://sprites/figures/%s/ - showing the placeholder drawing." % [kind, kind])
		_use_placeholder()
		return
	_meta = data["meta"]
	_up_scale = float(_meta.get("up_scale", 0.575))
	var hover := hover_height if hover_height >= 0.0 else float(_meta.get("hover_height", 0.0))
	lift = hover * _up_scale * Arena.PX
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "Sprite"
	_sprite.sprite_frames = data["frames"]
	_sprite.centered = false
	var anchor: Array = _meta["anchor"]
	_sprite.offset = -Vector2(anchor[0], anchor[1])
	_sprite.scale = Vector2.ONE * Arena.PX / float(_meta["ppm"]) * figure_scale
	_base_scale = _sprite.scale
	_sprite_height = float(anchor[1]) * _sprite.scale.y
	_sprite.animation_finished.connect(_on_animation_finished)
	add_child(_sprite)
	_gear_layer = Node2D.new()
	_gear_layer.name = "Gear"
	_gear_layer.draw.connect(_draw_gear)
	add_child(_gear_layer)
	_play("idle", true)
	_sprite.frame = randi() % maxi(_sprite.sprite_frames.get_frame_count(_sprite.animation), 1)


## Loads the pictures and sprite.json of a figure (once per kind).
static func _load(figure: String) -> Dictionary:
	if _cache.has(figure):
		return _cache[figure]
	var folder := "res://sprites/figures/%s/" % figure
	var result := {}
	var text := FileAccess.get_file_as_string(folder + "sprite.json") if FileAccess.file_exists(folder + "sprite.json") else ""
	var meta = JSON.parse_string(text) if text != "" else null
	if meta is Dictionary:
		var frames := SpriteFrames.new()
		frames.remove_animation("default")
		var size: Array = meta["frame_size"]
		var directions := int(meta["directions"])
		if directions != 8:
			push_warning("SpriteModel: '%s' has %d directions, expected 8." % [figure, directions])
		for anim_name in meta["animations"]:
			var anim: Dictionary = meta["animations"][anim_name]
			var texture := load(folder + String(anim["file"])) as Texture2D
			if texture == null:
				push_warning("SpriteModel: '%s' is missing the '%s' sheet (%s)." % [figure, anim_name, anim["file"]])
				continue
			var count := int(anim["frames"])
			for d in directions:
				var key := "%s_%d" % [anim_name, d]
				frames.add_animation(key)
				frames.set_animation_loop(key, bool(anim["loop"]))
				frames.set_animation_speed(key, count / maxf(float(anim["length"]), 0.05))
				for i in count:
					var atlas := AtlasTexture.new()
					atlas.atlas = texture
					atlas.region = Rect2(i * size[0], d * size[1], size[0], size[1])
					frames.add_frame(key, atlas)
		if frames.has_animation("idle_0"):
			result = {"frames": frames, "meta": meta}
	_cache[figure] = result
	return result


func _use_placeholder() -> void:
	var placeholder := PlaceholderSprite.new()
	placeholder.name = "Placeholder"
	placeholder.kind = kind
	placeholder.radius_px = _radius
	add_child(placeholder)


func _placeholder() -> PlaceholderSprite:
	return get_node_or_null("Placeholder") as PlaceholderSprite


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _sprite == null:
		var placeholder := _placeholder()
		if placeholder:
			placeholder.self_modulate = self_modulate
		return
	# Hit flashes change self_modulate on the Model: pass it on to the picture.
	_sprite.self_modulate = self_modulate
	_update_facing(delta)
	var speed := 0.0
	var unit := get_parent() as CharacterBody2D
	if unit:
		speed = unit.velocity.length() / Arena.PX
	var walk_speed := maxf(float(_meta.get("walk_reference_speed", 3.0)), 0.1)
	_update_pose(delta, speed, walk_speed)
	if _attacking:
		return
	if speed > 0.25 and _sprite.sprite_frames.has_animation("walk_0"):
		_play("walk")
		_sprite.speed_scale = clampf(speed / walk_speed, 0.6, 2.2)
	else:
		_play("idle")
		_sprite.speed_scale = 1.0


## Shadow on the ground (drawn under the picture).
func _draw() -> void:
	var r := _radius
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	var shrink := 1.0 / (1.0 + lift / maxf(Arena.PX, 1.0) * 0.4)
	# Grounded contact shadow: a wide soft halo and a dark core right under the feet.
	draw_circle(Vector2.ZERO, r * 1.45 * shrink, Color(0, 0, 0, 0.16))
	draw_circle(Vector2.ZERO, r * 1.1 * shrink, Color(0, 0, 0, 0.24))
	draw_circle(Vector2.ZERO, r * 0.7 * shrink, Color(0, 0, 0, 0.35))
	# The two main figures get a thin ground ring, so you find them at a glance.
	if kind == "hero":
		draw_arc(Vector2.ZERO, r * 1.35, 0, TAU, 40, Color(UiStyle.BONE, 0.45), 2.0, true)
	elif kind == "boss" and get_parent() is Unit:
		draw_arc(Vector2.ZERO, r * 1.3, 0, TAU, 48, Color(UiStyle.BLOOD_BRIGHT, 0.35), 2.5, true)
	draw_set_transform(Vector2.ZERO)


func _play(anim: String, restart: bool = false) -> void:
	var key := "%s_%d" % [anim, _dir]
	if not _sprite.sprite_frames.has_animation(key):
		return
	if _sprite.animation == key and not restart:
		return
	if anim == _anim and not restart:
		# Same animation, new direction: keep the frame so the step doesn't jump.
		var frame := _sprite.frame
		var progress := _sprite.frame_progress
		_sprite.play(key)
		_sprite.set_frame_and_progress(frame, progress)
	else:
		_sprite.play(key)
		_sprite.frame = 0
	_anim = anim


func set_facing(dir: Vector2) -> void:
	var placeholder := _placeholder()
	if placeholder:
		placeholder.set_facing(dir)
	if _sprite == null or dir.length_squared() < 0.0001:
		return
	_face = dir.normalized()
	# Direction 0 looks down (towards the player), then 1 = down-right, 2 = right ... 7 = down-left.
	_target_angle = atan2(dir.x, dir.y)
	if not _has_angle:
		_has_angle = true
		_vis_angle = _target_angle
		var directions := int(_meta.get("directions", 8))
		_dir = posmod(roundi(_vis_angle / TAU * directions), directions)
		_play(_anim)


## The picture turns smoothly towards the facing, and only swaps to a new 8-way
## picture once it is clearly past the edge of the current one (hysteresis).
func _update_facing(delta: float) -> void:
	if not _has_angle:
		return
	_vis_angle = rotate_toward(_vis_angle, _target_angle, turn_speed * delta)
	var directions := int(_meta.get("directions", 8))
	var sector := TAU / directions
	var off := absf(wrapf(_vis_angle - _dir * sector, -PI, PI))
	if off > sector * 0.5 + deg_to_rad(facing_hysteresis_deg) or (off > sector * 0.5 and is_equal_approx(_vis_angle, _target_angle)):
		var index := posmod(roundi(_vis_angle / sector), directions)
		if index != _dir:
			_dir = index
			_play(_anim)


## Procedural layer on top of the picture (only the Sprite child moves: the unit and its
## collision shape are never touched): stride bob and footfall squash synced to the real
## ground speed, wind-up anticipation and follow-through on attacks, a lean when pushed.
func _update_pose(delta: float, speed: float, walk_speed: float) -> void:
	var pos := Vector2(0.0, -lift)
	if lift > 0.0:
		pos.y -= sin(_time * 1.3) * hover_bob * _up_scale * Arena.PX
	var sq := 0.0  # > 0 squashes (wider, lower), < 0 stretches (taller).
	# Steps: one bob per step, at the speed the feet really move.
	var moving := clampf(speed / walk_speed, 0.0, 1.0)
	if lift <= 0.0 and moving > 0.05 and not _attacking:
		_stride_phase += speed / maxf(stride_length, 0.1) * PI * delta
		var step := absf(sin(_stride_phase))
		pos.y -= step * stride_bob * Arena.PX * moving
		sq += (1.0 - step) * squash_amount * 0.5 * moving
	else:
		_stride_phase = 0.0
	# Attack: pull back during the wind-up, lunge on impact, settle (follow-through).
	if _attack_t >= 0.0:
		_attack_t += delta
		var w := maxf(_attack_windup, 0.05)
		if _attack_t < w:
			var k := ease(_attack_t / w, 0.5)
			pos -= _face * anticipation * Arena.PX * k
			sq += squash_amount * k
		else:
			var u := _attack_t - w
			var f := minf(u / 0.05, 1.0) * exp(-maxf(u - 0.05, 0.0) * 9.0)
			pos += _face * follow_through * Arena.PX * f
			sq -= squash_amount * 1.3 * f
			if u > 0.6:
				_attack_t = -1.0
	# Knockback: lean away from the push, a little squash while it lasts.
	var unit := get_parent() as Unit
	var lean_goal := 0.0
	if unit:
		var kb := unit.knockback_velocity()
		var hard := unit.knockback_amount()
		if hard > 0.02:
			lean_goal = clampf(kb.x / (8.0 * Arena.PX), -1.0, 1.0) * knock_lean
			sq += hard * squash_amount
	_lean = lerpf(_lean, lean_goal, minf(delta * 12.0, 1.0))
	_sprite.position = pos
	_sprite.rotation = _lean
	_sprite.scale = _base_scale * Vector2(1.0 + sq * 0.6, 1.0 - sq)
	_gear_layer.position = pos
	_gear_layer.rotation = _lean


## Called by the unit when it attacks. "windup" is the time until the hit lands.
func play_attack(windup: float) -> void:
	var placeholder := _placeholder()
	if placeholder:
		placeholder.play_attack(windup)
	if _sprite == null or not _sprite.sprite_frames.has_animation("attack_0"):
		return
	_attacking = true
	_attack_t = 0.0
	_attack_windup = windup
	var impact := float(_meta.get("attack_impact_time", 0.4))
	_sprite.speed_scale = clampf(impact / maxf(windup, 0.05), 0.6, 4.0)
	_play("attack", true)


func _on_animation_finished() -> void:
	if _anim == "attack":
		_attacking = false
		_sprite.speed_scale = 1.0
		_play("idle", true)


func set_gear(counters: Dictionary) -> void:
	_gear = counters
	var placeholder := _placeholder()
	if placeholder:
		placeholder.set_gear(counters)
	if _gear_layer:
		_gear_layer.queue_redraw()


## Small marks for the hero's gear (what he has learned), drawn over the picture.
func _draw_gear() -> void:
	if kind != "hero" or _gear.is_empty():
		return
	var h := _sprite_height
	var s := h * 0.12
	var layer := _gear_layer
	if _gear.get("holy_sword", 0) > 0:
		layer.draw_arc(Vector2(0, -h * 0.5), h * 0.55, 0.0, TAU, 32, Color(1, 0.9, 0.4, 0.55), s * 0.35)
	if _gear.get("shield", 0) > 0:
		layer.draw_circle(Vector2(-h * 0.32, -h * 0.45), s * 1.1, Color(0.3, 0.5, 1.0))
		layer.draw_circle(Vector2(-h * 0.32, -h * 0.45), s * 0.45, Color(0.9, 0.85, 0.4))
	if _gear.get("bow", 0) > 0:
		layer.draw_arc(Vector2(h * 0.05, -h * 0.55), s * 2.0, PI * 0.6, PI * 1.4, 12, Color(0.85, 0.6, 0.3), s * 0.3)
	if _gear.get("hammer", 0) > 0:
		layer.draw_line(Vector2(h * 0.3, -h * 0.3), Vector2(h * 0.42, -h * 0.75), Color(0.45, 0.3, 0.15), s * 0.4)
		layer.draw_rect(Rect2(h * 0.3, -h * 0.85, s * 1.8, s * 1.1), Color(0.6, 0.6, 0.65))
	if _gear.get("antidote", 0) > 0:
		layer.draw_circle(Vector2(0, -h * 1.05), s * 0.5, Color(0.4, 1, 0.5))
