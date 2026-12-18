extends Node3D
## Root script for Kasper's Trellis models (assets/trellis/figures/*.glb).
## Trellis models are statues: they have no skeleton, so they can't bend
## arms or legs. This script brings them to life by moving the whole body:
##   - walking: the body bobs up and down, sways side to side and leans forward
##   - standing still: slow breathing
##   - flying (hover_height > 0): floats and bobs in the air
##   - attacking (play_attack): leans back, then lunges forward
## The model itself sits in the child node "Body/Mesh". When the model gets a
## real skeleton with "idle"/"walk"/"attack" animations (assets/trellis/animated),
## this script plays those instead and only keeps the hover and a small lean.

## Movement speed (m/s) at which the walk cycle runs at normal speed.
@export var walk_reference_speed: float = 3.0
## Steps per second at walk_reference_speed.
@export var step_rate: float = 2.0
## How high the body bobs while walking (meters).
@export var bob_height: float = 0.08
## Side to side sway while walking (degrees).
@export var sway_degrees: float = 6.0
## Forward lean while walking (degrees).
@export var lean_degrees: float = 8.0
## Breathing while standing still (0.02 = 2 % taller and shorter).
@export var breathe_amount: float = 0.02
## Flyers: how high above the ground the body floats (0 = walks on the ground).
@export var hover_height: float = 0.0
@export var hover_bob: float = 0.15
## How far forward the attack lunge goes (meters).
@export var attack_lunge: float = 0.3
## Extra render layer for the figure. main.tscn has a "FigureLight" that only
## lights this layer, so figures stand out from the dark floor.
## Set to 0 to turn the extra light off for this figure.
@export_range(0, 20) var figure_light_layer: int = 2

## Seconds into the "attack" animation where the blow lands (skeleton models).
## The animation is sped up or slowed down so this moment matches the wind-up.
@export var attack_impact_time: float = 0.4
## Seconds into other one-shot animations (boss "attack_left", "slam", "roar")
## where the blow lands. Animations missing here use attack_impact_time.
@export var impact_times: Dictionary = {"slam": 0.95, "roar": 0.3}
## How fast a skeleton model blends between animations (seconds).
@export var blend_time: float = 0.2

var _time: float = 0.0
## AnimationPlayer from the .glb when the model has a skeleton (idle/walk/attack).
var _anim: AnimationPlayer
var _anim_attacking: bool = false
var _speed_blend: float = 0.0
## Smoothed movement speed (m/s). The walk/idle switch and the walk speed use
## this, so small pushes from the crowd don't make the figure flicker
## between walking and standing.
var _smooth_speed: float = 0.0
var _walking: bool = false
## PERFORMANCE: when true (demons), the skeleton animation is updated only
## every 2nd frame with 50+ demons alive and every 3rd frame with 100+.
## Nobody can see the difference in a crowd, but it saves a lot of work.
var anim_lod: bool = false
var _anim_lod_wait: float = 0.0
var _anim_lod_offset: int = 0
## 0 = no attack, goes negative while winding up (lean back), positive on the hit (lunge).
var _attack: float = 0.0
var _attack_tween: Tween

@onready var body: Node3D = $Body


func _ready() -> void:
	_anim = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim and not (_anim.has_animation("idle") and _anim.has_animation("walk")):
		_anim = null
	if _anim:
		for loop_name in ["idle", "walk"]:
			_anim.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
		_anim.animation_finished.connect(_on_animation_finished)
		_anim.play("idle")
		_anim.seek(randf() * _anim.current_animation_length, true)
		_anim_lod_offset = randi() % 6
	# Start at a random point so a horde doesn't move in perfect sync.
	_time = randf() * 10.0
	if figure_light_layer > 0:
		for mesh in find_children("*", "MeshInstance3D", true, false):
			if mesh.name != "ShadowBlob":
				mesh.set_layer_mask_value(figure_light_layer, true)


func _process(delta: float) -> void:
	var speed := 0.0
	var unit := get_parent() as CharacterBody3D
	if unit:
		speed = Vector2(unit.velocity.x, unit.velocity.z).length()
	var walk := clampf(speed / maxf(walk_reference_speed, 0.1), 0.0, 1.6)
	_speed_blend = lerpf(_speed_blend, walk, minf(delta * 8.0, 1.0))
	_time += delta * (1.0 + step_rate * _speed_blend)
	_smooth_speed = lerpf(_smooth_speed, speed, minf(delta * 10.0, 1.0))
	if _anim:
		_process_skeleton(_smooth_speed)
		_update_anim_lod(delta)
		return

	var step := sin(_time * PI)
	var y := hover_height
	if hover_height > 0.0:
		y += sin(_time * 1.3) * hover_bob
	y += absf(step) * bob_height * _speed_blend
	body.position = Vector3(0.0, y, maxf(_attack, 0.0) * attack_lunge)
	body.rotation = Vector3(
		deg_to_rad(lean_degrees * minf(_speed_blend, 1.0) + _attack * 22.0),
		0.0,
		deg_to_rad(step * sway_degrees * minf(_speed_blend, 1.0)))
	var breathe := sin(_time * 1.6) * breathe_amount * (1.0 - minf(_speed_blend, 1.0))
	body.scale = Vector3(1.0 - breathe * 0.5, 1.0 + breathe, 1.0 - breathe * 0.5)


## Skeleton models: the .glb animations do the arms and legs, so the body only
## floats (flyers) and leans a little into the movement.
func _process_skeleton(speed: float) -> void:
	var y := hover_height
	if hover_height > 0.0:
		y += sin(_time * 1.3) * hover_bob
	body.position = Vector3(0.0, y, 0.0)
	body.rotation = Vector3(deg_to_rad(lean_degrees * 0.5 * minf(_speed_blend, 1.0)), 0.0, 0.0)
	body.scale = Vector3.ONE
	if _anim_attacking:
		return
	# Start walking above 0.7 m/s, stop below 0.35 m/s (no flicker in between).
	if _walking and speed < 0.35:
		_walking = false
	elif not _walking and speed > 0.7:
		_walking = true
	if _walking:
		if _anim.current_animation != "walk":
			_anim.play("walk", blend_time)
		_anim.speed_scale = clampf(speed / maxf(walk_reference_speed, 0.1), 0.6, 2.2)
	else:
		if _anim.current_animation != "idle":
			_anim.play("idle", blend_time)
		_anim.speed_scale = 1.0


func _update_anim_lod(delta: float) -> void:
	if not anim_lod:
		return
	if _anim.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_anim_lod_wait += delta
	var crowd := Minion.all_alive(get_tree()).size()
	var step := 1 if crowd < 50 else (2 if crowd < 100 else 3)
	if (Engine.get_process_frames() + _anim_lod_offset) % step == 0:
		_anim.advance(_anim_lod_wait)
		_anim_lod_wait = 0.0


func _on_animation_finished(anim_name: StringName) -> void:
	# Any one-shot animation (attack, slam, roar ...) ends: back to idle/walk.
	if anim_name != &"idle" and anim_name != &"walk":
		_anim_attacking = false
		_anim.speed_scale = 1.0


## True when the model has a skeleton animation with this name.
func has_action(anim_name: String) -> bool:
	return _anim != null and _anim.has_animation(anim_name)


## Plays any one-shot animation ("attack", "attack_left", "slam", "roar" ...).
## "windup" is the time until the blow lands: the animation is sped up or
## slowed down so its impact_times moment matches it.
## Models without that animation do the normal attack instead.
func play_action(anim_name: String, windup: float = 0.25) -> void:
	if not has_action(anim_name):
		play_attack(windup)
		return
	var impact: float = impact_times.get(anim_name, attack_impact_time)
	_anim_attacking = true
	_anim.speed_scale = clampf(impact / maxf(windup, 0.05), 0.5, 4.0)
	_anim.play(anim_name, 0.08)
	_anim.seek(0.0, true)


## Called by the unit when it attacks. "windup" is the time until the hit lands.
func play_attack(windup: float = 0.25) -> void:
	if _anim and _anim.has_animation("attack"):
		_anim_attacking = true
		_anim.speed_scale = clampf(attack_impact_time / maxf(windup, 0.05), 0.6, 4.0)
		_anim.play("attack", 0.08)
		_anim.seek(0.0, true)
		return
	if _attack_tween:
		_attack_tween.kill()
	_attack_tween = create_tween()
	_attack_tween.tween_property(self, "_attack", -0.6, maxf(windup * 0.8, 0.04)).set_ease(Tween.EASE_OUT)
	_attack_tween.tween_property(self, "_attack", 1.0, 0.07).set_ease(Tween.EASE_IN)
	_attack_tween.tween_property(self, "_attack", 0.0, 0.25).set_ease(Tween.EASE_OUT)
