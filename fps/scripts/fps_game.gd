class_name FpsGame
extends Node3D
## The game loop of the dungeon shooter: puts the player at the start, places
## the sleeping demons (wave 1), then sends ever bigger waves out of the
## portals. Wave 6 brings the Pit Lord (boss). After that it keeps going.
## Also passes noise (gunshots, running) to the demons and drops pickups.

@export var max_alive: int = 14
@export var intermission: float = 9.0
@export var boss_wave: int = 6

## Points per demon kind for the endless waves after the boss.
const COST := {"imp": 2, "minion": 3, "gargoyle": 3, "hero": 5, "brute": 9}

var wave := 1
var _queue: Array = []          # kinds waiting to spawn
var _spawn_timer := 0.0
var _intermission_left := -1.0
var _pickups: Dictionary = {}   # spot index -> FpsPickup
var _rng := RandomNumberGenerator.new()

@onready var level: FpsLevel = $Level
@onready var player: FpsPlayer = $Player
@onready var hud: FpsHud = $HUD
@onready var demons: Node3D = $Demons


func _ready() -> void:
	add_to_group("fps_game")
	_rng.randomize()
	player.global_position = level.player_start + Vector3(0, 0.1, 0)
	player.rotation.y = 0.0     # looks north (-Z) up the corridor
	player.died.connect(_on_player_died)
	hud.bind(player, self)
	_place_pickups()
	# Wave 1: demons asleep in the rooms. Find them.
	for entry in level.patrol_spawns:
		_spawn(entry[0], entry[1], false)
	hud.show_message("THE PIT", "Something is breathing down here.", 4.5)
	if "--fps-autotest" in OS.get_cmdline_user_args():
		var t := Node.new()
		t.set_script(load("res://fps/debug/fps_autotest.gd"))
		add_child(t)


func _process(delta: float) -> void:
	if player.is_dead:
		return
	if _intermission_left > 0.0:
		_intermission_left -= delta
		if _intermission_left <= 0.0:
			_start_wave(wave + 1)
		return
	if not _queue.is_empty():
		_spawn_timer -= delta
		if _spawn_timer <= 0.0 and _alive_count() < max_alive:
			_spawn_timer = _rng.randf_range(0.5, 1.1)
			var kind: String = _queue.pop_front()
			if kind == "boss":
				_spawn("boss", level.boss_spawn, true)
				_portal_fx(level.boss_spawn, true)
			else:
				var p := _pick_spawn_point()
				_spawn(kind, p + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)), true)
				_portal_fx(p, false)
	elif _alive_count() == 0:
		_wave_cleared()


func demons_left() -> int:
	return _alive_count() + _queue.size()


func _alive_count() -> int:
	var n := 0
	for d in demons.get_children():
		if d is FpsDemon and d.state != FpsDemon.State.DEAD:
			n += 1
	return n


## Something loud happened at pos. Demons within radius come to look.
func make_noise(pos: Vector3, radius: float) -> void:
	for d in demons.get_children():
		if d is FpsDemon:
			d.hear(pos, radius)


func _spawn(kind: String, pos: Vector3, alerted: bool) -> FpsDemon:
	var d := FpsDemon.new()
	d.kind = kind
	d.start_alerted = alerted
	d.name = "%s_%d" % [kind, Time.get_ticks_usec() % 100000]
	demons.add_child(d)
	d.global_position = pos + Vector3(0, 0.05, 0)
	d.rotation.y = _rng.randf() * TAU
	d.home = d.global_position
	d.died.connect(_on_demon_died)
	return d


func _on_demon_died(d: FpsDemon) -> void:
	# Drops: shells more often than health; big demons always drop something.
	var big := d.kind in ["brute", "boss", "hero"]
	var roll := _rng.randf()
	var pos := d.global_position
	if roll < 0.35 or big:
		_drop("shells", pos + Vector3(0.4, 0, 0), 6 if big else 4)
	if roll > 0.82 or d.kind == "boss":
		_drop("health", pos - Vector3(0.4, 0, 0), 25 if big else 15)
	if d.kind == "boss":
		hud.show_message("THE PIT LORD FALLS", "But the pit is never empty.", 5.0)


func _drop(kind: String, pos: Vector3, amount: int) -> void:
	var p := FpsPickup.new()
	p.kind = kind
	p.amount = amount
	p.lifetime = 40.0
	add_child.call_deferred(p)
	p.position = Vector3(pos.x, 0.0, pos.z)


func _place_pickups() -> void:
	for i in level.pickup_spots.size():
		if _pickups.has(i) and is_instance_valid(_pickups[i]):
			continue
		var spot: Array = level.pickup_spots[i]
		var p := FpsPickup.new()
		p.kind = spot[0]
		p.amount = 8 if spot[0] == "shells" else 35
		add_child(p)
		p.global_position = spot[1]
		_pickups[i] = p


func _wave_cleared() -> void:
	if _intermission_left > 0.0:
		return
	_intermission_left = intermission
	_place_pickups()
	hud.show_message("WAVE %d SURVIVED" % wave, "Supplies have appeared. They are coming again...", 4.0)


func _start_wave(n: int) -> void:
	wave = n
	_queue = _wave_list(n)
	_queue.shuffle()
	if "boss" in _queue:
		# The boss comes first, with a roar that shakes the whole dungeon.
		_queue.erase("boss")
		_queue.push_front("boss")
		hud.show_message("WAVE %d" % n, "The Pit Lord awakens in the ritual chamber.", 4.0)
		FpsSfx.play_2d(self, "roar", 4.0, 0.7)
	else:
		hud.show_message("WAVE %d" % n, "%d demons" % _queue.size(), 3.0)
		FpsSfx.play_2d(self, "portal", -2.0, 0.6)
	_spawn_timer = 1.5


func _wave_list(n: int) -> Array:
	var list: Array = []
	var add := func(kind: String, count: int) -> void:
		for i in count:
			list.append(kind)
	match n:
		2:
			add.call("imp", 6)
			add.call("minion", 3)
		3:
			add.call("minion", 6)
			add.call("imp", 4)
			add.call("gargoyle", 2)
			add.call("hero", 1)
		4:
			add.call("brute", 2)
			add.call("imp", 6)
			add.call("gargoyle", 4)
			add.call("hero", 2)
		5:
			add.call("brute", 3)
			add.call("minion", 6)
			add.call("hero", 3)
			add.call("gargoyle", 4)
			add.call("imp", 4)
		_:
			if n == boss_wave or (n > boss_wave and (n - boss_wave) % 3 == 0):
				list.append("boss")
				add.call("imp", 6)
				add.call("minion", 4)
			else:
				var budget := 30 + n * 8
				var kinds := COST.keys()
				while budget > 0:
					var k: String = kinds[_rng.randi() % kinds.size()]
					list.append(k)
					budget -= COST[k]
	return list


## A portal far from the player and preferably out of sight.
func _pick_spawn_point() -> Vector3:
	var best := level.wave_spawns[0]
	var best_score := -INF
	var space := get_world_3d().direct_space_state
	for p in level.wave_spawns:
		var d := p.distance_to(player.global_position)
		var score := minf(d, 40.0) + _rng.randf() * 10.0
		if d < 12.0:
			score -= 100.0
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, player.head.global_position, 1)
		if space.intersect_ray(q).is_empty():
			score -= 25.0
		if score > best_score:
			best_score = score
			best = p
	return best


func _portal_fx(pos: Vector3, big: bool) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.15, 0.05)
	light.light_energy = 6.0 if big else 3.0
	light.omni_range = 14.0 if big else 8.0
	light.light_volumetric_fog_energy = 4.0
	add_child(light)
	light.global_position = pos + Vector3(0, 1.5, 0)
	var tw := light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 1.2)
	tw.tween_callback(light.queue_free)
	FpsSfx.play_3d(self, pos + Vector3.UP, "portal", 0.0 if not big else 6.0, _rng.randf_range(0.8, 1.1), 50.0)


func _on_player_died() -> void:
	_queue.clear()
