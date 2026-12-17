class_name WaveManager
extends Node
## Sends the planned waves (hordes) into the arena, one after another.
## A new wave comes when the previous one is dead, or when the player
## presses Space (send_next_wave()).

## Sent every time a wave enters the arena. index starts at 0.
signal wave_sent(index: int, total: int)

## Minimum seconds between two waves (so they don't all arrive at once).
const MIN_TIME_BETWEEN_WAVES := 1.5

## Each wave is a Dictionary: troop type -> number of packs, e.g. {"imp": 2, "brute": 1}.
var waves: Array = []
var next_wave_index: int = 0
var running: bool = false

var _boss: Boss
var _time_since_last_wave: float = 0.0


func start(planned_waves: Array, boss: Boss) -> void:
	_boss = boss
	# Skip empty waves.
	waves = planned_waves.filter(func(w): return _pack_count(w) > 0)
	next_wave_index = 0
	running = true
	_time_since_last_wave = 0.0
	if has_more_waves():
		send_next_wave()


func stop() -> void:
	running = false


func has_more_waves() -> bool:
	return next_wave_index < waves.size()


func send_next_wave() -> void:
	if not running or not has_more_waves():
		return
	var wave: Dictionary = waves[next_wave_index]
	# Packs are spread over the gates (Arena.GATES), starting at a random one,
	# so the hero gets attacked from several sides at once.
	var gate_index := randi() % Arena.GATES.size()
	for troop_type in wave:
		for pack in wave[troop_type]:
			var gate: Vector2 = Arena.GATES[gate_index % Arena.GATES.size()]
			gate_index += 1
			# Move the pack a little into the arena so it doesn't start inside the wall (meters).
			var inward := -gate.normalized() * 1.5
			var spot := gate + inward + Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
			_boss.spawn_troops(troop_type, Arena.to_px(spot))
	next_wave_index += 1
	_time_since_last_wave = 0.0
	wave_sent.emit(next_wave_index - 1, waves.size())


## Sends every wave that is still waiting, all at once (used when the boss
## jumps in: the whole army charges with him).
func send_all_remaining() -> int:
	var sent := 0
	while running and has_more_waves():
		send_next_wave()
		sent += 1
	return sent


func _process(delta: float) -> void:
	if not running:
		return
	_time_since_last_wave += delta
	# The current wave is dead: send the next one automatically.
	if has_more_waves() and _time_since_last_wave > MIN_TIME_BETWEEN_WAVES \
			and get_tree().get_nodes_in_group("minions").is_empty():
		send_next_wave()


func _pack_count(wave: Dictionary) -> int:
	var total := 0
	for troop_type in wave:
		total += wave[troop_type]
	return total
