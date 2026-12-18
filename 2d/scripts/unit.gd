class_name Unit
extends CharacterBody2D
## Base script for everything that has health: the boss, the hero and the troops.
## boss.gd, hero.gd and minion.gd all start with "extends Unit", so they get
## health, damage, poison, slow, knockback and death handling from here.
##
## Every unit scene has a child called "Model". That is ONLY the look
## (a placeholder drawn in code for now). Replace it with a Sprite2D or
## AnimatedSprite2D. Optional functions the scripts call on it if they exist:
##   set_facing(dir: Vector2), play_attack(windup: float), set_gear(counters: Dictionary)

signal health_changed(current: float, maximum: float)
signal damaged(amount: float, source: String)
signal died(unit: Unit)

@export var max_health: float = 100.0
## Roughly how wide the unit is, in METERS (used for attack ranges).
@export var body_radius: float = 0.5
@export var is_flying: bool = false
@export var is_large: bool = false

var health: float = 0.0
var is_dead: bool = false
## Which way the unit looks (a direction of length 1).
var facing: Vector2 = Vector2.DOWN

var _poison_dps: float = 0.0
var _poison_time_left: float = 0.0
var _poison_source: String = ""
var damage_number_color: Color = Color(1, 0.95, 0.8)
var _knockback: Vector2 = Vector2.ZERO
var slow_amount: float = 0.0
var _slow_time_left: float = 0.0
var _death_tween: Tween

@onready var model: Node2D = get_node_or_null("Model")


func _init() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING


func _ready() -> void:
	health = max_health
	_ensure_collision_shape()


func _ensure_collision_shape() -> void:
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null:
		shape_node = CollisionShape2D.new()
		shape_node.name = "CollisionShape2D"
		add_child(shape_node)
	var circle := CircleShape2D.new()
	circle.radius = body_radius * Arena.PX * 0.8
	shape_node.shape = circle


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
		Effects.flash_model(model)
		Effects.spawn_damage_number(get_parent(), global_position + Vector2(0, -(1.2 + body_radius * 1.6) * Arena.PX), amount, damage_number_color)
	if health <= 0.0:
		die()


func _modify_incoming_damage(amount: float, _source: String, _is_poison: bool) -> float:
	return amount


func heal(amount: float) -> void:
	if is_dead:
		return
	health = minf(health + amount, max_health)
	health_changed.emit(health, max_health)


## "max_stacks" > 1: new doses add up (Plague synergy), up to max_stacks doses.
func apply_poison(dps: float, duration: float, source: String, max_stacks: int = 1) -> void:
	if max_stacks > 1 and _poison_time_left > 0.0:
		_poison_dps = minf(_poison_dps + dps, dps * max_stacks)
	else:
		_poison_dps = maxf(_poison_dps, dps)
	_poison_time_left = maxf(_poison_time_left, duration)
	_poison_source = source


func apply_slow(amount: float, duration: float) -> void:
	slow_amount = maxf(slow_amount, amount)
	_slow_time_left = maxf(_slow_time_left, duration)


func is_poisoned() -> bool:
	return _poison_time_left > 0.0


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
	if model:
		model.modulate = Color(0.7, 1.0, 0.6) if is_poisoned() else Color.WHITE


func die() -> void:
	if is_dead:
		return
	is_dead = true
	died.emit(self)
	_on_death()


func _on_death() -> void:
	collision_layer = 0
	collision_mask = 0
	Effects.spawn_death(get_parent(), global_position, Color(0.9, 0.15, 0.1), body_radius)
	if is_large:
		Effects.shake_camera(get_viewport(), 0.15, 0.15)
	_death_tween = create_tween()
	var tween := _death_tween
	tween.tween_property(self, "scale", Vector2(0.01, 0.01), 0.3)
	tween.tween_callback(_finish_death)


## Called when the death animation is over. Troops override this to go back
## into the pool (they are reused instead of deleted).
func _finish_death() -> void:
	queue_free()


## Turns the unit to look at a point (pixels).
func face_towards(point: Vector2) -> void:
	var dir := point - global_position
	if dir.length_squared() > 1.0:
		facing = dir.normalized()
		if model and model.has_method("set_facing"):
			model.set_facing(facing)


## Pushes the unit away. "push" = direction * strength, in meters per second.
func apply_knockback(push: Vector2) -> void:
	_knockback += push * Arena.PX


func consume_knockback(delta: float) -> Vector2:
	var push := _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 40.0 * Arena.PX * delta)
	return push


func play_attack_animation(windup: float = 0.2) -> void:
	if model == null:
		return
	if model.has_method("play_attack"):
		model.play_attack(windup)
	else:
		var tween := model.create_tween()
		tween.tween_property(model, "position", facing * 0.4 * Arena.PX, 0.08)
		tween.tween_property(model, "position", Vector2.ZERO, 0.12)


func _hit_pop() -> void:
	if model == null:
		return
	model.scale = Vector2(1.15, 0.85)
	var tween := model.create_tween()
	tween.tween_property(model, "scale", Vector2.ONE, 0.15)


## Distance in METERS between the edges of two units.
func edge_distance_to(other: Node2D) -> float:
	var other_radius := 0.5
	if other is Unit:
		other_radius = (other as Unit).body_radius
	return Arena.meters(global_position, other.global_position) - body_radius - other_radius
