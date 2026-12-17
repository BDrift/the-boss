extends Node3D
## Simple code animation for the PLACEHOLDER models (no Blender animations needed).
## It is attached to the root of each model scene in this folder and moves
## named child nodes: wings flap, legs and arms swing while walking, the body
## breathes, the tail sways and flyers bob up and down.
##
## When you replace a placeholder with your own .glb model, this script goes
## away together with the placeholder. Use an AnimationPlayer from Blender instead.
## (Units call play_attack() on their model if it exists, so you can add that
## function to your own model script to trigger an attack animation.)

## Names of child nodes to animate. Missing names are simply ignored.
@export var body_name: String = "Body"
@export var wing_names: PackedStringArray = []
@export var arm_names: PackedStringArray = []
@export var leg_names: PackedStringArray = []
@export var tail_name: String = "Tail"
@export var head_name: String = "Head"

@export var flap_speed: float = 6.0
@export var flap_amount: float = 0.5
@export var walk_speed: float = 9.0
@export var walk_amount: float = 0.5
@export var breath_amount: float = 0.03
## Up/down bobbing for flying creatures (meters).
@export var hover_amount: float = 0.0

var _time: float = 0.0
var _walk_blend: float = 0.0
var _attacking: bool = false
var _body: Node3D
var _tail: Node3D
var _head: Node3D
var _wings: Array[Node3D] = []
var _body_base_y: float = 0.0
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []


func _ready() -> void:
	_time = randf() * 10.0  # So not every creature moves in sync.
	_body = get_node_or_null(body_name)
	if _body:
		_body_base_y = _body.position.y
	_tail = get_node_or_null(tail_name)
	_head = get_node_or_null(head_name)
	for n in wing_names:
		_add(_wings, n)
	for n in arm_names:
		_add(_arms, n)
	for n in leg_names:
		_add(_legs, n)


func _add(list: Array[Node3D], node_name: String) -> void:
	var node := get_node_or_null(node_name) as Node3D
	if node:
		list.append(node)


func _process(delta: float) -> void:
	_time += delta
	# How fast is our unit moving? (the model's parent is the CharacterBody3D)
	var speed := 0.0
	var body := get_parent() as CharacterBody3D
	if body:
		speed = Vector2(body.velocity.x, body.velocity.z).length()
	_walk_blend = lerpf(_walk_blend, clampf(speed / 3.0, 0.0, 1.0), minf(delta * 8.0, 1.0))

	if _body:
		var b := 1.0 + sin(_time * 2.2) * breath_amount
		_body.scale = Vector3(b, 1.0 / b, b)
	if hover_amount > 0.0 and _body:
		_body.position.y = _body_base_y + sin(_time * 3.0) * hover_amount
	for wing in _wings:
		var side := signf(wing.position.x) if wing.position.x != 0.0 else 1.0
		wing.rotation.z = side * sin(_time * flap_speed) * flap_amount
		wing.rotation.y = side * -0.2 * sin(_time * flap_speed + 1.0) * flap_amount
	var step := sin(_time * walk_speed) * walk_amount * _walk_blend
	for i in _legs.size():
		_legs[i].rotation.x = step * (1.0 if i % 2 == 0 else -1.0)
	if not _attacking:
		for i in _arms.size():
			var idle := sin(_time * 1.7 + i) * 0.06
			_arms[i].rotation.x = idle - step * 0.8 * (1.0 if i % 2 == 0 else -1.0)
	if _tail:
		_tail.rotation.y = sin(_time * 2.0) * 0.35
	if _head:
		_head.rotation.x = sin(_time * 1.3) * 0.05


## Arms swing up and smash down (used for the boss slam and creature attacks).
func play_attack(windup: float = 0.25) -> void:
	if _arms.is_empty() or _attacking:
		return
	_attacking = true
	var tween := create_tween().set_parallel(true)
	for arm in _arms:
		tween.tween_property(arm, "rotation:x", -2.2, windup * 0.8).set_trans(Tween.TRANS_BACK)
	tween.chain()
	for arm in _arms:
		tween.parallel().tween_property(arm, "rotation:x", 0.6, 0.1)
	tween.chain().tween_interval(0.15)
	tween.chain()
	for arm in _arms:
		tween.parallel().tween_property(arm, "rotation:x", 0.0, 0.25)
	tween.chain().tween_callback(func(): _attacking = false)
