class_name Companion
extends Unit
## The hero's companion. Only champion rounds (4 and 8, see ChampionList.COMPANION_ROUNDS)
## bring one along: a PRIEST who heals the hero, or an ARCHER who shoots your demons.
##
## He is a TARGET: much weaker than the hero, and demons that are closer to him
## than to the hero attack him instead. The Dive order sends gargoyles straight at him.
## Kill him while the hero still lives and you get a reward (KILL_REWARD_*):
## rage, blood, and the hero grieves (takes more damage for the rest of the round).

signal slain(companion: Companion)

const KINDS := {
	"priest": {"name": "Priest", "tint": Color(1.0, 0.95, 0.6), "health": 700.0, "health_per_round": 120.0},
	"archer": {"name": "Archer", "tint": Color(0.6, 1.0, 0.55), "health": 600.0, "health_per_round": 100.0},
}
## The priest heals the hero this share of his max health every pulse.
const HEAL_SHARE := 0.03
const HEAL_EVERY := 2.0
const HEAL_RANGE := 7.0
## The archer's arrows.
const ARROW_DAMAGE := 22.0
const ARROW_DAMAGE_PER_ROUND := 3.0
const SHOOT_EVERY := 0.7
const SHOOT_RANGE := 11.0
## Reward for killing him while the hero is alive.
const KILL_REWARD_RAGE := 30.0
const KILL_REWARD_BLOOD := 25
## The grieving hero takes this much more damage (0.2 = +20 %).
const GRIEF_VULN := 0.2

var kind: String = "priest"
var hero: Hero
var move_speed: float = 5.0
var _action_left: float = 1.0
var _round: int = 1


## Makes a companion of "kind" for "the_hero" in round "round_number".
static func create(kind_name: String, the_hero: Hero, round_number: int) -> Companion:
	var c := Companion.new()
	c.kind = kind_name
	c.hero = the_hero
	c._round = round_number
	var info: Dictionary = KINDS[kind_name]
	c.max_health = info["health"] + info["health_per_round"] * (round_number - 1)
	c.body_radius = 0.4
	var model := Node2D.new()
	model.name = "Model"
	model.set_script(load("res://scripts/sprite_model.gd"))
	model.set("kind", "hero")
	model.set("stands_in_for", kind_name)  # No priest/archer renders yet: borrows the hero's (warns once).
	model.set("figure_scale", 0.8)
	c.add_child(model)
	c.modulate = info["tint"]
	return c


func _ready() -> void:
	super()
	add_to_group("hero")
	add_to_group("companion")
	collision_layer = 4
	collision_mask = 0
	damage_number_color = Color(1, 0.9, 0.5)


func display_name() -> String:
	return KINDS[kind]["name"]


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	update_status_effects(delta)
	queue_redraw()
	if hero == null or not is_instance_valid(hero) or hero.is_dead:
		velocity = Vector2.ZERO
		return
	if not hero.active:
		global_position = hero.global_position + Vector2(-1.5, 1.0) * Arena.PX
		return
	# Stay a little behind the hero, away from the nearest demons.
	var keep := 2.5 if kind == "priest" else 4.5
	var to_hero := hero.global_position - global_position
	var desired := Vector2.ZERO
	if to_hero.length() > keep * Arena.PX:
		desired = to_hero.normalized() * move_speed
	var threat := _nearest_demon(3.0)
	if threat:
		desired += (global_position - threat.global_position).normalized() * move_speed * 0.7
	velocity = smooth_move(desired * (1.0 - slow_amount) * Arena.PX, delta) + consume_knockback(delta)
	move_and_slide()
	global_position = Arena.clamp_position(global_position, body_radius)
	if desired.length() > 0.1:
		face_towards(global_position + desired)

	_action_left -= delta
	if _action_left > 0.0:
		return
	match kind:
		"priest":
			_action_left = HEAL_EVERY
			if Arena.meters(global_position, hero.global_position) <= HEAL_RANGE and hero.health < hero.max_health:
				hero.heal(hero.max_health * HEAL_SHARE)
				Effects.spawn_ring(get_parent(), hero.global_position, 1.6, Color(1, 0.95, 0.5, 0.6), 0.4)
				Effects.spawn_ring(get_parent(), global_position, 0.8, Color(1, 0.95, 0.5, 0.6), 0.3)
		"archer":
			_action_left = SHOOT_EVERY
			var target := _nearest_demon(SHOOT_RANGE)
			if target:
				face_towards(target.global_position)
				play_attack_animation(0.1)
				Arrow.shoot(get_parent(), global_position + Vector2(0, -0.8 * Arena.PX), target,
					ARROW_DAMAGE + ARROW_DAMAGE_PER_ROUND * (_round - 1))


func _nearest_demon(max_meters: float) -> Unit:
	var best: Unit = null
	var best_dist := max_meters * Arena.PX
	for node in Minion.all_alive(get_tree()):
		var m := node as Minion
		if m.is_dead or not m.visible:
			continue
		var d := m.global_position.distance_to(global_position)
		if d < best_dist:
			best_dist = d
			best = m
	return best


## A small health bar over his head, so you can see he is a target.
func _draw() -> void:
	if is_dead:
		return
	var w := 1.6 * Arena.PX
	var y := -2.1 * Arena.PX
	draw_rect(Rect2(-w / 2.0, y, w, 7), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(-w / 2.0, y, w * health / max_health, 7), Color(1, 0.85, 0.3))


func _on_death() -> void:
	slain.emit(self)
	super()
