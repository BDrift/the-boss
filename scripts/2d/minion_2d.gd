class_name Minion2D
extends Unit2D
## The 2D version of minion.gd (imp, minion, brute, gargoyle).
## The stats come from the 3D troop scene (scenes/minions/*.tscn), so tweak them there.

@export var minion_type: String = "imp"
@export var move_speed: float = 3.5
@export var damage: float = 5.0
@export var attack_range: float = 0.6
@export var attack_cooldown: float = 1.0
@export var poison_dps: float = 0.0
@export var poison_duration: float = 0.0

var _attack_cooldown_left: float = 0.0
var _boss: Boss2D


func _ready() -> void:
	if stats_scene == "" and MinionData.INFO.has(minion_type):
		stats_scene = MinionData.INFO[minion_type]["scene"]
	super()
	add_to_group("minions")
	_attack_cooldown_left = randf_range(0.0, attack_cooldown)
	collision_layer = 8
	collision_mask = 0


## Same as minion.gd: applies the boss's upgrades (shared upgrade_list.gd).
func apply_boss_bonuses(boss: Boss2D) -> void:
	_boss = boss
	max_health *= 1.0 + (boss.bonus("troop_health") + boss.bonus(minion_type + "_health")) / 100.0
	health = max_health
	damage *= 1.0 + (boss.bonus("troop_damage") + boss.bonus(minion_type + "_damage")) / 100.0
	move_speed *= boss.mult("troop_speed")
	poison_dps *= boss.mult("minion_poison")


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	update_status_effects(delta)
	_attack_cooldown_left = maxf(_attack_cooldown_left - delta, 0.0)

	var hero := get_tree().get_first_node_in_group("hero") as Unit2D
	var desired := Vector2.ZERO
	if hero != null and not hero.is_dead:
		face_towards(hero.global_position)
		if edge_distance_to(hero) > attack_range:
			desired = (hero.global_position - global_position).normalized() * move_speed * Arena2D.PX
		elif _attack_cooldown_left <= 0.0:
			_attack(hero)

	velocity = desired + _separation_push() * 2.0 + consume_knockback(delta)
	move_and_slide()
	global_position = Arena2D.clamp_position(global_position, body_radius)


func _attack(hero: Unit2D) -> void:
	_attack_cooldown_left = attack_cooldown
	hero.take_damage(damage, minion_type)
	if poison_dps > 0.0:
		hero.apply_poison(poison_dps, poison_duration, minion_type)
	if minion_type == "brute" and _boss and _boss.bonus("brute_slow") > 0.0:
		hero.apply_slow(_boss.bonus("brute_slow") / 100.0, 2.0)
	play_attack_animation(0.15)


## Pushes away from other troops that are too close (flyers only avoid flyers).
## Returns pixels per second.
func _separation_push() -> Vector2:
	var push := Vector2.ZERO
	for other in get_tree().get_nodes_in_group("minions"):
		if other == self:
			continue
		var m := other as Minion2D
		if m.is_dead or m.is_flying != is_flying:
			continue
		var away := global_position - m.global_position
		var min_dist := (body_radius + m.body_radius) * Arena2D.PX
		var dist := away.length()
		if dist < min_dist and dist > 0.01:
			push += away / dist * (min_dist - dist)
		elif dist <= 0.01:
			push += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * Arena2D.PX
	return push


func _on_death() -> void:
	if minion_type == "imp" and _boss and _boss.bonus("imp_explode") > 0.0:
		Effects2D.spawn_ring(get_parent(), global_position, 2.0, Color(1, 0.5, 0.1, 0.7), 0.3)
		Effects2D.spawn_sparks(get_parent(), global_position, Color(1, 0.6, 0.1), 24, 6.0, 0.15)
		var hero := get_tree().get_first_node_in_group("hero") as Unit2D
		if hero and not hero.is_dead and Arena2D.meters(global_position, hero.global_position) < 2.0 + hero.body_radius:
			hero.take_damage(_boss.bonus("imp_explode"), "imp")
	super()
