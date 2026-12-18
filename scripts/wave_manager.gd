class_name WaveManager
extends Node
## THE HORDE (Brotato-style chaos).
## During the horde phase, packs of mixed demons pour in from the gates and
## from the dark around the hero, non-stop, and faster and faster. A red
## circle on the floor warns where the next pack appears.
## Which demon comes is random, but some come more often: see "weight" in
## minion_data.gd (the War Table and upgrades can change the mix).
## Some demons are ELITE: bigger, tougher, harder hitting, with a golden glow.
## The stream stops when the boss jumps in (the survivors rally).
##
## All the numbers are below. Select the WaveManager node in main.tscn to
## change them in the Inspector.

## Sent every time a pack enters the arena.
signal pack_sent(troop_type: String)

## Seconds between two packs at the start of the horde...
@export var start_seconds_between_packs: float = 0.9
## ...and after "ramp_seconds" (it gets faster and faster in between).
@export var end_seconds_between_packs: float = 0.3
@export var ramp_seconds: float = 55.0
## The very first pack comes after this many seconds.
@export var first_pack_delay: float = 0.4
## Seconds the red warning circle is shown before a pack appears.
@export var warning_time: float = 0.8
## Never more troops than this in the arena at once (keeps the game smooth).
@export var max_troops_alive: int = 90
## How often a pack appears near the hero instead of at a gate (0.5 = half).
@export var near_hero_chance: float = 0.45
## Packs near the hero appear this far from him (meters).
@export var near_hero_distance := Vector2(8.0, 13.0)

@export_group("Elites")
## Chance that a demon is an elite (0.03 = 3 %). Upgrades add to it.
@export var elite_chance: float = 0.03
@export var elite_health: float = 3.0
@export var elite_damage: float = 1.6
@export var elite_size: float = 1.35

## How long the horde has been running (seconds).
var time_running: float = 0.0
var packs_sent: int = 0
var troops_sent: int = 0
var running: bool = false

var _boss: Boss
var _timer: float = 0.0
var _gate_index: int = 0
# Counts up every round, so a pack that was "on its way" when the round
# ended never appears in the next round.
var _round_id: int = 0


func start(boss: Boss) -> void:
	_boss = boss
	_round_id += 1
	time_running = 0.0
	packs_sent = 0
	troops_sent = 0
	_gate_index = randi() % Arena.GATES.size()
	_timer = first_pack_delay
	running = true


func stop() -> void:
	running = false


## Seconds between packs right now (gets shorter as the horde goes on).
## Upgrades with the stat "spawn_rate" make it faster.
func current_seconds_between_packs() -> float:
	var ramp := clampf(time_running / maxf(ramp_seconds, 0.1), 0.0, 1.0)
	var seconds := lerpf(start_seconds_between_packs, end_seconds_between_packs, ramp)
	return seconds / _boss.mult("spawn_rate")


## Sends the next pack right now (Space).
func send_next_pack() -> void:
	if running:
		_send_pack(pick_troop_type())
		_timer = current_seconds_between_packs()


func _process(delta: float) -> void:
	if not running:
		return
	time_running += delta
	_timer -= delta
	if _timer > 0.0:
		return
	if get_tree().get_nodes_in_group("minions").size() >= max_troops_alive:
		_timer = 0.3
		return
	_send_pack(pick_troop_type())
	_timer = current_seconds_between_packs()


## Picks a random demon type. "weight" in minion_data.gd says how often each
## one comes; upgrades with the stat "<type>_weight" add percent to it.
func pick_troop_type() -> String:
	var total := 0.0
	var weights := {}
	for troop_type in MinionData.ORDER:
		var w: float = MinionData.INFO[troop_type].get("weight", 10) * _boss.mult(troop_type + "_weight")
		weights[troop_type] = w
		total += w
	var roll := randf() * total
	for troop_type in MinionData.ORDER:
		roll -= weights[troop_type]
		if roll <= 0.0:
			return troop_type
	return MinionData.ORDER[0]


func _send_pack(troop_type: String) -> void:
	packs_sent += 1
	pack_sent.emit(troop_type)
	var spot := _pick_spot()
	_spawn_warning(spot, MinionData.INFO[troop_type]["color"])
	var my_round := _round_id
	await get_tree().create_timer(warning_time, false).timeout
	# Skip it if the round ended while the pack was on its way.
	var hero := get_tree().get_first_node_in_group("hero") as Hero
	if not running or my_round != _round_id or hero == null or hero.is_dead:
		return
	var spawned := _boss.spawn_troops(troop_type, spot)
	troops_sent += spawned.size()
	var chance := elite_chance + _boss.bonus("elite_chance") / 100.0
	for minion in spawned:
		if randf() < chance:
			minion.make_elite(elite_health, elite_damage, elite_size)


## Where the next pack appears: at a gate, or somewhere in the dark around the hero.
func _pick_spot() -> Vector3:
	var hero := get_tree().get_first_node_in_group("hero") as Node3D
	if hero and randf() < near_hero_chance:
		for attempt in 6:
			var angle := randf() * TAU
			var dist := randf_range(near_hero_distance.x, near_hero_distance.y)
			var spot := hero.global_position + Vector3(cos(angle), 0, sin(angle)) * dist
			if absf(spot.x) < Arena.ARENA_HALF_SIZE.x - 2.0 and absf(spot.z) < Arena.ARENA_HALF_SIZE.y - 2.0:
				return spot
	var gate: Vector3 = Arena.GATES[_gate_index % Arena.GATES.size()]
	_gate_index += 1
	# A little into the arena so the pack doesn't start inside the wall.
	return gate - gate.normalized() * 2.0 + Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(-2.0, 2.0))


## A red circle on the floor that grows and blinks: "something is coming here!"
func _spawn_warning(spot: Vector3, troop_color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 2.0
	mesh.bottom_radius = 2.0
	mesh.height = 0.04
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.12, 0.08, 0.08).lerp(Color(troop_color, 0.08), 0.25)
	var circle := MeshInstance3D.new()
	circle.mesh = mesh
	circle.material_override = mat
	circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(circle)
	circle.global_position = spot + Vector3(0, 0.06, 0)
	# A bright blinking edge, so it reads as "something comes here" without a big red blob.
	var edge_mesh := TorusMesh.new()
	edge_mesh.inner_radius = 1.85
	edge_mesh.outer_radius = 2.0
	edge_mesh.rings = 40
	var edge := MeshInstance3D.new()
	edge.mesh = edge_mesh
	var edge_mat := mat.duplicate() as StandardMaterial3D
	edge.material_override = edge_mat
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	edge.scale = Vector3(1, 0.04, 1)
	circle.add_child(edge)
	circle.scale = Vector3(0.2, 1, 0.2)
	var grow := circle.create_tween()
	grow.tween_property(circle, "scale", Vector3.ONE, warning_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	grow.tween_callback(circle.queue_free)
	var blink := circle.create_tween().set_loops(4)
	blink.tween_property(edge_mat, "albedo_color:a", 0.9, warning_time / 8.0)
	blink.tween_property(edge_mat, "albedo_color:a", 0.25, warning_time / 8.0)
