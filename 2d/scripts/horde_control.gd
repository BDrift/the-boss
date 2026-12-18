class_name HordeControl
extends Node
## What YOU do while the horde fights the hero (before the boss jumps in).
##
## The boss walks along the SIDELINE (the edge of the arena) with WASD.
## The hero can't reach him there.
##
## 1. ORDERS (keys 1-4 or the buttons at the bottom): the boss roars an order
##    at one demon type. Orders cost mana and each has its own cooldown.
##    Mana you spend here is missing when you jump in, so choose well.
##      1 Imps: SWARM        imps rush in, faster and stronger
##      2 Minions: TOXIC     minions' poison gets much stronger
##      3 Brutes: CHARGE     brutes storm at the hero and slam into him.
##                           Hitting him while he swings his sword = COUNTER (double)
##      4 Gargoyles: DIVE    every gargoyle dives right now, harder
## 2. GATE: the next packs come mostly out of the gate the boss stands closest to.
##    Walk along the sideline to choose where the horde comes in.
##
## main.gd makes this node and calls start() / stop().

const ORDERS := {
	"imp": {"order": "swarm", "name": "Swarm", "cost": 20.0, "cooldown": 7.0, "time": 5.0, "text": "SWARM!"},
	"minion": {"order": "toxic", "name": "Toxic", "cost": 20.0, "cooldown": 8.0, "time": 6.0, "text": "SPREAD THE PLAGUE!"},
	"brute": {"order": "charge", "name": "Charge", "cost": 30.0, "cooldown": 9.0, "time": 2.5, "text": "CHARGE!"},
	"gargoyle": {"order": "dive", "name": "Dive", "cost": 25.0, "cooldown": 8.0, "time": 2.0, "text": "DIVE!"},
}
## How far from the wall the boss may walk (meters).
const SIDELINE_WIDTH := 2.2
## Share of the packs that come from the gate the boss chose (the rest: random gates).
const GATE_SHARE := 0.7
## Mana per second during the horde (a bit, so orders come back).
const HORDE_MANA_REGEN := 2.0

var active: bool = false
var cooldowns: Dictionary = {"imp": 0.0, "minion": 0.0, "brute": 0.0, "gargoyle": 0.0}
## The gate (index in Arena.GATES) the boss stands closest to.
var chosen_gate: int = 0
var orders_given: int = 0
## The autotest bot steers with this instead of the keyboard.
var controlled_by_ai: bool = false
var ai_move_input: Vector2 = Vector2.ZERO

var _game: Node
var _boss: Boss
var _gate_marker: Node2D


func setup(game: Node, boss: Boss) -> void:
	_game = game
	_boss = boss
	_gate_marker = _GateMarker.new()
	_gate_marker.visible = false
	boss.get_parent().add_child(_gate_marker)


func start() -> void:
	active = true
	orders_given = 0
	for t in cooldowns:
		cooldowns[t] = 0.0
	# The boss starts on the sideline next to a random gate.
	chosen_gate = randi() % Arena.GATES.size()
	_boss.enter_sideline(_sideline_point(Arena.to_px(Arena.GATES[chosen_gate])))
	_gate_marker.visible = true
	_update_gate()


func stop() -> void:
	active = false
	if _gate_marker:
		_gate_marker.visible = false


func _physics_process(delta: float) -> void:
	if not active or not _boss.on_sideline:
		return
	for t in cooldowns:
		cooldowns[t] = maxf(cooldowns[t] - delta, 0.0)
	if _boss.mana < _boss.max_mana:
		_boss.mana = minf(_boss.mana + HORDE_MANA_REGEN * _boss.mult("mana_regen") * delta, _boss.max_mana)
		_boss.mana_changed.emit(_boss.mana, _boss.max_mana)
	var input := ai_move_input if controlled_by_ai else Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var goal := _boss.global_position + input * _boss.get_move_speed() * 1.3 * Arena.PX * delta
	_boss.global_position = _sideline_point(goal)
	if input.length() > 0.1:
		_boss.face_towards(_boss.global_position + input * Arena.PX)
	_update_gate()


func _unhandled_input(event: InputEvent) -> void:
	if not active or controlled_by_ai:
		return
	for i in MinionData.ORDER.size():
		if event.is_action_pressed("summon_%d" % (i + 1)):
			give_order(MinionData.ORDER[i])
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- Orders

func get_cost(troop_type: String) -> float:
	return ORDERS[troop_type]["cost"] * maxf(1.0 - _boss.bonus("order_cost") / 100.0, 0.3)


func can_order(troop_type: String) -> bool:
	return active and _boss.on_sideline and cooldowns[troop_type] <= 0.0 and _boss.mana >= get_cost(troop_type)


## The boss roars at one demon type. Returns how many demons heard it.
func give_order(troop_type: String) -> int:
	if not can_order(troop_type):
		return 0
	var info: Dictionary = ORDERS[troop_type]
	var count := 0
	var sum := Vector2.ZERO
	for node in Minion.all_alive(_boss.get_tree()):
		var m := node as Minion
		if m.is_dead or m.minion_type != troop_type:
			continue
		m.give_order(info["order"], info["time"])
		sum += m.global_position
		count += 1
	if count == 0:
		Effects.spawn_text(_boss.get_parent(), _boss.global_position + Vector2(0, -3.0 * Arena.PX), "no %s here!" % String(MinionData.INFO[troop_type]["name"]).to_lower(), Color(0.7, 0.6, 0.6), 36)
		return 0
	_boss.mana -= get_cost(troop_type)
	_boss.mana_changed.emit(_boss.mana, _boss.max_mana)
	cooldowns[troop_type] = info["cooldown"]
	orders_given += 1
	var parent := _boss.get_parent()
	var color: Color = MinionData.INFO[troop_type]["color"]
	# The boss roars...
	_boss.play_attack_animation(0.2)
	Effects.spawn_ring(parent, _boss.global_position, 3.0, Color(1, 0.3, 0.1, 0.6), 0.35)
	Effects.spawn_text(parent, _boss.global_position + Vector2(0, -3.5 * Arena.PX), info["text"], Color(1, 0.55, 0.25), 60)
	# ...and his demons answer.
	Effects.spawn_ring(parent, sum / count, 2.5, color * Color(1, 1, 1, 0.7), 0.4)
	Effects.shake_camera(_boss.get_viewport(), 0.12, 0.15)
	return count


# ---------------------------------------------------------------- Sideline and gate

## The closest point to "pos" (pixels) on the sideline band along the walls.
func _sideline_point(pos: Vector2) -> Vector2:
	var half := Arena.half_size()
	var margin := 0.6 * Arena.PX
	var band := SIDELINE_WIDTH * Arena.PX
	pos.x = clampf(pos.x, -half.x + margin, half.x - margin)
	pos.y = clampf(pos.y, -half.y + margin, half.y - margin)
	# Inside the fighting area? Push out to the nearest wall band.
	var inner := half - Vector2(band, band)
	if absf(pos.x) < inner.x and absf(pos.y) < inner.y:
		var dx := inner.x - absf(pos.x)
		var dy := inner.y - absf(pos.y)
		if dx < dy:
			pos.x = signf(pos.x if pos.x != 0.0 else 1.0) * inner.x
		else:
			pos.y = signf(pos.y if pos.y != 0.0 else 1.0) * inner.y
	return pos


func _update_gate() -> void:
	var best := 0
	var best_dist := INF
	for i in Arena.GATES.size():
		var d := _boss.global_position.distance_squared_to(Arena.to_px(Arena.GATES[i]))
		if d < best_dist:
			best_dist = d
			best = i
	chosen_gate = best
	_game.wave_manager.favored_gate = chosen_gate
	_game.wave_manager.favored_share = GATE_SHARE
	_gate_marker.global_position = Arena.to_px(Arena.GATES[chosen_gate])


func gate_name() -> String:
	var g: Vector2 = Arena.GATES[chosen_gate]
	if absf(g.x) > 20.0:
		return "west gate" if g.x < 0.0 else "east gate"
	return "south-west gate" if g.x < 0.0 else "south-east gate"


## A glowing arch on the gate the horde comes out of.
class _GateMarker extends Node2D:
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.6 + 0.4 * sin(_t * 5.0)
		draw_circle(Vector2.ZERO, 2.0 * Arena.PX, Color(1, 0.15, 0.05, 0.12 * pulse))
		draw_arc(Vector2.ZERO, 2.0 * Arena.PX, 0, TAU, 40, Color(1, 0.3, 0.1, 0.8 * pulse), 4.0)
