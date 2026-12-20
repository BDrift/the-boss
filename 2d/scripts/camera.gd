extends Camera2D
## Follows the action in the big arena (attached to the Camera2D in main.tscn).
## - Planning and hordes: follows the hero (pulled a little towards the horde
##   fighting him, and zoomed out a bit to see the swarm).
## - Boss fight: follows the boss (pulled a little towards the hero).

@export var follow_speed: float = 4.0
@export var horde_pull: float = 0.3
@export var hero_pull: float = 0.35
## Zoom out during the fight (1.12 = see 12 % more).
@export var fight_zoom: float = 1.12
## Zoom out in the horde phase (1.18 = see 18 % more).
@export var horde_zoom: float = 1.18
## Normal zoom (1 = one pixel per pixel).
@export var base_zoom: float = 1.25
## Boss fight: the camera looks a little ahead, towards where you aim and walk.
## look_ahead = share of the aim vector, capped at look_ahead_max meters.
@export var look_ahead: float = 0.18
@export var look_ahead_max: float = 3.5
## Seconds of walking the camera leads by.
@export var velocity_lead: float = 0.25
## How fast the look-ahead itself moves (lower = calmer, never twitchy with the mouse).
@export var look_ahead_speed: float = 2.5

var _game: Node
var _zoom_out: float = 1.0
var _look: Vector2 = Vector2.ZERO
## Extra zoom for a quick "punch" (Effects.zoom_punch), 0 = none.
var punch: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_game = get_parent()
	var half := Arena.half_size()
	var margin := 3.0 * Arena.PX
	limit_left = int(-half.x - margin)
	limit_right = int(half.x + margin)
	limit_top = int(-half.y - margin)
	limit_bottom = int(half.y + margin)


func _process(delta: float) -> void:
	var goal := _goal_point()
	# The fight: zoomed out a little, so you see the horde around you and the hero.
	var goal_zoom := fight_zoom if _game.phase == _game.Phase.BOSS else 1.0
	var weight := 1.0 - exp(-follow_speed * delta)
	_look = _look.lerp(_look_target(), 1.0 - exp(-look_ahead_speed * delta))
	global_position = global_position.lerp(goal + _look, weight)
	_zoom_out = lerpf(_zoom_out, goal_zoom, weight)
	zoom = Vector2.ONE * base_zoom / _zoom_out * (1.0 + punch)


func snap() -> void:
	_look = Vector2.ZERO
	global_position = _goal_point()
	reset_smoothing()


func _goal_point() -> Vector2:
	var boss: Boss = _game.boss
	var hero: Hero = _game.hero if is_instance_valid(_game.hero) else null
	var goal := global_position
	if _game.phase == _game.Phase.BOSS and boss.in_arena:
		goal = boss.global_position
		if hero and not hero.is_dead:
			goal = goal.lerp(hero.global_position, hero_pull)
	elif hero:
		goal = hero.global_position
		var horde := _horde_center(hero.global_position, 14.0 * Arena.PX)
		if horde != Vector2.INF:
			goal = goal.lerp(horde, horde_pull)
		# Horde: also lean towards the boss on the sideline, so you see him walk.
		if _game.phase == _game.Phase.HORDES and boss.on_sideline:
			goal = goal.lerp(boss.global_position, 0.3)
	return goal


## Where the camera leads to in the boss fight: towards the aim point and the walk direction.
func _look_target() -> Vector2:
	var boss: Boss = _game.boss
	if _game.phase != _game.Phase.BOSS or boss == null or not boss.in_arena or boss.is_dead:
		return Vector2.ZERO
	var aim := (boss.aim_point - boss.global_position) * look_ahead
	var lead := boss.velocity * velocity_lead
	return (aim + lead).limit_length(look_ahead_max * Arena.PX)


func _horde_center(around: Vector2, radius: float) -> Vector2:
	var sum := Vector2.ZERO
	var count := 0
	for node in get_tree().get_nodes_in_group("minions"):
		var minion := node as Minion
		if minion.is_dead or minion.global_position.distance_to(around) > radius:
			continue
		sum += minion.global_position
		count += 1
	return sum / count if count > 0 else Vector2.INF
