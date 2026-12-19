class_name DuelSettings
extends Resource
## THE DUEL TEST (data/duel_settings.tres): a tight fight, the boss against the
## hero with a FEW helper demons, to test the core loop:
##   the hero telegraphs -> you dodge or parry -> you punish -> he adapts.
## Turn "duel_test_mode" OFF to get the old horde game back (normal form,
## big hordes, rage meter, F to transform). Nothing of the horde was deleted.
## Double-click data/duel_settings.tres in Godot to change the numbers.

## ON = the duel test. OFF = the horde game.
@export var duel_test_mode: bool = true

@export_group("Helpers (demons in the duel)")
## Never more than this many demons at once.
@export_range(0, 20) var max_active_demons: int = 7
## At most this many brutes at once (the rest are imps).
@export_range(0, 5) var max_brutes: int = 1
## When no brute is alive, a refill is a brute with this chance.
@export_range(0.0, 1.0) var brute_chance: float = 0.25
## Seconds between two refills (when there are fewer than max_active_demons).
@export_range(0.2, 20.0) var seconds_between_refills: float = 2.5
## How many imps come in one refill.
@export_range(1, 6) var imps_per_refill: int = 2

@export_group("The hero in the duel")
## His health in the duel is his normal health times this (the horde is gone).
@export_range(0.05, 2.0) var hero_health_mult: float = 0.4
## After his counter attacks in a stance he is OPEN for this long (your punish window).
@export_range(0.2, 4.0) var open_seconds: float = 1.3
## How long a stance lasts after he adapts (unless you break it).
@export_range(2.0, 60.0) var stance_seconds: float = 15.0
## He adapts after this many identical moves in a row.
@export_range(2, 6) var adapt_after: int = 3
## GUARD STANCE: your Fast Slash from the front does only this much.
@export_range(0.0, 1.0) var guard_front_damage: float = 0.3

@export_group("Fast Slash (left click)")
@export var slash_damage: float = 30.0
@export var slash_range: float = 3.6
@export var slash_arc_degrees: float = 120.0
## Time from the click until the hit (the orange cone fills up).
@export var slash_windup: float = 0.2
## After the hit the boss can't move or act for this long (committed).
@export var slash_recovery: float = 0.22
@export var slash_cooldown: float = 0.15

@export_group("Heavy Break (right click)")
@export var break_damage: float = 80.0
@export var break_radius: float = 3.0
## Time from the click until the hit (the red circle fills up).
@export var break_windup: float = 0.7
@export var break_recovery: float = 0.45
@export var break_cooldown: float = 1.5
## Against SHIELD UP or GUARD STANCE: damage times this, and he is staggered this long.
@export var break_vs_guard_damage: float = 1.5
@export var break_vs_guard_stagger: float = 1.6

@export_group("Dash / Parry (Space or Shift)")
@export var dash_distance: float = 5.0
@export var dash_seconds: float = 0.18
## For this long after you press it, a hero attack that hits you is PARRIED.
@export var parry_window: float = 0.3
## A parried hero is stunned this long.
@export var parry_stun: float = 1.2
@export var dash_recovery: float = 0.15
@export var dash_cooldown: float = 1.0

static var _current: DuelSettings


## The settings in data/duel_settings.tres (loaded once).
static func current() -> DuelSettings:
	if _current == null:
		_current = load("res://data/duel_settings.tres")
		# "--horde" on the command line plays the old horde game.
		if "--horde" in OS.get_cmdline_user_args():
			_current = _current.duplicate()
			_current.duel_test_mode = false
	return _current


## True while the duel test is on.
static func enabled() -> bool:
	return current().duel_test_mode
