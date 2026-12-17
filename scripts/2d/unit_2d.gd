class_name Unit2D
extends CharacterBody2D
## The 2D version of unit.gd: health, damage, poison, slow, knockback, death.
## boss_2d.gd, hero_2d.gd and minion_2d.gd all start with "extends Unit2D".
##
## The numbers (max_health, body_radius...) are NOT set here: every 2D unit
## copies them from its 3D scene (see stats_from_3d.gd), so both versions
## always have the same balance.
##
## Every 2D unit scene has a child called "Model". That is ONLY the look
## (a placeholder drawn in code for now). Replace it with a Sprite2D or
## AnimatedSprite2D. Optional methods the scripts call on it if they exist:
##   set_facing(dir: Vector2), play_attack(windup: float), set_gear(counters: Dictionary)

signal health_changed(current: float, maximum: float)
signal damaged(amount: float, source: String)
signal died(unit: Unit2D)

## Which 3D scene to copy the balance numbers from.
@export_file("*.tscn") var stats_scene: String = ""

@export var max_health: float = 100.0
## Radius in METERS (like the 3D game). Multiply by Arena2D.PX for pixels.
@export var body_radius: float = 0.5
@export var is_flying: bool = false
@export var is_large: bool = false

var health: float = 0.0
var is_dead: bool = false
## Which way the unit looks (unit vector, in 2D).
var facing: Vector2 = Vector2.DOWN

var _poison_dps: float = 0.0
var _poison_time_left: float = 0.0
var _poison_source: String = ""
var damage_number_color: Color = Color(1, 0.95, 0.8)
var _knockback: Vector2 = Vector2.ZERO
var slow_amount: float = 0.0
var _slow_time_left: float = 0.0

@onready var model: Node2D = get_node_or_null("Model")


func _init() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING


func _ready() -> void:
	if stats_scene != "":
		StatsFrom3D.copy(stats_scene, self)
	health = max_health
	_ensure_collision_shape()


func _ensure_collision_shape() -> void:
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null:
		shape_node = CollisionShape2D.new()
		shape_node.name = "CollisionShape2D"
		add_child(shape_node)
	var circle := CircleShape2D.new()
	circle.radius = body_radius * Arena2D.PX * 0.8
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
		Effects2D.flash_model(model)
		Effects2D.spawn_damage_number(get_parent(), global_position + Vector2(0, -(1.2 + body_radius * 1.6) * Arena2D.PX), amount, damage_number_color)
	if health <= 0.0:
		die()


func _modify_incoming_damage(amount: float, _source: String, _is_poison: bool) -> float:
	return amount


func heal(amount: float) -> void:
	if is_dead:
		return
	health = minf(health + amount, max_health)
	health_changed.emit(health, max_health)


func apply_poison(dps: float, duration: float, source: String) -> void:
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
	Effects2D.spawn_sparks(get_parent(), global_position + Vector2(0, -0.6 * Arena2D.PX), Color(0.9, 0.15, 0.1), 14, 3.5, 0.12)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(0.01, 0.01), 0.3)
	tween.tween_callback(queue_free)


## Turns the unit to look at a point (pixels).
func face_towards(point: Vector2) -> void:
	var dir := point - global_position
	if dir.length_squared() > 1.0:
		facing = dir.normalized()
		if model and model.has_method("set_facing"):
			model.set_facing(facing)


## "push" = direction * strength, in meters per second (like 3D).
func apply_knockback(push: Vector2) -> void:
	_knockback += push * Arena2D.PX


func consume_knockback(delta: float) -> Vector2:
	var push := _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 40.0 * Arena2D.PX * delta)
	return push


func play_attack_animation(windup: float = 0.2) -> void:
	if model == null:
		return
	if model.has_method("play_attack"):
		model.play_attack(windup)
	else:
		var tween := model.create_tween()
		tween.tween_property(model, "position", facing * 0.4 * Arena2D.PX, 0.08)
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
	if other is Unit2D:
		other_radius = (other as Unit2D).body_radius
	return Arena2D.meters(global_position, other.global_position) - body_radius - other_radius
