class_name WaveManager
extends Node
## THE HORDE STREAM (Brotato-style).
## The army you bought in the planning menu does not come all at once: it
## streams in from the gates, one pack at a time, all through the horde phase.
## A red warning circle shows where the next pack will appear.
## The dungeon also sends a trickle of FREE imps the whole time, and many more
## once your army is used up, until your rage is full. The hero is never alone.
## When the boss jumps in, every pack that is still waiting charges in at once.
##
## All the numbers are below. Select the WaveManager node in main.tscn to
## change them in the Inspector.

## Sent every time a pack of YOUR army enters the arena.
## sent = packs sent so far, total = packs in your army.
signal pack_sent(sent: int, total: int)

## Your whole army is spread out over about this many seconds
## (a small army comes slower, a big army faster), so the pressure lasts.
@export var army_stream_seconds: float = 22.0
## ...but never faster or slower than this (seconds between two packs).
@export var min_seconds_between_packs: float = 0.7
@export var max_seconds_between_packs: float = 3.0
## The very first pack comes after this many seconds.
@export var first_pack_delay: float = 0.5
## Seconds the red warning circle is shown before a pack appears.
@export var warning_time: float = 0.8
## Never more troops than this in the arena at once (keeps the game smooth).
## The stream waits until some have died.
@export var max_troops_alive: int = 80

@export_group("Free reinforcements")
## The troop type the dungeon sends for free.
@export var reinforcement_type: String = "imp"
## Seconds between two free packs while your own army is still coming.
@export var seconds_between_trickle: float = 4.0
## Seconds between two free packs when your army is used up.
@export var seconds_between_reinforcements: float = 2.2
## Free packs come this much faster for every free pack already sent
## (0.03 = 3 % faster each time), down to the minimum below.
@export var reinforcement_speedup: float = 0.03
@export var min_seconds_between_reinforcements: float = 1.2

## The packs still waiting to be sent: an Array of troop type names,
## e.g. ["imp", "brute", "imp", "gargoyle"]. One entry = one pack.
var queue: Array[String] = []
var total_packs: int = 0
var packs_sent: int = 0
var reinforcements_sent: int = 0
var running: bool = false

var _boss: Boss
var _timer: float = 0.0
var _gate_index: int = 0
var _seconds_between_packs: float = 1.5
var _free_timer: float = 0.0
# Counts up every round, so a pack that was "on its way" when the round
# ended never appears in the next round.
var _round_id: int = 0


## Starts the stream. army = troop type -> number of packs, e.g. {"imp": 4, "brute": 1}.
func start(army: Dictionary, boss: Boss) -> void:
	_boss = boss
	_round_id += 1
	queue = _mix_packs(army)
	total_packs = queue.size()
	packs_sent = 0
	reinforcements_sent = 0
	_gate_index = randi() % Arena.GATES.size()
	_timer = first_pack_delay
	_free_timer = first_pack_delay + seconds_between_trickle * 0.5
	_seconds_between_packs = clampf(army_stream_seconds / maxf(total_packs, 1.0),
		min_seconds_between_packs, max_seconds_between_packs)
	running = true


func stop() -> void:
	running = false


func has_more_packs() -> bool:
	return not queue.is_empty()


## Sends the next pack of your army right now (Space).
func send_next_pack() -> void:
	if running and has_more_packs():
		_send_pack(queue.pop_front(), false)
		_timer = _seconds_between_packs


## Sends every pack that is still waiting, all at once (used when the boss
## jumps in: the whole army charges with him). Returns how many were sent.
func send_all_remaining() -> int:
	var sent := 0
	while running and has_more_packs():
		_send_pack(queue.pop_front(), false, true)
		sent += 1
	return sent


func _process(delta: float) -> void:
	if not running:
		return
	_timer -= delta
	_free_timer -= delta
	var crowded := get_tree().get_nodes_in_group("minions").size() >= max_troops_alive
	# Your own army, pack by pack.
	if _timer <= 0.0 and has_more_packs() and not crowded:
		_send_pack(queue.pop_front(), false)
		_timer = _seconds_between_packs
	# Free imps from the dungeon, until your rage is full.
	if _free_timer <= 0.0 and _boss.rage < 100.0 and not crowded:
		_send_pack(reinforcement_type, true)
		reinforcements_sent += 1
		if has_more_packs():
			_free_timer = seconds_between_trickle
		else:
			_free_timer = maxf(seconds_between_reinforcements * pow(1.0 - reinforcement_speedup, reinforcements_sent),
				min_seconds_between_reinforcements)


## Picks the next gate and sends one pack there.
## is_free = a free reinforcement pack. instant = no warning circle.
func _send_pack(troop_type: String, is_free: bool, instant: bool = false) -> void:
	if not is_free:
		packs_sent += 1
		pack_sent.emit(packs_sent, total_packs)
	var gate: Vector3 = Arena.GATES[_gate_index % Arena.GATES.size()]
	_gate_index += 1
	# A little into the arena so the pack doesn't start inside the wall.
	var spot := gate - gate.normalized() * 2.0 + Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(-2.0, 2.0))
	if instant or warning_time <= 0.0:
		_boss.spawn_troops(troop_type, spot)
		return
	_spawn_warning(spot, MinionData.INFO[troop_type]["color"])
	var my_round := _round_id
	await get_tree().create_timer(warning_time, false).timeout
	# Skip it if the round ended while the pack was on its way.
	var hero := get_tree().get_first_node_in_group("hero") as Hero
	if my_round == _round_id and hero != null and not hero.is_dead:
		_boss.spawn_troops(troop_type, spot)


## A red circle on the floor that grows and blinks: "something is coming here!"
func _spawn_warning(spot: Vector3, troop_color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 2.0
	mesh.bottom_radius = 2.0
	mesh.height = 0.04
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.12, 0.08, 0.15).lerp(troop_color, 0.25)
	var circle := MeshInstance3D.new()
	circle.mesh = mesh
	circle.material_override = mat
	circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(circle)
	circle.global_position = spot + Vector3(0, 0.06, 0)
	circle.scale = Vector3(0.2, 1, 0.2)
	var grow := circle.create_tween()
	grow.tween_property(circle, "scale", Vector3.ONE, warning_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	grow.tween_callback(circle.queue_free)
	var blink := circle.create_tween().set_loops(4)
	blink.tween_property(mat, "albedo_color:a", 0.65, warning_time / 8.0)
	blink.tween_property(mat, "albedo_color:a", 0.15, warning_time / 8.0)


## Turns {"imp": 3, "brute": 1} into a mixed list like ["imp", "brute", "imp", "imp"],
## so the different troop types come mixed together instead of all imps first.
func _mix_packs(army: Dictionary) -> Array[String]:
	var packs: Array[String] = []
	for troop_type in army:
		for i in army[troop_type]:
			packs.append(troop_type)
	packs.shuffle()
	return packs
