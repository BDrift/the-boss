class_name Companion
extends Unit
## ELITE ROUNDS: the hero brings ONE companion (every 5th round, see
## ProgressionList.ELITE_EVERY). There are two kinds:
##   priest  stays behind the hero and heals him. When demons crowd her she
##           pushes them away with a holy nova.
##   archer  keeps her distance and shoots arrows: flyers and elites first.
## Demons and the boss can attack her. Kill her first, or let her be!
## She is made in code (the hero's model, smaller and tinted), so she needs
## no scene file.

const MODEL_SCENE := preload("res://models/trellis/hero.tscn")

## Settings for each kind. "power" from the Hero's Oath scales health, heal and damage.
const KINDS := {
	"priest": {
		"title": "Priest",
		"color": Color(1.0, 0.9, 0.45),
		"health": 0.28,          # of the hero's max health
		"speed": 5.0,
		"follow_distance": 3.5,  # stays this far behind the hero
		"heal": 0.015,           # of the hero's max health per heal
		"heal_every": 3.0,       # seconds
		"nova_damage": 0.8,      # x hero damage
		"nova_radius": 3.2,
		"nova_every": 6.0,
	},
	"archer": {
		"title": "Archer",
		"color": Color(0.45, 1.0, 0.5),
		"health": 0.22,
		"speed": 5.6,
		"follow_distance": 6.0,
		"arrow_damage": 0.7,     # x hero damage
		"arrow_every": 0.55,
		"arrow_range": 15.0,
	},
}

var kind: String = "priest"
var hero: Hero
## 1.0 normally; the Hero's Oath "Oath of Fellowship" makes it bigger.
var power: float = 1.0

var _cooldown: float = 1.0
var _nova_cooldown: float = 3.0
var _side: float = 1.0


## Makes a companion of this kind next to the hero and adds it to "parent".
static func create(parent: Node, kind_name: String, the_hero: Hero, power_mult: float) -> Companion:
	var c := Companion.new()
	c.kind = kind_name
	c.hero = the_hero
	c.power = power_mult
	c.name = KINDS[kind_name]["title"]
	c.collision_layer = 4
	c.collision_mask = 3
	c.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	c.body_radius = 0.4
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.6
	shape.shape = capsule
	shape.position.y = 0.8
	c.add_child(shape)
	var model := MODEL_SCENE.instantiate()
	model.name = "Model"
	model.scale = Vector3.ONE * 0.82
	c.add_child(model)
	c.max_health = the_hero.max_health * float(KINDS[kind_name]["health"]) * power_mult
	parent.add_child(c)
	c.global_position = the_hero.global_position + Vector3(randf_range(-2, 2), 0, -2.5)
	return c


func _ready() -> void:
	super()
	add_to_group("hero_side")
	add_to_group("companions")
	base_model_scale = 0.82
	damage_number_color = Color(1, 0.55, 0.45)
	_side = 1.0 if randf() < 0.5 else -1.0
	_tint_model()
	_add_name_tag()


## A see-through colored layer over the hero's model, a glow and a ring
## under her feet, so you can tell her apart from the hero at a glance.
func _tint_model() -> void:
	var color: Color = KINDS[kind]["color"]
	var overlay := StandardMaterial3D.new()
	overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay.albedo_color = Color(color.r, color.g, color.b, 0.45)
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.name != "ShadowBlob":
			(mesh as MeshInstance3D).material_overlay = overlay
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.4
	light.omni_range = 3.0
	light.position.y = 1.4
	add_child(light)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.68
	ring.mesh = torus
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = color
	ring.material_override = ring_mat
	ring.position.y = 0.05
	ring.scale = Vector3(1, 0.2, 1)
	add_child(ring)


func _add_name_tag() -> void:
	var tag := Label3D.new()
	tag.text = String(KINDS[kind]["title"]).to_upper()
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.font_size = 56
	tag.pixel_size = 0.008
	tag.outline_size = 14
	tag.modulate = KINDS[kind]["color"]
	tag.position.y = 2.3
	add_child(tag)
	ScreenLabel.mirror(tag, 0.45)


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	update_status_effects(delta)
	_cooldown -= delta
	_nova_cooldown -= delta
	var desired := Vector3.ZERO
	if is_instance_valid(hero) and not hero.is_dead and hero.active:
		desired = _follow_hero()
		if kind == "priest":
			_priest_work()
		else:
			_archer_work()
	velocity = desired + consume_knockback(delta)
	if slow_amount > 0.0:
		velocity *= 1.0 - slow_amount
	move_and_slide()
	global_position = Arena.clamp_position(global_position, body_radius)


## Stays behind the hero, on the side away from the nearest danger.
func _follow_hero() -> Vector3:
	var info: Dictionary = KINDS[kind]
	var danger := _nearest_danger()
	var away := Vector3(0, 0, 1)
	if danger:
		away = hero.global_position - danger.global_position
		away.y = 0.0
		if away.length_squared() < 0.01:
			away = Vector3(0, 0, 1)
	away = away.normalized()
	# A little to one side, so she does not stand exactly behind him.
	var side := away.cross(Vector3.UP) * _side * 0.4
	var goal := hero.global_position + (away + side).normalized() * float(info["follow_distance"])
	var to_goal := goal - global_position
	to_goal.y = 0.0
	if to_goal.length() < 0.6:
		if danger:
			face_towards(danger.global_position)
		return Vector3.ZERO
	face_towards(global_position + to_goal)
	return to_goal.normalized() * float(info["speed"]) * minf(to_goal.length() / 1.5, 1.0)


## The boss if he is in the arena, otherwise the closest demon to the hero.
func _nearest_danger() -> Node3D:
	var boss := get_tree().get_first_node_in_group("boss") as Boss
	if boss and boss.in_arena and not boss.is_dead:
		return boss
	var best: Node3D = null
	var best_dist := 1e9
	for minion in Minion.all_alive(get_tree()):
		var d := minion.global_position.distance_squared_to(hero.global_position)
		if d < best_dist:
			best_dist = d
			best = minion
	return best


func _priest_work() -> void:
	var info: Dictionary = KINDS[kind]
	if _cooldown <= 0.0 and hero.health < hero.max_health * 0.95:
		_cooldown = float(info["heal_every"])
		hero.heal(hero.max_health * float(info["heal"]) * power)
		play_attack_animation(0.15)
		Effects.spawn_sparks(get_parent(), hero.global_position + Vector3(0, 1.2, 0), info["color"], 14, 3.0, 0.08)
		Effects.spawn_ring(get_parent(), hero.global_position + Vector3(0, 0.1, 0), 1.2, Color(1, 0.95, 0.5, 0.7), 0.5)
	# Holy nova: too many demons around her? Push them all away.
	if _nova_cooldown <= 0.0:
		var radius: float = info["nova_radius"]
		var close: Array[Minion] = []
		for minion in Minion.all_alive(get_tree()):
			if minion.global_position.distance_to(global_position) < radius + minion.body_radius:
				close.append(minion)
		if close.size() >= 4:
			_nova_cooldown = float(info["nova_every"])
			play_attack_animation(0.1)
			Effects.spawn_shockwave(get_parent(), global_position, radius, Color(1, 0.92, 0.5, 0.9), 0.4)
			for minion in close:
				minion.take_damage(hero.damage * float(info["nova_damage"]) * power, "hero")
				var push := minion.global_position - global_position
				minion.apply_knockback(push.normalized() * 6.0)


func _archer_work() -> void:
	var info: Dictionary = KINDS[kind]
	if _cooldown > 0.0:
		return
	var target := _archer_target(float(info["arrow_range"]))
	if target == null:
		return
	_cooldown = float(info["arrow_every"])
	face_towards(target.global_position)
	play_attack_animation(0.1)
	var arrow_damage := hero.damage * float(info["arrow_damage"]) * power
	if target is Boss:
		arrow_damage *= hero.damage_vs_boss
	Arrow.shoot(get_parent(), global_position + Vector3(0, 1.4, 0), target, arrow_damage)


## Flyers and elites first (they are the hardest for the hero), then the closest.
func _archer_target(max_range: float) -> Unit:
	var boss := get_tree().get_first_node_in_group("boss") as Boss
	if boss and boss.in_arena and not boss.is_dead:
		return boss if global_position.distance_to(boss.global_position) < max_range else null
	var best: Unit = null
	var best_score := 0.0
	for minion in Minion.all_alive(get_tree()):
		var dist := minion.global_position.distance_to(global_position)
		if dist > max_range:
			continue
		var score := 1.0 / (dist + 1.0)
		if minion.is_flying:
			score *= 2.5
		if minion.is_elite:
			score *= 1.5
		if score > best_score:
			best_score = score
			best = minion
	return best


func _on_death() -> void:
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 3, 0),
		"%s SLAIN" % String(KINDS[kind]["title"]).to_upper(), Color(1, 0.6, 0.3), 52)
	super()
