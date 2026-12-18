class_name DemonBolt
extends Node2D
## A fireball thrown by a Fire Spitter. Flies towards where the hero WAS
## (so a moving hero can run out of the way), and burns him if it hits.

var damage: float = 6.0
var source: String = "spitter"
var burn_dps: float = 0.0
var speed: float = 11.0  # meters per second
var _dir: Vector2 = Vector2.RIGHT
var _life: float = 2.0
var _time: float = 0.0


## "from" and "at" are positions in pixels.
static func shoot(parent: Node, from: Vector2, at: Vector2, dmg: float, src: String, burn: float = 0.0) -> void:
	var bolt := DemonBolt.new()
	bolt.damage = dmg
	bolt.source = src
	bolt.burn_dps = burn
	bolt.z_index = 40
	bolt._dir = (at - from).normalized()
	parent.add_child(bolt)
	bolt.global_position = from


func _draw() -> void:
	var flicker := 1.0 + 0.2 * sin(_time * 40.0)
	draw_circle(Vector2.ZERO, 11.0 * flicker, Color(1.0, 0.35, 0.05, 0.45))
	draw_circle(Vector2.ZERO, 7.0, Color(1.0, 0.65, 0.15))
	draw_circle(Vector2.ZERO, 3.5, Color(1.0, 0.95, 0.6))
	draw_line(Vector2.ZERO, -_dir * 22.0, Color(1.0, 0.4, 0.05, 0.5), 6.0)


func _physics_process(delta: float) -> void:
	_time += delta
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	global_position += _dir * speed * Arena.PX * delta
	queue_redraw()
	for node in get_tree().get_nodes_in_group("hero"):
		var hero := node as Unit
		if hero.is_dead:
			continue
		if Arena.meters(global_position, hero.global_position + Vector2(0, -0.5 * Arena.PX)) < hero.body_radius + 0.4:
			hero.take_damage(damage, source)
			if burn_dps > 0.0:
				hero.apply_poison(burn_dps, 3.0, source)
			Effects.spawn_sparks(get_parent(), global_position, Color(1.0, 0.5, 0.1), 12, 4.0, 0.1)
			queue_free()
			return
