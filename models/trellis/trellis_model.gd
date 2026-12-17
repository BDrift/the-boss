extends Node3D
## Root script for Kasper's Trellis models (assets/trellis/figures/*.glb).
## Trellis models are statues: they have no skeleton, so they can't bend
## arms or legs. This script brings them to life by moving the whole body:
##   - walking: the body bobs up and down, sways side to side and leans forward
##   - standing still: slow breathing
##   - flying (hover_height > 0): floats and bobs in the air
##   - attacking (play_attack): leans back, then lunges forward
## The model itself sits in the child node "Body/Mesh". When the model gets a
## real skeleton with "idle"/"walk"/"attack" animations later (e.g. from
## Mixamo), use models/demons/demon_model.gd on the root instead.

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

var _time: float = 0.0
var _speed_blend: float = 0.0
## 0 = no attack, goes negative while winding up (lean back), positive on the hit (lunge).
var _attack: float = 0.0
var _attack_tween: Tween

@onready var body: Node3D = $Body


func _ready() -> void:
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


## Called by the unit when it attacks. "windup" is the time until the hit lands.
func play_attack(windup: float = 0.25) -> void:
	if _attack_tween:
		_attack_tween.kill()
	_attack_tween = create_tween()
	_attack_tween.tween_property(self, "_attack", -0.6, maxf(windup * 0.8, 0.04)).set_ease(Tween.EASE_OUT)
	_attack_tween.tween_property(self, "_attack", 1.0, 0.07).set_ease(Tween.EASE_IN)
	_attack_tween.tween_property(self, "_attack", 0.0, 0.25).set_ease(Tween.EASE_OUT)
