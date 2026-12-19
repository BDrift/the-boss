class_name HordeControl
extends Node
## What YOU do with your demons while you fight in the arena (the whole round).
##
## 1. ORDERS (keys 1-4 or the buttons at the bottom): the boss roars an order
##    at one demon type. Orders cost mana and each has its own cooldown.
##      1 Imps: SWARM        imps rush in, faster and stronger (lots of small marks)
##      2 Minions: TOXIC     minions' poison gets much stronger
##      3 Brutes: CHARGE     brutes storm at the hero and slam into him (big marks).
##                           Hitting him while he swings his sword = COUNTER (double)
##      4 Gargoyles: DIVE    every gargoyle dives right now, harder
## 2. SHIFT GATES (Shift): the gate closest to the MOUSE becomes the horde's main gate.
##    A red line on the floor shows it for SHIFT_TELEGRAPH seconds, then a burst of
##    demons comes out of it. Use it to cut the hero off or to flood the side he runs to.
##
## main.gd makes this node and calls start() / stop().

const ORDERS := {
	"imp": {"order": "swarm", "name": "Swarm", "cost": 20.0, "cooldown": 7.0, "time": 5.0, "text": "SWARM!"},
	"minion": {"order": "toxic", "name": "Toxic", "cost": 20.0, "cooldown": 8.0, "time": 6.0, "text": "SPREAD THE PLAGUE!"},
	"brute": {"order": "charge", "name": "Charge", "cost": 30.0, "cooldown": 9.0, "time": 2.5, "text": "CHARGE!"},
	"gargoyle": {"order": "dive", "name": "Dive", "cost": 25.0, "cooldown": 8.0, "time": 2.0, "text": "DIVE!"},
}
## Share of the packs that come from the main gate (the rest: random gates).
const GATE_SHARE := 0.75
## Shift Gates: seconds of warning on the floor, cooldown, and packs in the burst.
const SHIFT_TELEGRAPH := 0.6
const SHIFT_COOLDOWN := 5.0
const SHIFT_BURST_PACKS := 2

var active: bool = false
var cooldowns: Dictionary = {"imp": 0.0, "minion": 0.0, "brute": 0.0, "gargoyle": 0.0}
var shift_cooldown: float = 0.0
## The gate (index in Arena.GATES) the horde mostly comes out of.
var chosen_gate: int = 0
var orders_given: int = 0
var gate_shifts: int = 0
## The autotest bot gives orders and shifts gates by calling the functions directly.
var controlled_by_ai: bool = false

var _game: Node
var _boss: Boss
var _gate_marker: Node2D
var _pending_gate: int = -1


func setup(game: Node, boss: Boss) -> void:
	_game = game
	_boss = boss
	_add_input_action()
	_gate_marker = _GateMarker.new()
	_gate_marker.visible = false
	boss.get_parent().add_child(_gate_marker)


static func _add_input_action() -> void:
	if InputMap.has_action("shift_gates"):
		return
	InputMap.add_action("shift_gates")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SHIFT
	InputMap.action_add_event("shift_gates", key)


func start() -> void:
	active = true
	orders_given = 0
	gate_shifts = 0
	shift_cooldown = 0.0
	_pending_gate = -1
	for t in cooldowns:
		cooldowns[t] = 0.0
	chosen_gate = randi() % Arena.GATES.size()
	_apply_gate()
	_gate_marker.visible = true


func stop() -> void:
	active = false
	_pending_gate = -1
	if _gate_marker:
		_gate_marker.visible = false
		_gate_marker.pending = Vector2.INF


func _physics_process(delta: float) -> void:
	if not active:
		return
	for t in cooldowns:
		cooldowns[t] = maxf(cooldowns[t] - delta, 0.0)
	shift_cooldown = maxf(shift_cooldown - delta, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if not active or controlled_by_ai:
		return
	if Features.duel_test_mode:
		# Duel test: only ONE command (key 1, Imp Rush). No other orders, no Shift Gates.
		if event.is_action_pressed("summon_1"):
			give_order("imp")
			get_viewport().set_input_as_handled()
		return
	for i in MinionData.ORDER.size():
		if event.is_action_pressed("summon_%d" % (i + 1)):
			give_order(MinionData.ORDER[i])
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("shift_gates"):
		shift_gates(nearest_gate(_boss.get_mouse_ground_point()))
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- Orders

func get_cost(troop_type: String) -> float:
	if Features.duel_test_mode:
		return 0.0
	return ORDERS[troop_type]["cost"] * maxf(1.0 - _boss.bonus("order_cost") / 100.0, 0.3)


func can_order(troop_type: String) -> bool:
	return active and _boss.in_arena and not _boss.is_dead and cooldowns[troop_type] <= 0.0 and _boss.mana >= get_cost(troop_type)


## The boss roars at one demon type. Returns how many demons heard it.
func give_order(troop_type: String) -> int:
	if Features.duel_test_mode:
		return _imp_rush() if troop_type == "imp" else 0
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
	Effects.spawn_ring(parent, _boss.global_position, 3.0, Color(1, 0.3, 0.1, 0.6), 0.35)
	Effects.spawn_text(parent, _boss.global_position + Vector2(0, -3.5 * Arena.PX), info["text"], Color(1, 0.55, 0.25), 52)
	# ...and his demons answer.
	Effects.spawn_ring(parent, sum / count, 2.5, color * Color(1, 1, 1, 0.7), 0.4)
	Effects.shake_camera(_boss.get_viewport(), 0.1, 0.12)
	return count


# ---------------------------------------------------------------- Shift Gates

func can_shift() -> bool:
	if Features.duel_test_mode:
		return false
	return active and shift_cooldown <= 0.0 and _pending_gate < 0 and not _boss.is_dead


## The gate (index) closest to a point (pixels).
static func nearest_gate(point: Vector2) -> int:
	var best := 0
	var best_dist := INF
	for i in Arena.GATES.size():
		var d := point.distance_squared_to(Arena.to_px(Arena.GATES[i]))
		if d < best_dist:
			best_dist = d
			best = i
	return best


## Makes "gate" the main gate after a short warning, then a burst of demons comes out.
func shift_gates(gate: int) -> bool:
	if not can_shift():
		return false
	shift_cooldown = SHIFT_COOLDOWN
	_pending_gate = gate
	gate_shifts += 1
	var target := Arena.to_px(Arena.GATES[gate])
	_gate_marker.pending = target
	Effects.spawn_ring(_boss.get_parent(), target, 2.6, Color(1, 0.12, 0.05, 0.6), SHIFT_TELEGRAPH)
	Effects.spawn_text(_boss.get_parent(), target + Vector2(0, -2.5 * Arena.PX), "THE GATE OPENS", Color(1, 0.4, 0.25), 40)
	await get_tree().create_timer(SHIFT_TELEGRAPH, false).timeout
	_gate_marker.pending = Vector2.INF
	if not active or _pending_gate != gate:
		_pending_gate = -1
		return false
	_pending_gate = -1
	chosen_gate = gate
	_apply_gate()
	_game.wave_manager.burst_from_gate(gate, SHIFT_BURST_PACKS)
	Effects.shake_camera(_boss.get_viewport(), 0.15, 0.2)
	return true


func _apply_gate() -> void:
	_game.wave_manager.favored_gate = chosen_gate
	_game.wave_manager.favored_share = GATE_SHARE
	_gate_marker.global_position = Arena.to_px(Arena.GATES[chosen_gate])


func gate_name(gate: int = -1) -> String:
	var g: Vector2 = Arena.GATES[chosen_gate if gate < 0 else gate]
	if absf(g.x) > 20.0:
		return "west gate" if g.x < 0.0 else "east gate"
	return "south-west gate" if g.x < 0.0 else "south-east gate"


## A glowing arch on the main gate, and a red line to a gate that is about to open.
class _GateMarker extends Node2D:
	var pending: Vector2 = Vector2.INF
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.6 + 0.4 * sin(_t * 5.0)
		draw_circle(Vector2.ZERO, 2.0 * Arena.PX, Color(1, 0.15, 0.05, 0.12 * pulse))
		draw_arc(Vector2.ZERO, 2.0 * Arena.PX, 0, TAU, 40, Color(1, 0.3, 0.1, 0.8 * pulse), 4.0)
		if pending != Vector2.INF:
			var to := pending - global_position
			var fast := 0.5 + 0.5 * sin(_t * 18.0)
			draw_line(Vector2.ZERO, to, Color(1, 0.15, 0.05, 0.35 + 0.4 * fast), 6.0)
			draw_arc(to, 2.2 * Arena.PX, 0, TAU, 40, Color(1, 0.2, 0.05, 0.5 + 0.5 * fast), 6.0)


# ---------------------------------------------------------------- Duel test: Imp Rush
const IMP_RUSH_COOLDOWN := 6.0
const IMP_RUSH_SPAWN := 3


## Key 1 in the duel: up to 3 fresh imps burst out next to the boss (max Features.DUEL_MAX_IMPS
## in the arena) and ALL imps rush the hero. Time it with his wind-ups: imp hits interrupt him.
func _imp_rush() -> int:
	if not active or not _boss.in_arena or _boss.is_dead or cooldowns["imp"] > 0.0:
		return 0
	cooldowns["imp"] = IMP_RUSH_COOLDOWN
	var alive := Minion.all_alive(_boss.get_tree()).size()
	for i in mini(IMP_RUSH_SPAWN, Features.DUEL_MAX_IMPS - alive):
		var offset := Vector2.from_angle(randf() * TAU) * 1.6 * Arena.PX
		_boss.spawn_one("imp", Arena.clamp_position(_boss.global_position + offset, 0.4))
	var count := 0
	for node in Minion.all_alive(_boss.get_tree()):
		var m := node as Minion
		if m.is_dead or m.minion_type != "imp":
			continue
		m.give_order(ORDERS["imp"]["order"], ORDERS["imp"]["time"])
		count += 1
	orders_given += 1
	var hero := _boss.get_tree().get_first_node_in_group("hero") as Hero
	if hero:
		hero.register_attack("imps")
	var parent := _boss.get_parent()
	Effects.spawn_ring(parent, _boss.global_position, 3.0, Color(1, 0.3, 0.1, 0.6), 0.35)
	Effects.spawn_text(parent, _boss.global_position + Vector2(0, -3.5 * Arena.PX), "IMP RUSH!", Color(1, 0.55, 0.25), 52, true)
	return count
