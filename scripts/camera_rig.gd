extends Camera3D
## Follows the action in the big arena (attached to the Camera3D in main.tscn).
## - Planning: follows the hero (pulled a little towards the horde).
## - Hordes and boss fight: follows YOU, the boss (pulled a little towards
##   the hero so you can see who you fight). Zoomed out a bit in the horde
##   phase to see the swarm.
## The camera keeps the angle it has in the scene; only its position moves.

## How fast the camera catches up (higher = snappier).
@export var follow_speed: float = 4.0
## How much the camera is pulled towards the horde (0 = only the hero).
@export var horde_pull: float = 0.3
## How much the camera is pulled towards the hero in the boss fight (0 = only the boss).
@export var hero_pull: float = 0.2
## Extra distance in the horde phase (1.0 = normal, 1.2 = 20 % further away).
@export var horde_zoom: float = 1.18
## Keeps the camera from showing too much outside the walls.
@export var edge_margin := Vector2(12.0, 7.0)
## Screen shake: biggest sideways jolt in meters, and how fast it calms down.
@export var shake_max_offset: float = 1.2
@export var shake_decay: float = 3.0

## Screen shake amount (0 - 1). Effects.shake_camera() adds to it. Several
## hits at once add up, but never more than 1.
var trauma: float = 0.0
var _shake_time: float = 0.0

var _game: Node
## The ground point the camera looks at, and the offset from it to the camera.
var _focus: Vector3 = Vector3.ZERO
var _offset: Vector3
var _zoom: float = 1.0
## Short zoom-in "punch" (landing, rage full). Fades back to 0 by itself.
var _zoom_punch: float = 0.0
## Directional kick (Effects.kick_camera): offset + speed of a small spring.
var _kick: Vector2 = Vector2.ZERO
var _kick_speed: Vector2 = Vector2.ZERO
## How stiff the kick spring is and how fast it calms down.
@export var kick_stiffness: float = 260.0
@export var kick_damping: float = 22.0


func _ready() -> void:
	# Keep following while the game is paused (planning screen).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_game = get_parent()
	# Where does the camera look at the ground right now? That gives the offset.
	var forward := -global_transform.basis.z
	var t := -global_position.y / forward.y
	_focus = global_position + forward * t
	_offset = global_position - _focus


func _process(delta: float) -> void:
	var goal := _goal_point()
	var goal_zoom := horde_zoom if _game.phase == _game.Phase.HORDES else 1.0
	var weight := 1.0 - exp(-follow_speed * delta)
	_focus = _focus.lerp(goal, weight)
	_zoom = lerpf(_zoom, goal_zoom, weight)
	_zoom_punch = move_toward(_zoom_punch, 0.0, delta * 0.6)
	global_position = _focus + _offset * _zoom * (1.0 - _zoom_punch)
	_update_shake(delta)


## Zooms in at once by "amount" (0.15 = 15 % closer), then eases back out.
func punch_zoom(amount: float) -> void:
	_zoom_punch = clampf(maxf(_zoom_punch, amount), 0.0, 0.5)


## Jolts the view in a world direction (on the ground), then springs back.
func kick(direction: Vector3, amount: float) -> void:
	direction.y = 0.0
	if direction.length() < 0.01:
		return
	direction = direction.normalized()
	var right := global_transform.basis.x
	var ahead := -global_transform.basis.z
	ahead.y = 0.0
	var screen := Vector2(direction.dot(right), direction.dot(ahead.normalized()))
	_kick_speed += screen * amount * 14.0


## Adds screen shake (0 - 1). Called by Effects.shake_camera().
func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func _update_shake(delta: float) -> void:
	# The kick spring (real time, so it also moves during hit-stop).
	var dt := minf(delta / maxf(Engine.time_scale / maxf(Effects.base_time_scale, 0.01), 0.05), 0.05)
	_kick_speed += (-_kick * kick_stiffness - _kick_speed * kick_damping) * dt
	_kick += _kick_speed * dt
	if trauma <= 0.0:
		h_offset = _kick.x
		v_offset = _kick.y
		return
	# Squared, so small hits are gentle and big hits really kick.
	var strength := trauma * trauma * shake_max_offset
	_shake_time += delta * 40.0
	h_offset = sin(_shake_time * 1.13) * cos(_shake_time * 0.71) * strength + _kick.x
	v_offset = sin(_shake_time * 0.97 + 1.7) * strength + _kick.y
	trauma = maxf(trauma - shake_decay * delta, 0.0)


## Snaps the camera to the goal at once (used when a new round starts).
func snap() -> void:
	_focus = _goal_point()
	global_position = _focus + _offset * _zoom


func _goal_point() -> Vector3:
	var boss: Boss = _game.boss
	var hero: Hero = _game.hero if is_instance_valid(_game.hero) else null
	var goal := _focus
	# The camera follows YOU (the boss) in both forms, pulled a little towards the hero.
	if boss.in_arena or boss.normal_form:
		goal = boss.global_position
		if hero and not hero.is_dead:
			goal = goal.lerp(hero.global_position, hero_pull)
	elif hero:
		goal = hero.global_position
		var horde := _horde_center(hero.global_position, 14.0)
		if horde != Vector3.INF:
			goal = goal.lerp(horde, horde_pull)
	goal.y = 0.0
	# Stay inside the arena (the walls are about edge_margin from the screen edge).
	var half := Arena.ARENA_HALF_SIZE
	goal.x = clampf(goal.x, -half.x + edge_margin.x, half.x - edge_margin.x)
	goal.z = clampf(goal.z, -half.y + edge_margin.y, half.y - edge_margin.y + 1.0)
	return goal


## Middle point of the troops within "radius" of "around" (INF if none).
func _horde_center(around: Vector3, radius: float) -> Vector3:
	var sum := Vector3.ZERO
	var count := 0
	for node in get_tree().get_nodes_in_group("minions"):
		var minion := node as Minion
		if minion.is_dead or minion.global_position.distance_to(around) > radius:
			continue
		sum += minion.global_position
		count += 1
	return sum / count if count > 0 else Vector3.INF
