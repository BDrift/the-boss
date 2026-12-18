class_name HordeSettings
extends Resource
## ALL the numbers for the horde (the spawn director in wave_manager.gd).
## They live in data/horde_settings.tres: double-click that file in Godot and
## change the numbers with the sliders in the Inspector. No code needed.

@export_group("How many demons")
## The director keeps AT LEAST this many demons alive in round 1...
@export_range(0, 200) var min_alive_first_round: int = 30
## ...growing to this many in the last round (round "last_round").
@export_range(0, 300) var min_alive_last_round: int = 110
@export_range(1, 30) var last_round: int = 12
## Never more than this many demons at once (keeps the game smooth).
@export_range(10, 400) var max_alive: int = 140
## Brutes are big, strong tanks: never more than this many alive at once
## in round 1, growing to max_brutes_last_round in the last round.
@export_range(0, 20) var max_brutes_first_round: int = 2
@export_range(0, 40) var max_brutes_last_round: int = 6

@export_group("Pace")
## Seconds between two packs at the start of the horde...
@export_range(0.1, 5.0) var start_seconds_between_packs: float = 0.9
## ...and after "ramp_seconds" (it gets faster and faster in between).
@export_range(0.05, 5.0) var end_seconds_between_packs: float = 0.3
@export_range(1.0, 300.0) var ramp_seconds: float = 55.0
## The very first pack comes after this many seconds.
@export_range(0.0, 10.0) var first_pack_delay: float = 0.4
## Seconds the warning ring is shown on the floor before demons appear.
@export_range(0.1, 3.0) var warning_time: float = 0.8
## How often a pack appears in the dark near the hero instead of at a gate.
@export_range(0.0, 1.0) var near_hero_chance: float = 0.4
## Packs near the hero appear this far from him (meters, min and max).
@export var near_hero_distance := Vector2(8.0, 13.0)

@export_group("Keep the hero alive (the boss finishes him)")
## Demons hit this hard during the horde (0.6 = 60 % of their normal damage).
## In the boss fight they hit at full strength again.
@export_range(0.1, 2.0) var demon_damage_in_horde: float = 0.5
## The director aims for the hero to have about this much health left
## (0.4 = 40 %) when the rage meter is full...
@export_range(0.0, 1.0) var hero_health_at_full_rage: float = 0.4
## ...and stops sending new packs while he is more than this far below that
## curve (0.1 = 10 % of his health). The demons already there keep fighting.
@export_range(0.0, 0.5) var mercy_margin: float = 0.06

@export_group("Surges (three peaks per round)")
## When the rage meter passes these values, a SURGE starts: packs come much
## faster for a few seconds, followed by a short breather.
@export var surge_at_rage: Array[float] = [25.0, 55.0, 85.0]
@export_range(0.5, 20.0) var surge_seconds: float = 5.0
## During a surge packs come this many times faster.
@export_range(1.0, 10.0) var surge_speed: float = 3.0
@export_range(0.0, 20.0) var breather_seconds: float = 3.0
## During the breather packs come this much slower (0.35 = about 3x slower).
@export_range(0.05, 1.0) var breather_speed: float = 0.35

@export_group("Spawn patterns (how often each one comes)")
## One clump of demons at a gate or near the hero.
@export_range(0.0, 100.0) var pattern_clump: float = 50.0
## Demons appear all around the hero at once.
@export_range(0.0, 100.0) var pattern_ring: float = 15.0
## A line of demons storms in from a gate.
@export_range(0.0, 100.0) var pattern_line: float = 15.0
## Two clumps attack from both sides of the hero.
@export_range(0.0, 100.0) var pattern_flanks: float = 20.0
## How far from the hero the ring appears (meters).
@export_range(4.0, 20.0) var ring_distance: float = 10.0
## During a surge, the big patterns (ring, line, flanks) come this much more often.
@export_range(1.0, 10.0) var surge_pattern_boost: float = 2.5

@export_group("Elites")
## Chance that a demon is a golden ELITE (0.03 = 3 %). Upgrades add to it.
@export_range(0.0, 1.0) var elite_chance: float = 0.03
@export var elite_health: float = 3.0
@export var elite_damage: float = 1.6
@export var elite_size: float = 1.35


## How many demons the director keeps alive at least in this round.
func max_brutes_in_round(round_number: int) -> int:
	var t := clampf(float(round_number - 1) / maxf(last_round - 1, 1), 0.0, 1.0)
	return roundi(lerpf(max_brutes_first_round, max_brutes_last_round, t))


func min_alive_in_round(round_number: int) -> int:
	var t := clampf(float(round_number - 1) / maxf(last_round - 1, 1), 0.0, 1.0)
	return roundi(lerpf(min_alive_first_round, min_alive_last_round, t))
