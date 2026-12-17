extends Camera3D
## Follows the action in the big arena (attached to the Camera3D in main.tscn).
## - Planning and hordes: follows the hero (pulled a little towards the
##   horde that is fighting him, and zoomed out a bit to see the swarm).
## - Boss fight: follows the boss (pulled a little towards the hero so you
##   can see who you fight).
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

var _game: Node
## The ground point the camera looks at, and the offset from it to the camera.
var _focus: Vector3 = Vector3.ZERO
var _offset: Vector3
var _zoom: float = 1.0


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
	global_position = _focus + _offset * _zoom


## Snaps the camera to the goal at once (used when a new round starts).
func snap() -> void:
	_focus = _goal_point()
	global_position = _focus + _offset * _zoom


func _goal_point() -> Vector3:
	var boss: Boss = _game.boss
	var hero: Hero = _game.hero if is_instance_valid(_game.hero) else null
	var goal := _focus
	if _game.phase == _game.Phase.BOSS and boss.in_arena:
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
