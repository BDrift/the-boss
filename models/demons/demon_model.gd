extends Node3D
## Root script for the Blender models (the .glb files in assets/models/).
## It plays the animations that were made in Blender:
##   "idle"   when the unit stands still,
##   "walk"   when it moves (played faster when the unit moves faster),
##   "attack" when the unit calls play_attack(windup).
## The Blender source scripts are in the blender/ folder.

## Movement speed (m/s) at which "walk" plays at normal speed.
@export var walk_reference_speed: float = 3.0
## Seconds into the "attack" animation where the blow lands. The animation is
## sped up or slowed down so this moment matches the game's wind-up time.
@export var attack_impact_time: float = 0.5
## How fast the model blends between animations (seconds).
@export var blend_time: float = 0.2

var _anim: AnimationPlayer
var _attacking: bool = false


func _ready() -> void:
	_anim = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim == null:
		return
	for loop_name in ["idle", "walk"]:
		if _anim.has_animation(loop_name):
			_anim.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
	_anim.animation_finished.connect(_on_animation_finished)
	if _anim.has_animation("idle"):
		_anim.play("idle")
		# Start at a random point so a horde doesn't move in perfect sync.
		_anim.seek(randf() * _anim.current_animation_length, true)


func _process(_delta: float) -> void:
	if _anim == null or _attacking:
		return
	var speed := 0.0
	var body := get_parent() as CharacterBody3D
	if body:
		speed = Vector2(body.velocity.x, body.velocity.z).length()
	if speed > 0.25 and _anim.has_animation("walk"):
		if _anim.current_animation != "walk":
			_anim.play("walk", blend_time)
		_anim.speed_scale = clampf(speed / walk_reference_speed, 0.6, 2.2)
	elif _anim.has_animation("idle"):
		if _anim.current_animation != "idle":
			_anim.play("idle", blend_time)
		_anim.speed_scale = 1.0


## Called by the unit when it attacks. "windup" is the time until the hit lands.
func play_attack(windup: float = 0.25) -> void:
	if _anim == null or not _anim.has_animation("attack"):
		return
	_attacking = true
	_anim.speed_scale = clampf(attack_impact_time / maxf(windup, 0.05), 0.6, 4.0)
	_anim.play("attack", 0.08)
	_anim.seek(0.0, true)


func _on_animation_finished(anim_name: StringName) -> void:
	if anim_name == &"attack":
		_attacking = false
		_anim.speed_scale = 1.0
