class_name Boss
extends Unit
## The player: a big, slow demon.
## The boss is NOT in the arena at the start of a round. He waits while his
## troops (the hordes) wear the hero down, then jumps in (jump_in()).
## Once in the arena:
## - WASD moves, the mouse aims.
## - Left click = ground slam (area damage in front of the boss, with a cooldown).
## - Keys 1-4 = summon troops with leftover mana (mana refills slowly).

signal mana_changed(current: float, maximum: float)
## Sent when a slam starts winding up, so the hero can try to dodge it.
signal slam_started(center: Vector3, radius: float)
## Sent when the boss lands in the arena after jumping in.
signal landed

@export_group("Movement")
@export var move_speed: float = 4.0

@export_group("Ground slam")
@export var slam_damage: float = 35.0
@export var slam_radius: float = 3.0
## How far in front of the boss the slam lands.
@export var slam_reach: float = 2.2
@export var slam_cooldown: float = 1.6
## Short delay before the slam hits (gives the hero a chance to dodge).
@export var slam_windup: float = 0.35

@export_group("Jump in")
## Damage and radius of the big landing slam when the boss jumps into the arena.
@export var landing_damage: float = 50.0
@export var landing_radius: float = 4.0

@export_group("Mana")
@export var max_mana: float = 100.0
@export var mana_regen: float = 6.0  # mana per second

# ---- Upgrade bonuses (changed by upgrades.gd between rounds) ----
var minion_health_mult: float = 1.0
var minion_damage_mult: float = 1.0
var minion_cost_mult: float = 1.0
var extra_imps: int = 0
var minion_poison_mult: float = 1.0
var brute_health_mult: float = 1.0
var gargoyle_damage_mult: float = 1.0

var mana: float = 0.0
## False while the boss waits outside (planning and horde phases).
var in_arena: bool = false
## Where the mouse points on the ground.
var aim_point: Vector3 = Vector3.ZERO
## Set to true by the automatic test (scripts/debug/autotest.gd) so it can steer.
var controlled_by_ai: bool = false
## Movement input used when controlled_by_ai is true.
var ai_move_input: Vector2 = Vector2.ZERO

var _slam_cooldown_left: float = 0.0
var _stun_left: float = 0.0
var _is_slamming: bool = false

## Where new minions are added (the "Units" node in main.tscn).
@onready var _units_parent: Node = get_parent()


func _ready() -> void:
	super()
	add_to_group("boss")
	mana = max_mana
	leave_arena()


func _physics_process(delta: float) -> void:
	if is_dead or not in_arena:
		return
	update_status_effects(delta)

	# Mana refills slowly.
	if mana < max_mana:
		mana = minf(mana + mana_regen * delta, max_mana)
		mana_changed.emit(mana, max_mana)
	_slam_cooldown_left = maxf(_slam_cooldown_left - delta, 0.0)

	# Stunned (the hero parried us): can't move or attack.
	if _stun_left > 0.0:
		_stun_left -= delta
		velocity = Vector3.ZERO
		return

	if not controlled_by_ai:
		aim_point = get_mouse_ground_point()
	face_towards(aim_point)

	# Read WASD. The camera looks "north" (towards -Z), so up on the keyboard = -Z.
	var input := ai_move_input
	if not controlled_by_ai:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var speed := move_speed
	if _is_slamming:
		speed *= 0.3  # The boss slows down while slamming.
	velocity = Vector3(input.x, 0.0, input.y) * speed
	move_and_slide()
	global_position = Arena.clamp_position(global_position, body_radius)


func _unhandled_input(event: InputEvent) -> void:
	if is_dead or controlled_by_ai or not in_arena:
		return
	if event.is_action_pressed("attack"):
		try_slam()
	for i in MinionData.ORDER.size():
		if event.is_action_pressed("summon_%d" % (i + 1)):
			try_summon(MinionData.ORDER[i])


# ---------------------------------------------------------------- Entering / leaving

## Hides the boss (he waits outside while his hordes fight).
func leave_arena() -> void:
	in_arena = false
	visible = false
	collision_layer = 0
	velocity = Vector3.ZERO


## The boss leaps into the arena and lands at "target" with a big slam.
## Sends "landed" when he hits the ground.
func jump_in(target: Vector3) -> void:
	target = Arena.clamp_position(target, body_radius)
	global_position = target + Vector3(0, 16, 0)
	aim_point = target + Vector3(0, 0, -1)
	visible = true
	Effects.spawn_ring(_units_parent, target, landing_radius, Color(1, 0.2, 0.05, 0.35), 0.7)
	var tween := create_tween()
	tween.tween_property(self, "global_position", target, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished
	in_arena = true
	collision_layer = 2
	_slam_cooldown_left = 0.5
	Effects.spawn_ring(_units_parent, target, landing_radius, Color(1, 0.5, 0.1, 0.9), 0.6)
	Effects.spawn_text(_units_parent, target + Vector3(0, 4, 0), "THE BOSS ARRIVES", Color(1, 0.4, 0.2), 80)
	Effects.shake_camera(get_viewport(), 0.5, 0.6)
	Effects.spawn_sparks(_units_parent, target + Vector3(0, 0.2, 0), Color(1.0, 0.4, 0.1), 70, 10.0, 0.18)
	if model:
		model.scale = Vector3(1.25, 0.7, 1.25)
		model.create_tween().tween_property(model, "scale", Vector3.ONE, 0.3)
	_damage_heroes_in_circle(target, landing_radius, landing_damage)
	landed.emit()


# ---------------------------------------------------------------- Ground slam

func can_slam() -> bool:
	return _slam_cooldown_left <= 0.0 and not _is_slamming and _stun_left <= 0.0 and not is_dead


## 0 = ready, 1 = just used. Used by the HUD.
func get_slam_cooldown_ratio() -> float:
	return _slam_cooldown_left / slam_cooldown


func get_slam_center() -> Vector3:
	var forward := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	return global_position + forward * slam_reach


func try_slam() -> void:
	if not can_slam():
		return
	_is_slamming = true
	_slam_cooldown_left = slam_cooldown
	var center := get_slam_center()
	slam_started.emit(center, slam_radius)
	# Warning circle on the ground while winding up.
	Effects.spawn_ring(_units_parent, center, slam_radius, Color(1, 0.3, 0.1, 0.25), slam_windup)
	if model and model.has_method("play_attack"):
		model.play_attack(slam_windup)
	elif model:
		var tween := model.create_tween()
		tween.tween_property(model, "position:y", 0.6, slam_windup * 0.7)
		tween.tween_property(model, "position:y", 0.0, slam_windup * 0.3)
	await get_tree().create_timer(slam_windup, false).timeout
	_is_slamming = false
	if is_dead:
		return
	# The slam lands where we were aiming when it started? No: it lands in front
	# of the boss right now, so turning during the windup moves it.
	center = get_slam_center()
	Effects.spawn_ring(_units_parent, center, slam_radius, Color(1, 0.5, 0.1, 0.8), 0.35)
	Effects.shake_camera(get_viewport(), 0.15, 0.2)
	Effects.spawn_sparks(_units_parent, center + Vector3(0, 0.2, 0), Color(1.0, 0.5, 0.15), 28, 7.0, 0.14)
	_damage_heroes_in_circle(center, slam_radius, slam_damage)


func _damage_heroes_in_circle(center: Vector3, radius: float, amount: float) -> void:
	for hero in get_tree().get_nodes_in_group("hero"):
		var unit := hero as Unit
		var dist := Vector2(unit.global_position.x - center.x, unit.global_position.z - center.z).length()
		if dist <= radius + unit.body_radius:
			unit.take_damage(amount, "boss")


## Called by the hero's shield when he parries a slam.
func stun(duration: float) -> void:
	_stun_left = maxf(_stun_left, duration)
	Effects.spawn_text(_units_parent, global_position + Vector3(0, 3.5, 0), "STUNNED", Color(1, 1, 0.4))


# ---------------------------------------------------------------- Minions

func get_minion_cost(minion_type: String) -> float:
	return roundf(MinionData.INFO[minion_type]["cost"] * minion_cost_mult)


## Summons troops next to the boss during the boss fight (keys 1-4), paid with mana.
func try_summon(minion_type: String) -> bool:
	if is_dead or not in_arena or not MinionData.INFO.has(minion_type):
		return false
	var cost := get_minion_cost(minion_type)
	if mana < cost:
		return false
	mana -= cost
	mana_changed.emit(mana, max_mana)
	# Troops appear between the boss and the mouse.
	var forward := (aim_point - global_position)
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.1 else Vector3.FORWARD
	spawn_troops(minion_type, global_position + forward * (body_radius + 1.2))
	return true


## Puts one "pack" of a troop type into the arena around "center"
## (3 imps, 1 brute, ...). Used both for summoning and by the wave manager.
func spawn_troops(minion_type: String, center: Vector3) -> Array[Minion]:
	var info: Dictionary = MinionData.INFO[minion_type]
	var count: int = info["count"]
	if minion_type == "imp":
		count += extra_imps
	var scene: PackedScene = load(info["scene"])
	var spawned: Array[Minion] = []
	for i in count:
		var minion: Minion = scene.instantiate()
		var offset := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
		_units_parent.add_child(minion)
		minion.global_position = Arena.clamp_position(center + offset)
		minion.apply_boss_bonuses(self)
		Effects.spawn_ring(_units_parent, minion.global_position, 0.7, info["color"] * Color(1, 1, 1, 0.6), 0.4)
		spawned.append(minion)
	return spawned


# ---------------------------------------------------------------- Helpers

## Finds the point on the ground (y = 0) that is under the mouse cursor.
func get_mouse_ground_point() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return aim_point
	var mouse := get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(mouse)
	var dir := camera.project_ray_normal(mouse)
	var hit = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
	if hit == null:
		return aim_point
	return hit


func _on_death() -> void:
	# The boss falls over instead of shrinking away.
	collision_layer = 0
	var tween := create_tween()
	tween.tween_property(self, "rotation:x", -PI / 2.0, 0.6)
