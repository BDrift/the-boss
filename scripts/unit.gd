class_name Unit
extends CharacterBody3D
## Base script for everything that has health: the boss, the hero and the minions.
## boss.gd, hero.gd and minion.gd all start with "extends Unit", so they get
## health, damage, poison and death handling from here for free.
##
## Every unit scene has a child node called "Model". That is ONLY the look
## (placeholder shapes for now). The logic never cares what is inside it,
## so you can swap it for your own Blender model.

## Sent every time health goes up or down (used by the health bars).
signal health_changed(current: float, maximum: float)
## Sent when this unit takes damage. "source" says who did it, e.g. "imp".
signal damaged(amount: float, source: String)
## Sent once when health reaches zero.
signal died(unit: Unit)

@export var max_health: float = 100.0
## Roughly how "wide" the unit is, used for attack ranges (big boss = big radius).
@export var body_radius: float = 0.5
## Flying units can only be hit well by the hero once he has a bow.
@export var is_flying: bool = false
## Large units take bonus damage from the hero's hammer.
@export var is_large: bool = false
## How fast the unit turns to face where it is going. Higher = snappier,
## 0 = turns instantly (looks robotic). 12 turns most of the way in ~0.2 s.
@export var turn_speed: float = 12.0

var health: float = 0.0
var is_dead: bool = false

# Poison (damage over time) state.
var _poison_dps: float = 0.0
var _poison_time_left: float = 0.0
var _poison_source: String = ""

## Colour of the damage numbers shown when this unit is hurt.
var damage_number_color: Color = Color(1, 0.95, 0.8)
## Size of the model (elites are bigger). Hit squash animations return to this.
var base_model_scale: float = 1.0
## Colour of the splat left on the floor when this unit dies.
var splat_color: Color = Color(0.16, 0.01, 0.02, 0.55)

# The damage number on screen right now, so quick hits add up in one number.
var _number_label: Label3D
var _number_total: float = 0.0
var _number_time: int = -1000

# The walking velocity, eased towards where the unit wants to go (smooth_move).
var _move_velocity: Vector3 = Vector3.ZERO

# Knockback: an extra push that fades out quickly.
var _knockback: Vector3 = Vector3.ZERO
## How fast a push stops (m/s per second). Higher = shorter, crisper slide.
var knockback_decay: float = 40.0

# Slow state: 0.4 = 40% slower.
var slow_amount: float = 0.0
var _slow_time_left: float = 0.0

## The visual model. Can be anything (placeholder shapes or a .glb import).
@onready var model: Node3D = get_node_or_null("Model")


func _ready() -> void:
	health = max_health


## Call this to hurt the unit. "source" is who did it ("boss", "imp", "hero"...).
## "is_poison" is true when the damage comes from poison ticking.
func take_damage(amount: float, source: String, is_poison: bool = false) -> void:
	if is_dead or amount <= 0.0:
		return
	amount = _modify_incoming_damage(amount, source, is_poison)
	if amount <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	damaged.emit(amount, source)
	health_changed.emit(health, max_health)
	if not is_poison:
		_hit_pop()
		Effects.play_sound(self, "hit", -6.0, 0.2)
		Effects.flash_model(model)
		_show_damage_number(amount, source)
	if health <= 0.0:
		die()


## Hits that come close together (within 0.2 s) add up in ONE number instead
## of drowning the screen in numbers. The boss's hits get bigger numbers.
func _show_damage_number(amount: float, source: String) -> void:
	var now := Time.get_ticks_msec()
	if _number_label and is_instance_valid(_number_label) and now - _number_time < 200 \
			and _number_label.modulate.a > 0.5:
		_number_total += amount
		Effects.bump_damage_number(_number_label, _number_total)
	else:
		_number_total = amount
		var size := 1.7 if source == "boss" else 1.0
		var toned_down := Effects.boss_fight and self is Minion
		if toned_down:
			size = 0.7
		_number_label = Effects.spawn_damage_number(get_parent(), global_position + Vector3(0, 1.6 + body_radius, 0),
			amount, damage_number_color, size)
		if toned_down and _number_label:
			_number_label.modulate.a = 0.55
	_number_time = now


## Child scripts can override this to reduce damage (e.g. the hero's shield).
func _modify_incoming_damage(amount: float, _source: String, _is_poison: bool) -> float:
	return amount


func heal(amount: float) -> void:
	if is_dead:
		return
	health = minf(health + amount, max_health)
	health_changed.emit(health, max_health)


## Puts poison on this unit: it loses "dps" health per second for "duration" seconds.
func apply_poison(dps: float, duration: float, source: String) -> void:
	_poison_dps = maxf(_poison_dps, dps)
	_poison_time_left = maxf(_poison_time_left, duration)
	_poison_source = source


## Slows this unit down by "amount" (0.4 = 40%) for "duration" seconds.
func apply_slow(amount: float, duration: float) -> void:
	slow_amount = maxf(slow_amount, amount)
	_slow_time_left = maxf(_slow_time_left, duration)


func is_poisoned() -> bool:
	return _poison_time_left > 0.0


## Child scripts call this once per physics frame to make poison tick.
## Removes poison, slow and knockback (a re-used demon starts clean).
func clear_status_effects() -> void:
	_poison_dps = 0.0
	_poison_time_left = 0.0
	slow_amount = 0.0
	_slow_time_left = 0.0
	_knockback = Vector3.ZERO
	_number_label = null


func update_status_effects(delta: float) -> void:
	if _slow_time_left > 0.0:
		_slow_time_left -= delta
		if _slow_time_left <= 0.0:
			slow_amount = 0.0
	if _poison_time_left > 0.0:
		_poison_time_left -= delta
		take_damage(_poison_dps * delta, _poison_source, true)
		if _poison_time_left <= 0.0:
			_poison_dps = 0.0


func die() -> void:
	if is_dead:
		return
	is_dead = true
	died.emit(self)
	_on_death()


## What happens visually on death. Default: a little hop backwards, a pop,
## a splat on the floor, then it shrinks away.
func _on_death() -> void:
	collision_layer = 0
	collision_mask = 0
	var parent := get_parent()
	# Toned down in the boss fight (the hero's warnings must stay readable).
	var calm := Effects.boss_fight and not is_large
	Effects.spawn_sparks(parent, global_position + Vector3(0, 0.8, 0), Color(0.9, 0.15, 0.1), 5 if calm else 14, 3.5, 0.12)
	Effects.spawn_splat(parent, global_position, splat_color, 0.3 + body_radius * 0.5)
	if is_large:
		Effects.spawn_shockwave(parent, global_position, 3.0, Color(1, 0.4, 0.2, 0.6), 0.4)
		Effects.spawn_puff(parent, global_position, Color(0.4, 0.33, 0.3, 0.6), 14, 1.2)
		Effects.shake_camera(get_viewport(), 0.15, 0.15)
		Effects.play_sound(self, "brute_die")
	else:
		Effects.play_sound(self, "troop_die", -4.0, 0.25)
	# Fly back a little, away from whatever killed it (the hero, mostly).
	var away := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	var hero := get_tree().get_first_node_in_group("hero") as Node3D
	if hero and hero != self:
		away = (global_position - hero.global_position)
		away.y = 0.0
	away = away.normalized() * 0.9
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3(1.3, 0.7, 1.3), 0.06)
	tween.parallel().tween_property(self, "global_position", global_position + away + Vector3(0, 0.35, 0), 0.12).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector3(0.9, 1.25, 0.9), 0.06)
	tween.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), 0.22).set_ease(Tween.EASE_IN)
	tween.tween_callback(_finish_death)


## Called when the death animation is over. Normally the unit is deleted;
## demons go back to the DemonPool instead, so they can be used again.
func _finish_death() -> void:
	queue_free()


## Turns the unit (and its model) towards a point on the ground. It turns
## smoothly (see turn_speed); "instant" = snap right away (e.g. when spawning).
## Models should face +Z (the default "front" of glTF/.glb files from Blender).
func face_towards(point: Vector3, instant: bool = false) -> void:
	var dir := point - global_position
	dir.y = 0.0
	if dir.length_squared() <= 0.001:
		return
	var goal := atan2(dir.x, dir.z)
	if instant or turn_speed <= 0.0 or not is_inside_tree():
		rotation.y = goal
	else:
		var delta := get_physics_process_delta_time()
		rotation.y = lerp_angle(rotation.y, goal, 1.0 - exp(-turn_speed * delta))


## Eases the walking velocity towards "desired", so units speed up and slow
## down over a moment instead of starting and stopping in one frame.
## "rate": higher = snappier (10 = most of the way in ~0.2 s).
func smooth_move(desired: Vector3, delta: float, rate: float = 10.0) -> Vector3:
	_move_velocity = _move_velocity.lerp(desired, 1.0 - exp(-rate * delta))
	return _move_velocity


## Pushes the unit away (e.g. hit by a slam). "push" = direction * strength.
func apply_knockback(push: Vector3) -> void:
	push.y = 0.0
	_knockback += push


## Child scripts add this to their velocity every frame. The push fades out.
func consume_knockback(delta: float) -> Vector3:
	var push := _knockback
	_knockback = _knockback.move_toward(Vector3.ZERO, knockback_decay * delta)
	return push


## Plays the model's attack animation if it has one (play_attack), otherwise
## a small lunge forward.
func play_attack_animation(windup: float = 0.2) -> void:
	if model == null:
		return
	if model.has_method("play_attack"):
		model.play_attack(windup)
	else:
		var tween := model.create_tween()
		tween.tween_property(model, "position:z", 0.4, 0.08)
		tween.tween_property(model, "position:z", 0.0, 0.12)


## Plays a named one-shot animation (e.g. the boss's "slam" or "roar").
## Models that don't have it do their normal attack instead.
func play_action_animation(anim_name: String, windup: float = 0.2) -> void:
	if model != null and model.has_method("play_action"):
		model.play_action(anim_name, windup)
	else:
		play_attack_animation(windup)


## Small "squash" so you can see that the unit got hit.
func _hit_pop() -> void:
	if model == null:
		return
	model.scale = Vector3(1.15, 0.85, 1.15) * base_model_scale
	var tween := model.create_tween()
	tween.tween_property(model, "scale", Vector3.ONE * base_model_scale, 0.15)


## Distance between the edges of two units (not their centers).
func edge_distance_to(other: Node3D) -> float:
	var other_radius := 0.5
	if other is Unit:
		other_radius = (other as Unit).body_radius
	var flat := other.global_position - global_position
	flat.y = 0.0
	return flat.length() - body_radius - other_radius
