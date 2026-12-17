class_name Minion
extends Unit
## Shared behaviour for all four troop types (imp, minion, brute, gargoyle).
## Each minion scene in scenes/minions/ uses this script and just sets
## different numbers in the Inspector.
##
## Behaviour: walk (or fly) towards the hero, attack him when close enough.
## Minions push gently away from each other so they don't stack on one spot.

## Must match a key in MinionData.INFO ("imp", "minion", "brute", "gargoyle").
## Damage the minion deals is reported to the hero under this name.
@export var minion_type: String = "imp"
@export var move_speed: float = 3.5
@export var damage: float = 5.0
## Attack reach, measured from the minion's edge to the hero's edge.
@export var attack_range: float = 0.6
@export var attack_cooldown: float = 1.0

@export_group("Poison (minion)")
## Poison damage per second put on the hero (0 = no poison).
@export var poison_dps: float = 0.0
@export var poison_duration: float = 0.0

var _attack_cooldown_left: float = 0.0
var _boss: Boss


func _ready() -> void:
	super()
	add_to_group("minions")
	_attack_cooldown_left = randf_range(0.0, attack_cooldown)


## Called by the boss right after summoning, to apply upgrades the boss has picked.
func apply_boss_bonuses(boss: Boss) -> void:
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

	var hero := get_tree().get_first_node_in_group("hero") as Unit
	var desired := Vector3.ZERO
	if hero != null and not hero.is_dead:
		face_towards(hero.global_position)
		if edge_distance_to(hero) > attack_range:
			desired = (hero.global_position - global_position)
			desired.y = 0.0
			desired = desired.normalized() * move_speed
		elif _attack_cooldown_left <= 0.0:
			_attack(hero)

	velocity = desired + _separation_push() * 2.0 + consume_knockback(delta)
	move_and_slide()
	global_position = Arena.clamp_position(global_position, body_radius)


func _attack(hero: Unit) -> void:
	_attack_cooldown_left = attack_cooldown
	hero.take_damage(damage, minion_type)
	if poison_dps > 0.0:
		hero.apply_poison(poison_dps, poison_duration, minion_type)
	# Crippling Blows upgrade: brute hits slow the hero.
	if minion_type == "brute" and _boss and _boss.bonus("brute_slow") > 0.0:
		hero.apply_slow(_boss.bonus("brute_slow") / 100.0, 2.0)
	play_attack_animation(0.15)


## Pushes away from other minions that are too close (flyers only avoid flyers).
func _separation_push() -> Vector3:
	var push := Vector3.ZERO
	for other in get_tree().get_nodes_in_group("minions"):
		if other == self:
			continue
		var m := other as Minion
		if m.is_dead or m.is_flying != is_flying:
			continue
		var away := global_position - m.global_position
		away.y = 0.0
		var min_dist := body_radius + m.body_radius
		var dist := away.length()
		if dist < min_dist and dist > 0.001:
			push += away / dist * (min_dist - dist)
		elif dist <= 0.001:
			push += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	return push


func _on_death() -> void:
	# Exploding Imps upgrade: imps blow up and hurt the hero if he is close.
	if minion_type == "imp" and _boss and _boss.bonus("imp_explode") > 0.0:
		Effects.spawn_ring(get_parent(), global_position, 2.0, Color(1, 0.5, 0.1, 0.7), 0.3)
		Effects.spawn_sparks(get_parent(), global_position + Vector3(0, 0.5, 0), Color(1, 0.6, 0.1), 24, 6.0, 0.15)
		var hero := get_tree().get_first_node_in_group("hero") as Unit
		if hero and not hero.is_dead and global_position.distance_to(hero.global_position) < 2.0 + hero.body_radius:
			hero.take_damage(_boss.bonus("imp_explode"), "imp")
	super()
