class_name WaveManager
extends Node
## THE ENDLESS HORDE (Brotato-style chaos).
## When a round starts, demons pour in through the gates NON-STOP, more and more
## of them (full speed after get_duration() seconds), while the boss fights in
## the middle of it. Most packs use the main gate (Shift Gates, horde_control.gd).
##
## Which demons come is decided by your BUILD: every upgrade card of a family
## makes its demon show up more often (Swarm -> imps, Poison -> minions,
## Brute -> brutes, Flyer -> gargoyles). Pacts push it even harder.
## All the numbers below can be changed in the Inspector (select WaveManager in main.tscn).

## Sent when the horde phase is over and the boss should jump in.
signal horde_time_up

## How long the horde phase lasts before the boss jumps in (seconds), at most.
## The first rounds are short (first_round_duration) and every round adds duration_per_round.
@export var horde_duration: float = 60.0
@export var first_round_duration: float = 25.0
@export var duration_per_round: float = 5.0
## Packs per second at the start and at the end of the horde phase (round 1).
@export var packs_per_second_start: float = 0.7
@export var packs_per_second_end: float = 1.7
## Every round after the first, the horde comes this much faster (0.12 = +12 %).
@export var rate_per_round: float = 0.07
## While the boss fights, the horde keeps coming at this fraction of the speed.
@export var boss_phase_rate: float = 0.35
## Every round after the first, the demons of the horde get this much more health and damage.
@export var troop_power_per_round: float = 0.08
## Never more troops than this alive at once (keeps the game smooth).
@export var max_alive: int = 130

## Base share of each demon in the horde (bigger = more often).
const BASE_WEIGHT := {"imp": 40.0, "minion": 25.0, "gargoyle": 20.0, "brute": 15.0,
	"hellhound": 22.0, "spitter": 18.0, "bloater": 10.0, "shade": 16.0}
## New demons join the horde in later rounds (see "unlock_round" in minion_data.gd).
## In the round a demon is new, it comes this many times more often (so you notice it).
const NEW_DEMON_BOOST := 1.6
## Which upgrade family (tag) makes which demon come more often.
const FAMILY_FOR_TROOP := {"imp": "swarm", "minion": "poison", "gargoyle": "flyer", "brute": "brute",
	"hellhound": "beast", "shade": "beast", "spitter": "fire", "bloater": "fire"}
## Each card of a demon's family: +35 % share for that demon.
const WEIGHT_PER_CARD := 0.35
## Seconds the red warning mark shows before a pack comes out.
const SPAWN_WARNING := 0.6

var running: bool = false
var boss_phase: bool = false
## Seconds left before the boss jumps in.
var time_left: float = 0.0
var round_number: int = 1
var spawned_total: int = 0
## The gate the boss chose, and the share of packs that use it (-1 = all random).
var favored_gate: int = -1
var favored_share: float = 0.0

var _boss: Boss
var _elapsed: float = 0.0
var _spawn_budget: float = 0.0


func start(boss: Boss, round_num: int) -> void:
	_boss = boss
	round_number = round_num
	running = true
	boss_phase = false
	_elapsed = 0.0
	_spawn_budget = 1.5  # A few packs right away.
	if Features.duel_test_mode:
		_spawn_budget = 0.0  # The first imp pair right away.
	spawned_total = 0
	time_left = get_duration()


func stop() -> void:
	running = false


## The boss has jumped in: the horde keeps coming, slower.
func enter_boss_phase() -> void:
	boss_phase = true
	time_left = 0.0


func get_duration() -> float:
	var base := minf(first_round_duration + duration_per_round * (round_number - 1), horde_duration)
	return base + (_boss.bonus("horde_duration") if _boss else 0.0)


## How hard the horde comes, from upgrades (Endless Hordes, Cheap Labor, War Chest...).
func get_intensity() -> float:
	var bonus := _boss.bonus("horde_rate") + _boss.bonus("troop_cost") + _boss.bonus("mana_budget") / 4.0
	return maxf(1.0 + bonus / 100.0, 0.3) * (1.0 + rate_per_round * (round_number - 1))


## Packs per second right now.
func get_rate() -> float:
	var t := clampf(_elapsed / maxf(get_duration(), 1.0), 0.0, 1.0)
	var rate := lerpf(packs_per_second_start, packs_per_second_end, t) * get_intensity()
	return rate * boss_phase_rate if boss_phase else rate


## The share of each demon type, from the build.
func get_weights() -> Dictionary:
	var weights := {}
	for troop_type in BASE_WEIGHT:
		var unlock := WaveManager.unlock_round_for(_boss, troop_type)
		if round_number < unlock:
			continue
		var w: float = BASE_WEIGHT[troop_type]
		w *= 1.0 + WEIGHT_PER_CARD * _boss.tag_count(FAMILY_FOR_TROOP[troop_type])
		# "Cheaper" demons come more often, "more expensive" ones (pact drawbacks) less.
		w *= maxf(1.0 + _boss.bonus(troop_type + "_cost") / 100.0, 0.15)
		if round_number == unlock and unlock > 1:
			w *= NEW_DEMON_BOOST
		weights[troop_type] = w
	return weights


func _process(delta: float) -> void:
	if not running or _boss == null:
		return
	_elapsed += delta
	if Features.duel_test_mode:
		_duel_process(delta)
		return
	# The horde never stops in a round now (the boss fights inside it from the start).
	# get_duration() is only how long the horde takes to reach full speed.
	time_left = maxf(get_duration() - _elapsed, 0.0)
	_spawn_budget += get_rate() * delta
	while _spawn_budget >= 1.0:
		_spawn_budget -= 1.0
		if get_tree().get_nodes_in_group("minions").size() >= max_alive:
			_spawn_budget = 0.0
			break
		_spawn_pack(_pick_type())


func _pick_type() -> String:
	var weights := get_weights()
	var total := 0.0
	for troop_type in weights:
		total += weights[troop_type]
	var roll := randf() * total
	for troop_type in weights:
		roll -= weights[troop_type]
		if roll <= 0.0:
			return troop_type
	return "imp"


## Duel test: no horde. A pair of imps every DUEL_IMP_EVERY seconds, never more than
## Features.DUEL_MAX_IMPS alive. They are helpers: interrupts and marks.
const DUEL_IMP_EVERY := 4.0


func _duel_process(delta: float) -> void:
	time_left = 0.0
	_spawn_budget -= delta
	if _spawn_budget > 0.0:
		return
	_spawn_budget = DUEL_IMP_EVERY
	var alive := get_tree().get_nodes_in_group("minions").size()
	var free := Features.DUEL_MAX_IMPS - alive
	if free <= 0:
		return
	var gate: Vector2 = Arena.GATES[randi() % Arena.GATES.size()]
	var spot := Arena.to_px(gate - gate.normalized() * 1.5)
	Effects.spawn_ring(_boss.get_parent(), spot, 1.0, Color(1, 0.3, 0.1, 0.5), 0.4)
	for i in mini(2, free):
		_boss.spawn_one("imp", spot + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * Arena.PX)
		spawned_total += 1


## Shift Gates: "packs" packs at once out of one gate.
func burst_from_gate(gate: int, packs: int) -> void:
	if not running or Features.duel_test_mode:
		return
	for i in packs:
		_spawn_pack(_pick_type(), gate)


func _spawn_pack(troop_type: String, forced_gate: int = -1) -> void:
	# Most packs come out of the main gate (Shift Gates, see horde_control.gd).
	var gate_index := randi() % Arena.GATES.size()
	if forced_gate >= 0:
		gate_index = forced_gate
	elif favored_gate >= 0 and randf() < favored_share:
		gate_index = favored_gate
	var gate: Vector2 = Arena.GATES[gate_index]
	# Move the pack a little into the arena so it doesn't start inside the wall (meters).
	var inward := -gate.normalized() * 1.5
	var spot := Arena.to_px(gate + inward + Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5)))
	# A red warning mark shows where the demons will come out, a moment before they do.
	var color: Color = MinionData.INFO[troop_type]["color"]
	Effects.spawn_ring(_boss.get_parent(), spot, 1.6, Color(1, 0.1, 0.05, 0.55), SPAWN_WARNING)
	Effects.spawn_ring(_boss.get_parent(), spot, 0.8, color * Color(1, 1, 1, 0.7), SPAWN_WARNING)
	await get_tree().create_timer(SPAWN_WARNING, false).timeout
	if not running:
		return
	Effects.spawn_sparks(_boss.get_parent(), spot, color, 14, 5.0, 0.12)
	var spawned := _boss.spawn_troops(troop_type, spot)
	spawned_total += spawned.size()
	var power := 1.0 + troop_power_per_round * (round_number - 1)
	for minion in spawned:
		minion.max_health *= power
		minion.health = minion.max_health
		minion.damage *= power
		minion.poison_dps *= power
	if boss_phase:
		for minion in spawned:
			(minion as Minion).rally(_boss.rally_damage_bonus * _boss.mult("rally_bonus"), _boss.rally_speed_bonus)


## Round a demon type first shows up. Dark Altar perks ("unlock_hellhound"...) bring them earlier.
const EARLY_UNLOCK := {"hellhound": 1, "spitter": 2, "bloater": 3, "shade": 4}

static func unlock_round_for(boss: Boss, troop_type: String) -> int:
	var unlock := MinionData.unlock_round(troop_type)
	if boss and boss.bonus("unlock_" + troop_type) > 0.0 and EARLY_UNLOCK.has(troop_type):
		unlock = mini(unlock, EARLY_UNLOCK[troop_type])
	return unlock
