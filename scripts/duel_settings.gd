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
## A brute in the duel stands still and smashes the hero when he comes this
## close (edge to edge, meters). The ring on the floor shows it.
@export_range(0.5, 6.0) var brute_reach: float = 2.0
## A brute's hit knocks the hero DOWN and leaves him open this long.
@export_range(0.5, 5.0) var brute_open_seconds: float = 1.6
## A duel brute is not a statue: it lumbers to a new spot near the hero (on
## his flank, a bit outside its reach), PLANTS itself with a stomp, glares and
## pounds its chest, then moves again. While planted its ring glows brightest.
## Walking speed = its normal speed times this.
@export_range(0.1, 1.0) var brute_walk_speed: float = 0.6
## How long it walks before it plants itself again (seconds, min-max).
@export var brute_walk_seconds: Vector2 = Vector2(1.2, 2.2)
## How long it stays planted (seconds, min-max).
@export var brute_plant_seconds: Vector2 = Vector2(1.6, 3.0)
## Where it likes to stand: this far from the hero (meters, edge to edge).
@export_range(0.5, 8.0) var brute_stand_distance: float = 3.2
## Seconds between two refills (when there are fewer than max_active_demons).
@export_range(0.2, 20.0) var seconds_between_refills: float = 2.5
## How many imps come in one refill.
@export_range(1, 6) var imps_per_refill: int = 2

@export_group("The hero in the duel")
## His health in the duel is his normal health times this (the horde is gone).
@export_range(0.05, 2.0) var hero_health_mult: float = 0.45
## After his counter attacks in a stance he is OPEN for this long (your punish window).
@export_range(0.2, 4.0) var open_seconds: float = 1.3
## How long a stance lasts after he adapts (unless you break it).
@export_range(2.0, 60.0) var stance_seconds: float = 15.0
## He adapts after this many identical moves in a row.
@export_range(2, 6) var adapt_after: int = 3
## GUARD STANCE: your Fast Slash from the front does only this much.
@export_range(0.0, 1.0) var guard_front_damage: float = 0.3

@export_group("The hero's attack patterns")
## He attacks in COMBOS of patterns (sweep, leap, spin), each with a red
## warning on the floor. After a combo he is OPEN for open_window seconds.
@export_range(1, 5) var combo_min: int = 2
@export_range(1, 6) var combo_max: int = 4
## Short pause between two patterns of a combo.
@export_range(0.0, 2.0) var pattern_gap: float = 0.25
## After a combo: he is OPEN this long (full damage from you).
@export_range(0.3, 5.0) var open_window: float = 1.3
## Hits on him while he is open do this much extra.
@export_range(1.0, 3.0) var open_damage_mult: float = 1.15
## Outside his open windows he BLOCKS hits from the front: they do this much...
@export_range(0.0, 1.0) var blocked_damage: float = 0.08
## ...and he answers with a quick counter (at most this often). Hits from
## BEHIND are never blocked: move around him while he swings!
@export_range(0.3, 5.0) var counter_cooldown: float = 0.9
## SWEEP: a wide arc in front of him.
@export var sweep_damage: float = 72.0
@export var sweep_range: float = 4.6
@export var sweep_arc_degrees: float = 150.0
@export var sweep_windup: float = 0.7
## LEAP: he jumps at where you stand (a circle shows where he lands).
@export var leap_damage: float = 95.0
@export var leap_radius: float = 2.6
@export var leap_windup: float = 0.85
@export var leap_max_distance: float = 10.0
## SPIN: a circle all around him.
@export var spin_damage: float = 60.0
@export var spin_radius: float = 3.4
@export var spin_windup: float = 0.75
## His quick counter after a block (a small arc, fast).
@export var counter_damage: float = 48.0
@export var counter_windup: float = 0.42

@export_group("Hero types and phases")
## Which hero comes: "rotate" = Knight in round 1, Archer in round 2, Priest
## in round 3, Knight again in round 4... Or always the same type.
## (Debug key F8 or 7 switches to the next type at once.)
@export_enum("rotate", "knight", "archer", "priest") var hero_type: String = "rotate"
## Below this much health (0.66 = 66 %) he unlocks his PHASE 2 attacks.
@export_range(0.1, 1.0) var phase2_at: float = 0.66
## Below this much health he is ENRAGED: faster combos, but LONGER openings.
@export_range(0.0, 1.0) var enraged_at: float = 0.33
## ENRAGED: his warnings fill this much faster (0.8 = 20 % less time)...
@export_range(0.4, 1.0) var enraged_windup_mult: float = 0.8
## ...his combos are this many attacks longer...
@export_range(0, 3) var enraged_extra_combo: int = 1
## ...and his OPEN window after a combo lasts this much longer.
@export_range(1.0, 3.0) var enraged_open_mult: float = 1.2

@export_group("He reads your dodges")
## After this many dashes in the same direction (out of your last 4) he
## starts to aim where you dodge to. Mix your dodges and he forgets.
@export_range(2, 4) var read_dodge_after: int = 3
## How far (meters) towards your favourite side he aims.
@export var read_dodge_offset: float = 2.8

@export_group("Knight attacks (phase 2)")
## CHAIN STRIKE: two quick small cones, then a slow HEAVY one. Dash too early
## and the heavy blow catches you.
@export var chain_damage: float = 36.0
@export var chain_heavy_damage: float = 92.0
@export var chain_range: float = 3.6
@export var chain_quick_windup: float = 0.38
@export var chain_heavy_windup: float = 1.0
## SHIELD CHARGE: a long red stripe, then he runs along it with his shield.
@export var charge_damage: float = 80.0
@export var charge_length: float = 12.0
@export var charge_width: float = 2.0
@export var charge_windup: float = 0.85
## SHIELD THROW: a boomerang that flies out and back. While it is out he
## has NO SHIELD: he can't block!
@export var throw_damage: float = 45.0
@export var throw_range: float = 11.0
@export var throw_windup: float = 0.6
@export var throw_flight_seconds: float = 1.4

@export_group("Archer attacks")
## Archers keep this far away from you (meters). Close in!
@export var archer_keep_distance: float = 8.0
## PIERCING SHOT: a red line, then an arrow flies along it.
@export var shot_damage: float = 40.0
@export var shot_length: float = 17.0
@export var shot_width: float = 1.3
@export var shot_windup: float = 0.75
## TRIPLE SHOT (phase 2): three lines in a fan.
@export var triple_spread_degrees: float = 24.0
## DISENGAGE (phase 2): a red circle at his feet, he flips back and it explodes.
@export var disengage_distance: float = 6.0
@export var disengage_damage: float = 52.0
@export var disengage_radius: float = 2.6
@export var disengage_windup: float = 0.55

@export_group("Priest attacks")
## Priests stay at this distance.
@export var priest_keep_distance: float = 5.0
## LIGHT RAIN (and the archer's ARROW RAIN): several small circles; find the gaps.
@export var rain_damage: float = 44.0
@export_range(2, 10) var rain_circles: int = 5
@export var rain_radius: float = 1.6
@export var rain_spread: float = 4.5
@export var rain_windup: float = 1.0
## HOLY RING: a ring grows out from him. DASH THROUGH IT (the dash makes you safe).
@export var ring_damage: float = 60.0
@export var ring_max_radius: float = 11.0
@export var ring_speed: float = 6.5
@export var ring_width: float = 0.9
@export var ring_windup: float = 0.7
## HEALING SIGIL (phase 2): a golden sigil that heals him until you break it.
@export var sigil_health: float = 150.0
## Healing per second, as a part of his max health (0.015 = 1.5 %).
@export var sigil_heal_per_second: float = 0.02
@export var sigil_cooldown: float = 14.0

@export_group("Boss attacks you buy (War Table, keys 1 2 3)")
## FIRE BREATH: a cone of fire. Never blocked (it burns around his shield).
@export var fire_breath_damage_per_second: float = 55.0
@export var fire_breath_seconds: float = 1.0
@export var fire_breath_range: float = 6.5
@export var fire_breath_arc_degrees: float = 60.0
@export var fire_breath_cooldown: float = 7.0
## HORN CHARGE: you rush forward. A hit staggers him (OPEN).
@export var horn_charge_damage: float = 65.0
@export var horn_charge_distance: float = 9.0
@export var horn_charge_windup: float = 0.3
@export var horn_charge_stagger: float = 0.8
@export var horn_charge_cooldown: float = 6.0
## EARTHQUAKE: the ground erupts around you and knocks him DOWN.
@export var earthquake_damage: float = 50.0
@export var earthquake_radius: float = 6.0
@export var earthquake_windup: float = 0.6
@export var earthquake_cooldown: float = 15.0
## WING GUST: blows him away and CANCELS his attack (push him into your brute!).
@export var wing_gust_damage: float = 15.0
@export var wing_gust_range: float = 7.0
@export var wing_gust_arc_degrees: float = 90.0
@export var wing_gust_push: float = 24.0
@export var wing_gust_cooldown: float = 6.0

@export_group("More boss attacks")
## BLOOD WHIP: a long lash that PULLS him to you and cancels his attack.
@export var blood_whip_damage: float = 30.0
@export var blood_whip_range: float = 9.0
@export var blood_whip_pull: float = 18.0
@export var blood_whip_cooldown: float = 6.0
## SHADOW STEP: you teleport BEHIND him and strike his back (never blocked).
@export var shadow_step_damage: float = 50.0
@export var shadow_step_range: float = 12.0
@export var shadow_step_cooldown: float = 8.0
## DEMON ROAR: all your demons storm him at once.
@export var demon_roar_storm_seconds: float = 5.0
@export var demon_roar_cooldown: float = 14.0
## HELLFIRE PILLARS: pillars of fire erupt in a line where you aim.
@export var pillars_damage: float = 55.0
@export_range(1, 8) var pillars_count: int = 3
@export var pillars_spacing: float = 2.6
@export var pillars_radius: float = 1.5
@export var pillars_windup: float = 0.5
@export var pillars_cooldown: float = 8.0
## SOUL CHAINS: a chain that slows him and stops his blocking for a while.
@export var chains_damage: float = 20.0
@export var chains_range: float = 10.0
@export var chains_seconds: float = 3.0
@export_range(0.0, 0.9) var chains_slow: float = 0.6
@export var chains_cooldown: float = 10.0

@export_group("Attack upgrades and move variants")
## Burning floor (Wall of Fire, Burning Claws, Ember Dash): damage per second.
@export var fire_patch_dps: float = 30.0
## Wall of Fire (Fire Breath upgrade): how long the floor burns.
@export var fire_wall_seconds: float = 3.0
## Burning Claws (Fast Slash variant): how long the floor burns.
@export var burning_claws_seconds: float = 2.0
## Vampire Claws (Fast Slash variant): heal this part of the damage you deal.
@export_range(0.0, 1.0) var vampire_claws_heal: float = 0.3
## Wide Break (Heavy Break variant): the circle is this much bigger.
@export var wide_break_mult: float = 1.4
## Ember Dash (Dash variant): how long the fire trail burns.
@export var ember_dash_seconds: float = 2.5
## Riposte Dash (Dash variant): a parry also hits him for this much.
@export var riposte_dash_damage: float = 50.0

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

@export_group("Game feel (hit-stop, camera kick, knockback)")
## Freeze on impact, in seconds (0.03 - 0.06 feels punchy, more feels laggy).
@export var hitstop_slash: float = 0.035
@export var hitstop_heavy: float = 0.05
@export var hitstop_guard_break: float = 0.06
## How hard the camera is jolted in the direction of the hit (0 = off).
@export var kick_slash: float = 0.12
@export var kick_heavy: float = 0.35
## How far the hero is pushed (speed; he slides about speed² / (2 x decay) m).
@export var knockback_slash: float = 6.0
@export var knockback_heavy: float = 11.0
## How fast his push stops. Higher = shorter, crisper slide.
@export var hero_knockback_decay: float = 60.0
## Hit flash colour after a heavy hit (first white, then this).
@export var heavy_flash_color: Color = Color(1.0, 0.5, 0.12, 0.8)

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
