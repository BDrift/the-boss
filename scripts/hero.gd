class_name Hero
extends Unit
## The hero: an AI that comes in through the door to kill the boss.
## He is meant to feel smart, and to be READABLE: what he is doing right now
## is written above his head (his STATE), and every state is a chance for you.
##
## STATES
## - HUNTING YOU: you came too close (or roared). He goes for the boss and
##   ignores the demons, so they get free hits (+25 % damage).
## - SHIELD UP: many hits in a short time make him raise his shield. Hits from
##   the FRONT barely hurt, hits from BEHIND hurt extra. Flank him!
## - EXHAUSTED: after a long fight (or after his whirlwind) he has to catch
##   his breath. Slow, no attacks, takes +50 % damage. Your moment!
## - DOWN: a brute knocked him over (or you shoved him while exhausted).
##   IMPS hitting him while he is down PUNISH him (triple damage).
## Imps and minions alone barely scratch him; the damage comes from combos,
## brutes, gargoyle dives and in the end from you.
##
## OTHER SMART MOVES
## - He picks targets with a score (one-hit kills, guards, poisoners, elites;
##   a brute close by taunts him) and fights his way OUT of big crowds.
## - Against the boss he uses TELEGRAPHED attacks (a warning on the floor):
##   a heavy strike and a long lunge. He circles you between attacks and
##   dodges now and then, but never while winding up: punish him!
## - Once per round he drinks a potion when his health gets low.
## - He REMEMBERS what you do most and gets HABITS (hero_counters.gd): new
##   behaviour, never a plain resistance. Look for has_counter() below.
##
## DUEL TEST (data/duel_settings.tres): he watches your last moves. After the
## same move 3 times in a row he ADAPTS: he takes a STANCE that changes how he
## fights, and every stance has a clear punish window ("OPEN!"):
##   3x Fast Slash  -> GUARD STANCE: blocks slashes from the front and ripostes.
##                     Heavy Break cracks it (long stagger).
##   3x Heavy Break -> LIGHT FEET: sidesteps the Break and counter-lunges.
##                     Dash/parry the lunge, or punish him after it (OPEN!).
##   3x Dash/Parry  -> PATIENT: waits out your parry, then swings an
##                     UNPARRYABLE overhead. Step out, then punish (OPEN!).
## In the duel he attacks in COMBOS of 2-3 patterns with red floor warnings
## (SWEEP = arc in front, LEAP = jumps at you, SPIN = circle around him).
## After a combo he is OPEN: full damage. Outside that he BLOCKS hits from
## the front and counters; hits from BEHIND always land. A brute that hits
## him knocks him DOWN and opens him up too.

@export_group("Base stats (round 1)")
## The hero is VERY strong: the horde wears him down over about a minute,
## and the boss has to finish him off himself.
@export var base_health: float = 4500.0
@export var base_damage: float = 26.0
@export var move_speed: float = 5.5
## Reach of his sword, measured from his edge to the target's edge.
@export var attack_range: float = 0.9
@export var attack_cooldown: float = 0.5
## His hits on the BOSS do only this much of his damage (0.45 = 45 %), so the
## boss fight lasts a while even though he shreds demons.
@export var damage_vs_boss: float = 0.45
## Imps and minions only scratch him: their hits and poison do this much
## (0.2 = 20 %), unless he is DOWN (then imps PUNISH him).
@export var small_demon_damage: float = 0.2

@export_group("Cleave (his sword hits everything in front of him)")
## Half the angle of the swing, in degrees (75 = a 150 degree arc in front of him).
@export var cleave_half_angle: float = 75.0
## How far the swing reaches, from his edge to the enemy's edge.
@export var cleave_reach: float = 2.0
## Damage to the other enemies in the swing (0.75 = 75 % of a normal hit).
@export var cleave_damage_fraction: float = 1.0

@export_group("Scaling per round")
## Extra health for every round after the first (a fixed amount, not %,
## so late rounds don't explode). Round 5 = base_health + 4 * health_per_round.
@export var health_per_round: float = 600.0
## Extra damage for every round after the first.
@export var damage_per_round: float = 3.5

@export_group("Attacks on the boss (telegraphed)")
## The heavy strike: a circle in front of him fills up, then the blow lands.
@export var strike_windup: float = 0.45
@export var strike_damage_mult: float = 2.4
@export var strike_radius: float = 1.7
@export var strike_cooldown: float = 1.0
## He starts a strike when the boss is this close (edge to edge).
@export var strike_start_distance: float = 1.5
## The lunge: a strip on the floor fills up, then he dashes along it.
@export var lunge_windup: float = 0.55
@export var lunge_distance: float = 7.0
@export var lunge_width: float = 1.6
@export var lunge_damage_mult: float = 3.0
@export var lunge_cooldown: float = 5.0

@export_group("States (shown above his head)")
## HUNTING YOU: the boss in normal form comes this close (meters) -> he hunts him...
@export var hunt_range: float = 5.0
## ...for this long (longer while you stay close).
@export var hunt_seconds: float = 5.0
## While hunting, demons hit him this much harder (he ignores them).
@export var hunted_damage_taken: float = 1.25
## SHIELD UP: this many hits within 2 seconds make him raise his shield...
@export var shield_after_hits: int = 10
@export var shield_seconds: float = 3.0
@export var shield_cooldown: float = 9.0
## ...hits from the front do this much, hits from behind this much.
@export var shield_front: float = 0.25
@export var shield_back: float = 1.5
## EXHAUSTED: after this many seconds of fighting without a break...
@export var exhausted_after_fighting: float = 14.0
@export var exhausted_seconds: float = 2.5
## ...and he takes this much damage while exhausted.
@export var exhausted_damage_taken: float = 1.5
## DOWN: how long he lies on the ground after a brute hit...
@export var down_seconds: float = 1.3
## ...and how long before he can be knocked down again.
@export var down_cooldown: float = 6.0
## IMPS hitting him while he is DOWN do this much damage (the punish combo).
@export var punish_damage: float = 3.0

@export_group("Smart moves")
## With this many demons around him (within 3.5 m) he tries to get out of the crowd.
@export var crowd_limit: int = 6
## Once per round, below this much health, he drinks a potion...
@export var potion_at_health: float = 0.3
## ...that heals this much of his max health.
@export var potion_heal: float = 0.12

@export_group("Dodging")
@export var dodge_speed: float = 13.0
@export var dodge_duration: float = 0.25
@export var dodge_cooldown: float = 2.0

## Habit name -> level, e.g. {"whirlwind": 1, "boss_hunter": 2} (hero_counters.gd).
var counters: Dictionary = {}
var damage: float = 11.0
var dodge_chance: float = 0.3
var round_number: int = 1
## False while the player is planning (the hero just waits at the door).
var active: bool = false
## His state right now: "", "hunting", "shield", "exhausted" or "down".
var state: String = ""
## Where the last hit came from (demons set this before they hit him).
var incoming_from: Vector3 = Vector3.ZERO
## True for the hero of the last round (ProgressionList.RUN_ROUNDS): the Champion.
var is_champion: bool = false

var _attack_cooldown_left: float = 0.0
var _dodge_cooldown_left: float = 0.0
var _dodge_time_left: float = 0.0
var _dodge_dir: Vector3 = Vector3.ZERO
var _spin_cooldown_left: float = 1.0
var _bow_cooldown_left: float = 0.5
var _time: float = 0.0
var _fear_time_left: float = 0.0
var _stagger_left: float = 0.0
var _fear_from: Vector3 = Vector3.ZERO
# Telegraphed attacks on the boss.
var _windup_left: float = 0.0
var _windup_kind: String = ""
var _windup_dir: Vector3 = Vector3.FORWARD
var _windup_center: Vector3 = Vector3.ZERO
var _lunge_cooldown_left: float = 2.0
var _dash_left: float = 0.0
var _dash_hit: bool = false
const LUNGE_DASH_TIME := 0.2
var _potions_left: int = 1
# States.
var _state_left: float = 0.0
var _state_label: Label3D
var _shield_cooldown_left: float = 0.0
var _down_cooldown_left: float = 0.0
var _hit_times: Array[float] = []
var _fight_time: float = 0.0
var _looking_up_left: float = 0.0
var _combo_text_left: float = 0.0

## Sent when he adapts to you (duel test) or drops his stance ("" = none).
signal stance_changed(stance: String)
## His stance in the duel test: "", "guard", "evasive" or "patient".
var stance: String = ""
var _stance_left: float = 0.0
var _same_move: String = ""
var _same_count: int = 0
var _riposte_ready: bool = false
var _counter_lunge_ready: bool = false
var _open_after_dash: bool = false
var _overhead_ready: bool = false
var _unparryable: bool = false
# Duel attack patterns (sweep / leap / spin in combos, then OPEN).
var _duel_open_left: float = 0.0
var _pattern_gap_left: float = 0.0
var _combo_left: int = 0
var _counter_cooldown_left: float = 0.0
var _counter_ready: bool = false
var _brute_cooldown_left: float = 0.0
var _leap_left: float = 0.0
var _leap_from: Vector3 = Vector3.ZERO
var _leap_to: Vector3 = Vector3.ZERO
## Game time of the last punish (the automatic test takes a screenshot then).
var last_punish_time: float = -10.0
var last_brute_open_time: float = -10.0
const LEAP_TIME := 0.3

const STANCE_FOR_MOVE := {"slash": "guard", "break": "evasive", "dash": "patient"}
const STANCE_LOOK := {
	"guard": {"text": "GUARD STANCE", "color": Color(0.55, 0.8, 1.0),
		"hint": "He blocks slashes from the front and ripostes. HEAVY BREAK cracks his guard."},
	"evasive": {"text": "LIGHT FEET", "color": Color(0.6, 1.0, 0.6),
		"hint": "He sidesteps your Break and lunges back. Dash through it - he is OPEN after."},
	"patient": {"text": "PATIENT", "color": Color(1.0, 0.75, 0.35),
		"hint": "He waits out your parry, then swings an UNPARRYABLE overhead. Step out, then punish."},
}

const STATE_LOOK := {
	"hunting": {"text": "HUNTING YOU", "color": Color(1.0, 0.3, 0.25)},
	"shield": {"text": "SHIELD UP", "color": Color(0.45, 0.7, 1.0)},
	"exhausted": {"text": "EXHAUSTED", "color": Color(1.0, 0.9, 0.3)},
	"down": {"text": "DOWN!", "color": Color(1.0, 0.55, 0.15)},
}

## Nodes inside the model that are shown when the hero has a habit
## (searched anywhere inside the model, e.g. "Model/ArmL/Shield").
## If your own Blender model has nodes with these names, they work the same way.
const GEAR_NODES := {
	"whirlwind": "HolySword",
	"guard_breaker": "Amulet",
	"brute_wary": "Hammer",
	"eyes_up": "Bow",
	"boss_hunter": "Shield",
}


func _ready() -> void:
	super()
	add_to_group("hero")
	# "hero_side" = the hero and his companion (the boss's attacks hit both).
	add_to_group("hero_side")
	damage_number_color = Color(1, 0.35, 0.3)
	_state_label = Label3D.new()
	_state_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_state_label.no_depth_test = true
	_state_label.render_priority = 5
	_state_label.font_size = 64
	_state_label.pixel_size = 0.01
	_state_label.outline_size = 18
	_state_label.outline_modulate = Color(0, 0, 0, 0.9)
	_state_label.position.y = 3.0
	add_child(_state_label)
	_update_state_label()


## Called by the game manager right after spawning the hero.
func setup(round_num: int, learned_counters: Dictionary) -> void:
	round_number = round_num
	max_health = base_health + health_per_round * (round_num - 1)
	damage = base_damage + damage_per_round * (round_num - 1)
	# The Hero's Oath (harder runs, chosen in the main menu).
	max_health *= 1.0 + Progress.oath_value("hero_health") / 100.0
	damage *= 1.0 + Progress.oath_value("hero_damage") / 100.0
	_potions_left = 1 + int(Progress.oath_value("hero_potions"))
	# The last round: the Champion. Bigger, tougher, golden.
	is_champion = round_num >= ProgressionList.RUN_ROUNDS
	if is_champion:
		max_health *= 1.3
		damage *= 1.15
		base_model_scale = 1.15
		if model:
			model.scale = Vector3.ONE * base_model_scale
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.85, 0.4)
		glow.light_energy = 2.0
		glow.omni_range = 4.0
		glow.position.y = 1.6
		add_child(glow)
	if DuelSettings.enabled():
		max_health *= DuelSettings.current().hero_health_mult
	health = max_health
	dodge_chance = minf(0.3 + 0.04 * (round_num - 1), 0.6)
	counters = learned_counters.duplicate()
	_update_gear_visuals()
	var boss := _get_boss()
	if boss:
		boss.slam_started.connect(_on_boss_slam_started)
		boss.claw_started.connect(_on_boss_claw_started)
		boss.command_roared.connect(_on_boss_command_roared)
		boss.action_used.connect(_on_boss_action_used)
	health_changed.emit(health, max_health)


func has_counter(counter: String) -> bool:
	return counters.get(counter, 0) > 0


func counter_level(counter: String) -> int:
	return counters.get(counter, 0)


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_time += delta
	update_status_effects(delta)
	if not active:
		return
	_attack_cooldown_left = maxf(_attack_cooldown_left - delta, 0.0)
	_dodge_cooldown_left = maxf(_dodge_cooldown_left - delta, 0.0)
	_spin_cooldown_left = maxf(_spin_cooldown_left - delta, 0.0)
	_bow_cooldown_left = maxf(_bow_cooldown_left - delta, 0.0)
	_lunge_cooldown_left = maxf(_lunge_cooldown_left - delta, 0.0)
	_duel_open_left = maxf(_duel_open_left - delta, 0.0)
	_pattern_gap_left = maxf(_pattern_gap_left - delta, 0.0)
	_counter_cooldown_left = maxf(_counter_cooldown_left - delta, 0.0)
	_brute_cooldown_left = maxf(_brute_cooldown_left - delta, 0.0)
	_update_state(delta)
	_try_potion()

	var speed_mult := 1.0 - slow_amount
	if state == "shield":
		speed_mult *= 0.55

	# 0) Feared (the boss's Fear Roar): run away, no attacks.
	if _fear_time_left > 0.0:
		_fear_time_left -= delta
		var away := global_position - _fear_from
		away.y = 0.0
		velocity = away.normalized() * move_speed * speed_mult
		face_towards(global_position + away)
		move_and_slide()
		global_position = Arena.clamp_position(global_position, body_radius)
		return

	# Down on the ground (a brute knocked him over): he can't do anything.
	if state == "down":
		velocity = consume_knockback(delta)
		move_and_slide()
		global_position = Arena.clamp_position(global_position, body_radius)
		return

	# 1) Dodging overrides everything else.
	if _dodge_time_left > 0.0:
		_dodge_time_left -= delta
		velocity = _dodge_dir * dodge_speed
		move_and_slide()
		global_position = Arena.clamp_position(global_position, body_radius)
		return

	# Staggered (a heavy hit or your shove): pushed back, can't attack for a moment.
	if _stagger_left > 0.0:
		_stagger_left -= delta
		velocity = consume_knockback(delta)
		move_and_slide()
		global_position = Arena.clamp_position(global_position, body_radius)
		return

	# Leaping at the boss (duel pattern): fly in an arc, land, hit.
	if _leap_left > 0.0:
		_leap_left -= delta
		var t := 1.0 - maxf(_leap_left, 0.0) / LEAP_TIME
		global_position = _leap_from.lerp(_leap_to, t)
		if model:
			model.position.y = sin(t * PI) * 1.6
		if _leap_left <= 0.0:
			if model:
				model.position.y = 0.0
			_land_leap()
		return
	if _counter_ready:
		_counter_ready = false
		var boss_c := _get_boss()
		if boss_c and boss_c.is_targetable() and _windup_left <= 0.0:
			_start_windup("counter", _dir_to(boss_c))
	# Duel stances: his counters start here (see the DUEL TEST notes at the top).
	if _riposte_ready:
		_riposte_ready = false
		var boss_r := _get_boss()
		if boss_r and boss_r.is_targetable():
			_start_windup("riposte", _dir_to(boss_r))
	elif _counter_lunge_ready and _dodge_time_left <= 0.0:
		_counter_lunge_ready = false
		var boss_l := _get_boss()
		if boss_l and boss_l.is_targetable():
			_start_windup("lunge", _dir_to(boss_l))
			_open_after_dash = true

	# Winding up a telegraphed attack: he stands his ground, then it lands.
	if _windup_left > 0.0:
		_windup_left -= delta
		velocity = consume_knockback(delta)
		move_and_slide()
		global_position = Arena.clamp_position(global_position, body_radius)
		if _windup_left <= 0.0:
			_release_windup()
		return
	# Lunging: a fast dash along the strip.
	if _dash_left > 0.0:
		_dash_left -= delta
		velocity = _windup_dir * lunge_distance / LUNGE_DASH_TIME
		move_and_slide()
		global_position = Arena.clamp_position(global_position, body_radius)
		_check_lunge_hit()
		if _dash_left <= 0.0 and _open_after_dash:
			_open_after_dash = false
			_open()
		return

	# Exhausted: he staggers slowly out of the crowd, no attacks.
	if state == "exhausted":
		var out := _crowd_escape(true)
		velocity = smooth_move(out * move_speed * 0.45 * speed_mult, delta, 6.0) + consume_knockback(delta)
		move_and_slide()
		global_position = Arena.clamp_position(global_position, body_radius)
		return

	# 2) Habits that work on their own cooldowns.
	if has_counter("eyes_up"):
		_try_shoot_bow()
	if has_counter("whirlwind"):
		_try_spin_attack()

	# 3) Pick who to hit, walk there and attack.
	var boss := _get_boss()
	var desired := Vector3.ZERO
	var target: Unit = null
	if (state == "hunting" or DuelSettings.enabled()) and boss and boss.is_targetable():
		target = boss
	else:
		target = _choose_target()
	if target is Boss and DuelSettings.enabled():
		desired = _duel_fight(target as Boss, speed_mult)
	elif target is Boss:
		desired = _fight_boss(target as Boss, speed_mult)
	elif target:
		face_towards(target.global_position)
		var to_target := target.global_position - global_position
		to_target.y = 0.0
		if edge_distance_to(target) > attack_range:
			desired = to_target.normalized() * move_speed * speed_mult
		else:
			# In range: attack, and shuffle sideways a little so he is harder to hit.
			if _attack_cooldown_left <= 0.0:
				_melee_attack(target)
			var side := Vector3(-to_target.z, 0.0, to_target.x).normalized()
			desired = side * sin(_time * 2.0) * move_speed * 0.35
		# Too many demons around him: fight his way out of the crowd.
		desired += _crowd_escape(false) * move_speed * 0.6 * speed_mult
		# Habit "Brute Wary": he keeps away from brutes.
		desired += _brute_avoidance() * move_speed * 0.8 * speed_mult
	else:
		# Nothing to fight: walk carefully towards the middle of the arena.
		var to_middle := Vector3(0, 0, -2) - global_position
		to_middle.y = 0.0
		if to_middle.length() > 1.0:
			face_towards(Vector3(0, 0, -2))
			desired = to_middle.normalized() * move_speed * 0.4

	velocity = smooth_move(desired, delta, 9.0) + consume_knockback(delta)
	move_and_slide()
	global_position = Arena.clamp_position(global_position, body_radius)


# ---------------------------------------------------------------- States

## Changes his state ("" = none) for "seconds", and shows it above his head.
func set_state(new_state: String, seconds: float) -> void:
	var was := state
	state = new_state
	_state_left = seconds
	if new_state != was and model:
		# Lying down / getting back up.
		var tilt := model.create_tween()
		tilt.tween_property(model, "rotation:x", -1.25 if new_state == "down" else 0.0, 0.2)
	if new_state != "" and new_state != was:
		var look: Dictionary = STATE_LOOK[new_state]
		Effects.spawn_text(get_parent(), global_position + Vector3(0, 3.6, 0), look["text"], look["color"], 54)
	_update_state_label()


func _update_state(delta: float) -> void:
	_shield_cooldown_left = maxf(_shield_cooldown_left - delta, 0.0)
	_down_cooldown_left = maxf(_down_cooldown_left - delta, 0.0)
	_looking_up_left = maxf(_looking_up_left - delta, 0.0)
	_combo_text_left = maxf(_combo_text_left - delta, 0.0)
	if state != "":
		_state_left -= delta
		if _state_left <= 0.0:
			set_state("", 0.0)
	# How long he has been fighting without a break: a long fight wears him out.
	var boss := _get_boss()
	var busy := Minion.near(get_tree(), global_position, 3.0).size() > 0 or state == "hunting"
	_fight_time = _fight_time + delta if busy else maxf(_fight_time - delta * 2.0, 0.0)
	if state == "" and _fight_time >= exhausted_after_fighting:
		_fight_time = 0.0
		set_state("exhausted", exhausted_seconds)
	# The boss in normal form came too close: he goes for him.
	if boss and boss.normal_form and (state == "" or state == "hunting"):
		if edge_distance_to(boss) <= _hunt_range():
			if state == "":
				set_state("hunting", hunt_seconds)
			else:
				_state_left = maxf(_state_left, 1.5)
	# In demon form the boss is the fight: no hunting label needed.
	if boss and boss.in_arena and state == "hunting":
		set_state("", 0.0)
	if stance != "":
		_stance_left -= delta
		if _stance_left <= 0.0:
			_set_stance("")
	if DuelSettings.enabled() and state == "" and _state_label:
		# Duel: OPEN! beats the stance name, so the punish window is easy to see.
		if _duel_open_left > 0.0 or _stagger_left > 0.0:
			_state_label.text = "OPEN!"
			_state_label.modulate = Color(1.0, 0.95, 0.4)
			_state_label.visible = true
		else:
			_update_state_label()
	# The looking-up note only shows when there is no real state.
	if state == "" and _state_label and stance == "" and not DuelSettings.enabled():
		_state_label.visible = _looking_up_left > 0.0


func _hunt_range() -> float:
	if has_counter("boss_hunter"):
		return hunt_range + 4.0 + 2.0 * (counter_level("boss_hunter") - 1)
	return hunt_range


func _update_state_label() -> void:
	if _state_label == null:
		return
	if state == "" and stance != "":
		_state_label.text = STANCE_LOOK[stance]["text"]
		_state_label.modulate = STANCE_LOOK[stance]["color"]
		_state_label.visible = true
		return
	if state == "":
		_state_label.text = "LOOKING UP"
		_state_label.modulate = Color(0.9, 0.7, 0.4)
		_state_label.visible = _looking_up_left > 0.0
		return
	var look: Dictionary = STATE_LOOK[state]
	_state_label.text = look["text"]
	_state_label.modulate = look["color"]
	_state_label.visible = true


## The boss roared a command: he heard it and may come for you.
func _on_boss_command_roared(from: Vector3) -> void:
	if is_dead or not active or state != "":
		return
	var dist := global_position.distance_to(from)
	var chance := 1.0 if has_counter("boss_hunter") else 0.5
	if dist < 14.0 + 3.0 * counter_level("boss_hunter") and randf() < chance:
		set_state("hunting", hunt_seconds)


## A brute knocked him over (or you shoved him while he was exhausted).
## force = ignore the cooldown (debug key F7).
func knock_down(force: bool = false) -> void:
	if is_dead:
		return
	if _down_cooldown_left > 0.0 and not force:
		stagger(0.4)
		return
	_down_cooldown_left = down_cooldown
	_windup_left = 0.0
	_dash_left = 0.0
	set_state("down", down_seconds)


## The boss's shove (normal form): staggers him, or knocks him down when exhausted.
func shoved(stagger_time: float) -> void:
	if state == "exhausted":
		knock_down()
	else:
		stagger(stagger_time)


## Habit "Brute Wary": sometimes he sidesteps a brute's blow. True = dodged.
func try_sidestep(from: Vector3) -> bool:
	if not has_counter("brute_wary") or state != "" or randf() > 0.2 * counter_level("brute_wary"):
		return false
	var away := global_position - from
	away.y = 0.0
	var side := Vector3(-away.z, 0.0, away.x).normalized() * (1.0 if randf() < 0.5 else -1.0)
	_dodge_dir = (side + away.normalized() * 0.5).normalized()
	_dodge_time_left = dodge_duration
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.3, 0), "sidestep", Color(0.8, 0.9, 1.0), 40)
	return true


## A big "COMBO" text, at most a few times per second.
func combo_text(text: String, color: Color) -> void:
	if _combo_text_left > 0.0:
		return
	_combo_text_left = 0.6
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 3.0, 0), text, color, 64)
	Effects.add_trauma(get_viewport(), 0.15)


# ---------------------------------------------------------------- Damage

## Everything that changes how much a hit hurts him: small demons barely
## scratch him, his states and habits open him up.
func _modify_incoming_damage(amount: float, source: String, is_poison: bool) -> float:
	var mult := 1.0
	var small := source == "imp" or source == "minion"
	if small and state != "down":
		mult *= small_demon_damage
	if state == "down" and source == "imp" and not is_poison:
		mult *= punish_damage
		combo_text("PUNISH!", Color(1.0, 0.45, 0.2))
	if state == "exhausted":
		mult *= exhausted_damage_taken
	if state == "hunting" and source != "boss":
		mult *= hunted_damage_taken
	if state == "shield" and not is_poison:
		var from := incoming_from
		if source == "boss":
			var boss := _get_boss()
			if boss:
				from = boss.global_position
		var facing := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
		var to_attacker := from - global_position
		to_attacker.y = 0.0
		if to_attacker.length() > 0.01 and facing.dot(to_attacker.normalized()) > 0.2:
			mult *= shield_front
		else:
			mult *= shield_back
			combo_text("FLANKED!", Color(0.5, 0.75, 1.0))
	# DUEL: open = full damage (punish!); otherwise hits from the front are
	# BLOCKED and he counters. Hits from behind always land.
	if DuelSettings.enabled() and source == "boss" and not is_poison and stance != "guard":
		var duel := DuelSettings.current()
		var boss_d := _get_boss()
		if is_open():
			mult *= duel.open_damage_mult
			last_punish_time = _time
			combo_text("PUNISHED!", Color(1.0, 0.85, 0.3))
		elif boss_d and _is_in_front(boss_d.global_position):
			mult *= duel.blocked_damage
			combo_text("BLOCKED", Color(0.75, 0.8, 0.9))
			if _counter_cooldown_left <= 0.0 and _windup_left <= 0.0 and _leap_left <= 0.0:
				_counter_cooldown_left = duel.counter_cooldown
				_counter_ready = true
		else:
			combo_text("FROM BEHIND!", Color(1.0, 0.85, 0.3))
	# GUARD STANCE (duel): your slash from the front is blocked, and he ripostes.
	if stance == "guard" and source == "boss" and not is_poison:
		var boss_g := _get_boss()
		if boss_g and boss_g.current_move == "slash" and _is_in_front(boss_g.global_position):
			mult *= DuelSettings.current().guard_front_damage
			combo_text("BLOCKED", STANCE_LOOK["guard"]["color"])
			if _windup_left <= 0.0 and _dash_left <= 0.0:
				_riposte_ready = true
	if _looking_up_left > 0.0 and not is_poison and source in ["imp", "minion", "brute"]:
		mult *= 1.4
	# Many hits in a short time: up goes the shield.
	if not is_poison and source != "boss":
		_hit_times.append(_time)
		while _hit_times.size() > 0 and _time - _hit_times[0] > 2.0:
			_hit_times.pop_front()
		if state == "" and _shield_cooldown_left <= 0.0 and _hit_times.size() >= shield_after_hits:
			_shield_cooldown_left = shield_cooldown
			_hit_times.clear()
			set_state("shield", shield_seconds)
	return amount * mult


# ---------------------------------------------------------------- Targeting

## Picks the best demon to hit, with a score: close ones first, but he
## prefers demons he can kill in one hit, guards (their aura protects the
## others), poisoners and elites. A brute close by "taunts" him. In the boss
## fight only demons right in his way count; otherwise he goes for the boss.
func _choose_target() -> Unit:
	var boss := _get_boss()
	var boss_here := boss != null and not boss.is_dead and boss.in_arena
	var search := 3.0 if boss_here else 14.0
	var best: Unit = null
	var best_score := 0.0
	for minion in Minion.all_alive(get_tree()):
		var dist := edge_distance_to(minion)
		if dist > search:
			continue
		# Without his bow he ignores gargoyles unless they are right next to him.
		if minion.is_flying and not has_counter("eyes_up") and dist > 1.0:
			continue
		var score := 1.0 / (dist + 0.6)
		if minion.is_large and dist < 3.5:
			# Brutes taunt him - unless he has learned to keep away from them.
			score *= 0.5 if has_counter("brute_wary") else 3.0
		if minion.health <= _sword_damage_against(minion):
			score *= 1.8
		if minion.guard_radius > 0.0:
			# Habit "Guard Breaker": minions first.
			score *= 1.5 + 2.0 * counter_level("guard_breaker")
		if minion.poison_dps > 0.0:
			score *= 1.4
		if minion.is_elite:
			score *= 1.3
		if score > best_score:
			best = minion
			best_score = score
	if best:
		return best
	if boss_here:
		return boss
	return null


## A push away from the crowd when he is surrounded (zero when he isn't).
## "always" = push away even from a small crowd (when he is exhausted).
func _crowd_escape(always: bool) -> Vector3:
	# With his whirlwind almost ready, a crowd is exactly what he wants.
	if not always and has_counter("whirlwind") and _spin_cooldown_left < 0.6:
		return Vector3.ZERO
	var push := Vector3.ZERO
	var count := 0
	for minion in Minion.near(get_tree(), global_position, 3.5):
		var away := global_position - minion.global_position
		away.y = 0.0
		var d := away.length()
		if d > 0.01:
			push += away / d * (3.5 - d)
			count += 1
	var limit := crowd_limit if health > max_health * 0.4 else crowd_limit - 2
	if (count < limit and not always) or push.length() < 0.01:
		return Vector3.ZERO
	# Don't back into a wall: steer towards the middle when close to one.
	var to_middle := -global_position
	to_middle.y = 0.0
	var edge := absf(global_position.x) > Arena.ARENA_HALF_SIZE.x - 4.0 or absf(global_position.z) > Arena.ARENA_HALF_SIZE.y - 4.0
	if edge:
		push += to_middle.normalized() * push.length()
	return push.normalized()


## Habit "Brute Wary": a push away from brutes close by.
func _brute_avoidance() -> Vector3:
	if not has_counter("brute_wary"):
		return Vector3.ZERO
	var keep := 3.5 + counter_level("brute_wary")
	var push := Vector3.ZERO
	for minion in Minion.near(get_tree(), global_position, keep):
		if not minion.is_large:
			continue
		var away := global_position - minion.global_position
		away.y = 0.0
		if away.length() > 0.01:
			push += away.normalized() * (keep - away.length()) / keep
	return push.limit_length(1.0)


# ---------------------------------------------------------------- Boss fight

## Fighting the boss: strike when close, lunge from mid range, and circle
## around him between attacks. Returns how he wants to move.
func _fight_boss(boss: Boss, speed_mult: float) -> Vector3:
	face_towards(boss.global_position)
	var to_boss := boss.global_position - global_position
	to_boss.y = 0.0
	var dir := to_boss.normalized()
	var dist := edge_distance_to(boss)
	# PATIENT (duel): never swing into a parry; after your dash, the overhead.
	if stance == "patient":
		if boss.is_parrying() or boss._dash_left > 0.0:
			return -dir * move_speed * 0.4 * speed_mult
		if _overhead_ready and dist <= strike_start_distance + 0.6:
			_overhead_ready = false
			_start_windup("overhead", dir)
			return Vector3.ZERO
	# Lunge from a distance when it is ready.
	if _lunge_cooldown_left <= 0.0 and dist > 2.5 and dist < lunge_distance - 1.5:
		_start_windup("lunge", dir)
		return Vector3.ZERO
	if dist <= strike_start_distance and _attack_cooldown_left <= 0.0:
		_start_windup("strike", dir)
		return Vector3.ZERO
	if dist > strike_start_distance:
		return dir * move_speed * speed_mult
	# Waiting for the next attack: circle around the boss, keep a little distance.
	var side := Vector3(-dir.z, 0.0, dir.x) * (1.0 if sin(_time * 0.7) > 0.0 else -1.0)
	var keep := (strike_start_distance * 0.8 - dist)
	return (side * 0.7 - dir * keep).limit_length(1.0) * move_speed * 0.7 * speed_mult


## Starts a telegraphed attack: the warning appears on the floor now, the
## attack happens when the windup is over.
func _start_windup(kind: String, dir: Vector3) -> void:
	_windup_kind = kind
	_windup_dir = dir
	var duel := DuelSettings.current()
	var red := Color(1.0, 0.15, 0.08)
	if kind == "sweep":
		_windup_left = duel.sweep_windup
		Effects.spawn_telegraph_cone(get_parent(), global_position, atan2(dir.x, dir.z), duel.sweep_range, duel.sweep_arc_degrees, _windup_left, red)
		play_attack_animation(_windup_left)
	elif kind == "spin_pattern":
		_windup_left = duel.spin_windup
		Effects.spawn_telegraph_circle(get_parent(), global_position, duel.spin_radius, _windup_left, red)
	elif kind == "counter":
		_windup_left = duel.counter_windup
		Effects.spawn_telegraph_cone(get_parent(), global_position, atan2(dir.x, dir.z), 3.0, 110.0, _windup_left, Color(1.0, 0.45, 0.15))
		play_attack_animation(_windup_left)
	elif kind == "leap":
		_windup_left = duel.leap_windup
		var boss := _get_boss()
		var goal := boss.global_position + boss.velocity * 0.25 if boss else global_position + dir * 4.0
		goal.y = 0.0
		var hop := goal - global_position
		hop.y = 0.0
		if hop.length() > duel.leap_max_distance:
			goal = global_position + hop.normalized() * duel.leap_max_distance
		_windup_center = Arena.clamp_position(goal, body_radius)
		Effects.spawn_telegraph_circle(get_parent(), _windup_center, duel.leap_radius, _windup_left, red)
		if model:
			var crouch := model.create_tween()
			crouch.tween_property(model, "scale", Vector3(1.1, 0.8, 1.1) * base_model_scale, _windup_left * 0.8)
	elif kind == "strike":
		_windup_left = strike_windup
		_windup_center = global_position + dir * (body_radius + strike_radius * 0.8)
		Effects.spawn_telegraph_circle(get_parent(), _windup_center, strike_radius, strike_windup)
		play_attack_animation(strike_windup)
	elif kind == "riposte":
		# Guard stance: a quick counter right after a block.
		_windup_left = strike_windup * 0.8
		_windup_center = global_position + dir * (body_radius + strike_radius * 0.8)
		Effects.spawn_telegraph_circle(get_parent(), _windup_center, strike_radius, _windup_left, Color(0.55, 0.8, 1.0))
		Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.6, 0), "RIPOSTE", Color(0.55, 0.8, 1.0), 48)
		play_attack_animation(_windup_left)
	elif kind == "overhead":
		# Patient: a slow, huge blow that can NOT be parried (red).
		_windup_left = strike_windup * 2.0
		_windup_center = global_position + dir * (body_radius + strike_radius)
		Effects.spawn_telegraph_circle(get_parent(), _windup_center, strike_radius * 1.3, _windup_left, Color(1.0, 0.15, 0.1))
		Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.6, 0), "UNPARRYABLE!", Color(1.0, 0.25, 0.15), 52)
		play_attack_animation(_windup_left)
	else:
		_windup_left = lunge_windup
		_lunge_cooldown_left = lunge_cooldown
		Effects.spawn_telegraph_line(get_parent(), global_position, dir, lunge_distance + 1.0, lunge_width, lunge_windup)
	# He glows while charging up.
	Effects.flash_model(model, Color(1.0, 0.85, 0.4, 0.45), _windup_left)


func _release_windup() -> void:
	if _windup_kind in ["sweep", "spin_pattern", "counter"]:
		_release_pattern()
		return
	if _windup_kind == "leap":
		_leap_from = global_position
		_leap_to = _windup_center
		_leap_left = LEAP_TIME
		if model:
			model.scale = Vector3.ONE * base_model_scale
		Effects.spawn_puff(get_parent(), global_position, Color(0.5, 0.45, 0.4, 0.5), 10, 1.0)
		return
	if _windup_kind == "spin":
		_do_spin()
		return
	if _windup_kind == "lunge":
		_dash_left = LUNGE_DASH_TIME
		_dash_hit = false
		play_attack_animation(0.05)
		Effects.spawn_puff(get_parent(), global_position, Color(0.5, 0.45, 0.4, 0.5), 8, 0.8)
		return
	_attack_cooldown_left = strike_cooldown
	var hit_boss := false
	var radius := strike_radius * (1.3 if _windup_kind == "overhead" else 1.0)
	var boss_mult := strike_damage_mult * (1.4 if _windup_kind == "overhead" else 1.0)
	_unparryable = _windup_kind == "overhead"
	for unit in _units_in_circle(_windup_center, radius):
		var dmg := _sword_damage_against(unit) * (boss_mult if unit is Boss else 1.0)
		unit.take_damage(dmg, "hero")
		if unit is Boss:
			hit_boss = true
	_unparryable = false
	Effects.spawn_shockwave(get_parent(), _windup_center, radius * 1.2, Color(1, 0.9, 0.5, 0.8), 0.25)
	Effects.spawn_sparks(get_parent(), _windup_center + Vector3(0, 0.8, 0), Color(1.0, 0.85, 0.5), 18, 6.0, 0.12)
	if hit_boss:
		Effects.hit_stop(get_tree(), 0.06)
	# His stance counters leave him open for a moment: your punish window.
	if _windup_kind in ["riposte", "overhead"]:
		_open()


func _check_lunge_hit() -> void:
	if _dash_hit:
		return
	var boss := _get_boss()
	if boss and boss.is_targetable() and edge_distance_to(boss) < lunge_width * 0.5:
		_dash_hit = true
		_dash_left = 0.0
		boss.take_damage(_sword_damage_against(boss) * lunge_damage_mult, "hero")
		Effects.spawn_sparks(get_parent(), boss.global_position + Vector3(0, 1.5, 0), Color(1.0, 0.85, 0.5), 24, 7.0, 0.14)
		Effects.hit_stop(get_tree(), 0.08)


## Every enemy (demons and the boss) inside a circle.
func _units_in_circle(center: Vector3, radius: float) -> Array[Unit]:
	var found: Array[Unit] = []
	for minion in Minion.near(get_tree(), center, radius + 1.6):
		if Vector2(minion.global_position.x - center.x, minion.global_position.z - center.z).length() <= radius + minion.body_radius:
			found.append(minion)
	var boss := _get_boss()
	if boss and boss.is_targetable():
		if Vector2(boss.global_position.x - center.x, boss.global_position.z - center.z).length() <= radius + boss.body_radius:
			found.append(boss)
	return found


## Once per round (more with the Hero's Oath), when his health gets low,
## he drinks a potion.
func _try_potion() -> void:
	if _potions_left <= 0 or health > max_health * potion_at_health:
		return
	_potions_left -= 1
	heal(max_health * potion_heal)
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.6, 0), "POTION!", Color(0.4, 1.0, 0.5), 52)
	Effects.spawn_sparks(get_parent(), global_position + Vector3(0, 1.0, 0), Color(0.4, 1.0, 0.5), 20, 4.0, 0.12)


func _melee_attack(target: Unit) -> void:
	_attack_cooldown_left = attack_cooldown
	target.take_damage(_sword_damage_against(target), "hero")
	play_attack_animation(0.12)
	Effects.spawn_sparks(get_parent(), target.global_position + Vector3(0, 1.0, 0), Color(1.0, 0.85, 0.5))
	# Small troops get knocked back a bit by the sword (feels like a real hit).
	if target is Minion and not target.is_large:
		var push := target.global_position - global_position
		push.y = 0.0
		target.apply_knockback(push.normalized() * 4.0)
	# Cleave: the same swing also hits every other enemy in front of him.
	var facing := target.global_position - global_position
	facing.y = 0.0
	facing = facing.normalized()
	var max_cos := cos(deg_to_rad(cleave_half_angle))
	var others: Array[Unit] = []
	for minion in Minion.near(get_tree(), global_position, cleave_reach + body_radius + 1.6):
		others.append(minion)
	var boss := _get_boss()
	if boss and boss.is_targetable():
		others.append(boss)
	for unit in others:
		if unit == target or unit.is_dead or edge_distance_to(unit) > cleave_reach:
			continue
		var to_unit := unit.global_position - global_position
		to_unit.y = 0.0
		if to_unit.length() > 0.01 and facing.dot(to_unit.normalized()) < max_cos:
			continue
		unit.take_damage(_sword_damage_against(unit) * cleave_damage_fraction, "hero")


## Sword damage against one enemy (less against flyers without his bow).
func _sword_damage_against(target: Unit) -> float:
	var dmg := damage
	# Flying enemies are hard to reach with a sword.
	if target.is_flying and not has_counter("eyes_up"):
		dmg *= 0.5
	if target is Boss:
		dmg *= damage_vs_boss
	return dmg


# ---------------------------------------------------------------- Habits

## Habit "Whirlwind": a spin that hits everything around him. It wears him
## out: afterwards he is EXHAUSTED for a moment (your chance).
func _try_spin_attack() -> void:
	if _spin_cooldown_left > 0.0 or state != "":
		return
	var level := counter_level("whirlwind")
	var radius := 3.0 + 0.3 * (level - 1)
	var victims := _units_in_circle(global_position, radius - body_radius)
	# Only spin when it's worth it: five or more enemies, or the boss is close.
	var boss_close := victims.any(func(u): return u is Boss)
	if victims.size() < 5 and not boss_close:
		return
	_spin_cooldown_left = 6.0 / (1.0 + 0.25 * (level - 1))
	# Against the boss the spin is telegraphed too (a ring around him fills up).
	if boss_close and _windup_left <= 0.0:
		_windup_kind = "spin"
		_windup_left = 0.4
		_windup_center = global_position
		Effects.spawn_telegraph_circle(get_parent(), global_position, radius, 0.4, Color(1.0, 0.95, 0.5))
		Effects.flash_model(model, Color(1.0, 0.95, 0.5, 0.45), 0.4)
		return
	_do_spin()


func _do_spin() -> void:
	var level := counter_level("whirlwind")
	var radius := 3.0 + 0.3 * (level - 1)
	for unit in _units_in_circle(global_position, radius):
		unit.take_damage(damage * (0.8 + 0.3 * (level - 1)) * (damage_vs_boss if unit is Boss else 1.0), "hero")
		if unit is Minion and not unit.is_large:
			unit.apply_knockback((unit.global_position - global_position).normalized() * 9.0)
	Effects.spawn_ring(get_parent(), global_position, radius, Color(1, 0.95, 0.4, 0.6), 0.35)
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.5, 0), "WHIRLWIND!", Color(1, 0.95, 0.5), 48)
	if model:
		var tween := model.create_tween()
		tween.tween_property(model, "rotation:y", TAU, 0.3).from(0.0)
	# The price: he is out of breath for a moment.
	set_state("exhausted", 1.6)


## Habit "Eyes Up": he shoots the nearest gargoyle. While he aims up he is
## LOOKING UP: demons on the ground hit him harder.
func _try_shoot_bow() -> void:
	if _bow_cooldown_left > 0.0:
		return
	var level := counter_level("eyes_up")
	var best: Unit = null
	var best_dist := 11.0  # bow range
	for minion in Minion.all_alive(get_tree()):
		if not minion.is_flying:
			continue
		var dist := global_position.distance_to(minion.global_position)
		if dist < best_dist:
			best = minion
			best_dist = dist
	if best == null:
		return
	_bow_cooldown_left = 1.2 / (1.0 + 0.3 * (level - 1))
	_looking_up_left = 0.8
	_update_state_label()
	Arrow.shoot(get_parent(), global_position + Vector3(0, 1.3, 0), best, damage * (1.3 + 0.4 * (level - 1)))


# ---------------------------------------------------------------- Fear

## Makes the hero run away from "from" for "duration" seconds.
func fear(from: Vector3, duration: float) -> void:
	_fear_from = from
	_fear_time_left = duration
	_dodge_time_left = 0.0
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.5, 0), "FEAR!", Color(0.8, 0.5, 1.0), 56)


# ---------------------------------------------------------------- Stagger

## Stops the hero from moving and attacking for "duration" seconds.
func stagger(duration: float) -> void:
	if _stagger_left <= 0.0:
		Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.3, 0), "staggered", Color(1, 0.7, 0.3), 36)
	_stagger_left = maxf(_stagger_left, duration)


# ---------------------------------------------------------------- Dodging

## The boss swipes his claws: sometimes he jumps back out of reach.
func _on_boss_claw_started(from: Vector3, reach: float) -> void:
	if is_open() or _leap_left > 0.0:
		return
	if is_dead or _dodge_cooldown_left > 0.0 or _windup_left > 0.0 or _dash_left > 0.0 or state == "exhausted" or state == "down":
		return
	var away := global_position - from
	away.y = 0.0
	var chance := dodge_chance * (1.2 if stance == "evasive" else 0.5)
	if away.length() > reach + body_radius or randf() > chance:
		return
	_dodge_dir = away.normalized() if away.length() > 0.1 else Vector3.BACK
	_dodge_time_left = dodge_duration
	_dodge_cooldown_left = dodge_cooldown
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.3, 0), "dodge", Color(0.8, 0.9, 1.0), 40)


func _on_boss_slam_started(center: Vector3, radius: float) -> void:
	if is_open() or _leap_left > 0.0:
		return
	# LIGHT FEET (duel): he always sidesteps the Break, then lunges back.
	if stance == "evasive" and not is_dead and state != "down" and _stagger_left <= 0.0 and _windup_left <= 0.0 and _dash_left <= 0.0:
		var boss := _get_boss()
		var away := global_position - (boss.global_position if boss else center)
		away.y = 0.0
		var side := Vector3(-away.z, 0.0, away.x).normalized() * (1.0 if randf() < 0.5 else -1.0)
		_dodge_dir = (side + away.normalized() * 0.6).normalized()
		_dodge_time_left = dodge_duration * 1.4
		_counter_lunge_ready = true
		Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.3, 0), "sidestep", Color(0.6, 1.0, 0.6), 44)
		return
	# While winding up an attack he is committed: no dodging (punish him!).
	if is_dead or _dodge_cooldown_left > 0.0 or _windup_left > 0.0 or _dash_left > 0.0 or state == "exhausted" or state == "down":
		return
	var away := global_position - center
	away.y = 0.0
	if away.length() > radius + body_radius + 0.3:
		return  # Not in danger.
	if randf() > dodge_chance:
		return  # Didn't react in time.
	if away.length() < 0.1:
		away = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	_dodge_dir = away.normalized()
	_dodge_time_left = dodge_duration
	_dodge_cooldown_left = dodge_cooldown
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.3, 0), "dodge", Color(0.8, 0.9, 1.0), 40)


# ---------------------------------------------------------------- Duel patterns

## True while he can be punished: after a combo (OPEN!), knocked DOWN,
## staggered (parried, guard broken) or exhausted.
func is_open() -> bool:
	return _duel_open_left > 0.0 or state == "down" or state == "exhausted" or _stagger_left > 0.0


## The duel fight: combos of red-warned patterns, then a window where he is
## OPEN. Returns how he wants to move.
func _duel_fight(boss: Boss, speed_mult: float) -> Vector3:
	var duel := DuelSettings.current()
	var dir := _dir_to(boss)
	var dist := edge_distance_to(boss)
	if _duel_open_left > 0.0:
		# Out of breath: he stands there (hit him!).
		return Vector3.ZERO
	face_towards(boss.global_position)
	# PATIENT (stance): never swing into a parry; after your dash, the overhead.
	if stance == "patient":
		if boss.is_parrying() or boss._dash_left > 0.0:
			return -dir * move_speed * 0.4 * speed_mult
		if _overhead_ready and dist <= strike_start_distance + 0.6:
			_overhead_ready = false
			_start_windup("overhead", dir)
			return Vector3.ZERO
	if _pattern_gap_left > 0.0:
		return dir * move_speed * 0.35 * speed_mult
	var pattern := ""
	if dist < 1.6:
		pattern = "spin_pattern" if randf() < 0.55 else "sweep"
	elif dist < duel.sweep_range - 0.8:
		pattern = "sweep" if randf() < 0.75 else "spin_pattern"
	elif dist < duel.leap_max_distance:
		pattern = "leap"
	if pattern == "":
		return dir * move_speed * speed_mult
	if _combo_left <= 0:
		_combo_left = randi_range(duel.combo_min, maxi(duel.combo_max, duel.combo_min))
	_start_windup(pattern, dir)
	return Vector3.ZERO


## One pattern of the combo is over: a short gap, or the OPEN window.
func _pattern_done() -> void:
	var duel := DuelSettings.current()
	_combo_left -= 1
	if _combo_left > 0:
		_pattern_gap_left = duel.pattern_gap
		return
	_duel_open_left = duel.open_window
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.8, 0), "OPEN!", Color(1.0, 0.95, 0.4), 62)
	Effects.flash_model(model, Color(1.0, 0.9, 0.4, 0.5), 0.2)


## Sweep (arc in front), spin (circle around him) or his quick counter.
func _release_pattern() -> void:
	var duel := DuelSettings.current()
	var scale_dmg := damage / maxf(base_damage, 1.0)
	var kind := _windup_kind
	var hits: Array[Unit] = []
	var amount := 0.0
	if kind == "spin_pattern":
		amount = duel.spin_damage
		hits = _units_in_circle(global_position, duel.spin_radius)
		Effects.spawn_shockwave(get_parent(), global_position, duel.spin_radius * 1.1, Color(1, 0.85, 0.5, 0.9), 0.3)
		if model:
			var turn := model.create_tween()
			turn.tween_property(model, "rotation:y", model.rotation.y + TAU, 0.3)
	else:
		var reach := duel.sweep_range if kind == "sweep" else 3.0
		var arc := duel.sweep_arc_degrees if kind == "sweep" else 110.0
		amount = duel.sweep_damage if kind == "sweep" else duel.counter_damage
		for unit in _units_in_circle(global_position, reach):
			var to := unit.global_position - global_position
			to.y = 0.0
			if to.length() < body_radius + unit.body_radius or rad_to_deg(_windup_dir.angle_to(to)) <= arc / 2.0:
				hits.append(unit)
		Effects.spawn_claw_slash(get_parent(), global_position + Vector3(0, 1.0, 0), atan2(_windup_dir.x, _windup_dir.z),
			reach, Color(1.0, 0.85, 0.5), 1.0, arc)
	play_attack_animation(0.05)
	var hit_boss := false
	for unit in hits:
		unit.take_damage(amount * scale_dmg, "hero")
		var push := unit.global_position - global_position
		push.y = 0.0
		unit.apply_knockback(push.normalized() * (6.0 if unit is Boss else 4.0))
		if unit is Boss:
			hit_boss = true
	if hit_boss:
		Effects.hit_stop(get_tree(), 0.07)
		Effects.shake_camera(get_viewport(), 0.2, 0.15)
	if kind != "counter":
		_pattern_done()


func _land_leap() -> void:
	var duel := DuelSettings.current()
	var hit_boss := false
	for unit in _units_in_circle(global_position, duel.leap_radius):
		unit.take_damage(duel.leap_damage * damage / maxf(base_damage, 1.0), "hero")
		var push := unit.global_position - global_position
		push.y = 0.0
		unit.apply_knockback(push.normalized() * 7.0 if push.length() > 0.1 else Vector3.BACK * 7.0)
		if unit is Boss:
			hit_boss = true
	Effects.spawn_shockwave(get_parent(), global_position, duel.leap_radius * 1.3, Color(1, 0.8, 0.45, 0.9), 0.35)
	Effects.spawn_puff(get_parent(), global_position, Color(0.45, 0.38, 0.36, 0.6), 14, 1.4)
	Effects.spawn_ground_cracks(get_parent(), global_position, duel.leap_radius * 0.8, 7)
	Effects.add_trauma(get_viewport(), 0.35 if hit_boss else 0.2)
	if hit_boss:
		Effects.hit_stop(get_tree(), 0.08)
	_pattern_done()


## A brute in the duel smashed him: DOWN, and open for a while.
func brute_hit() -> void:
	if is_dead or _brute_cooldown_left > 0.0:
		stagger(0.3)
		return
	_brute_cooldown_left = 4.0
	_windup_left = 0.0
	_dash_left = 0.0
	_leap_left = 0.0
	if model:
		model.position.y = 0.0
	knock_down(true)
	_duel_open_left = maxf(_duel_open_left, DuelSettings.current().brute_open_seconds)
	last_brute_open_time = _time
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 3.6, 0), "BRUTE OPENS HIM UP!", Color(1.0, 0.7, 0.3), 64)
	Effects.add_trauma(get_viewport(), 0.3)


# ---------------------------------------------------------------- Duel test

## The boss used a move. The same move N times in a row: he adapts.
func _on_boss_action_used(move: String) -> void:
	if not DuelSettings.enabled() or is_dead or not active:
		return
	if move == _same_move:
		_same_count += 1
	else:
		_same_move = move
		_same_count = 1
	if stance == "patient" and move == "dash":
		_overhead_ready = true
	if _same_count >= DuelSettings.current().adapt_after:
		_same_count = 0
		adapt_to(move)


## He changes how he fights against "move" (also debug key F6).
func adapt_to(move: String) -> void:
	if not STANCE_FOR_MOVE.has(move) or is_dead:
		return
	_set_stance(STANCE_FOR_MOVE[move])
	var look: Dictionary = STANCE_LOOK[stance]
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 4.2, 0), "HE ADAPTS: " + look["text"], look["color"], 66)
	Effects.flash_model(model, Color(look["color"], 0.6), 0.25)
	Effects.add_trauma(get_viewport(), 0.2)
	if stance == "patient":
		_overhead_ready = true


func _set_stance(new_stance: String) -> void:
	if new_stance == "" and stance != "":
		Effects.spawn_text(get_parent(), global_position + Vector3(0, 3.2, 0), "he drops his stance", Color(0.8, 0.8, 0.8), 40)
	stance = new_stance
	_stance_left = DuelSettings.current().stance_seconds
	_riposte_ready = false
	_counter_lunge_ready = false
	_overhead_ready = false
	_update_state_label()
	stance_changed.emit(stance)


## The Heavy Break hits him. With SHIELD UP or GUARD STANCE it cracks his
## guard: a long stagger. Returns true when it did.
func crack_guard(stagger_time: float) -> bool:
	if state != "shield" and stance != "guard":
		return false
	if state == "shield":
		set_state("", 0.0)
	if stance == "guard":
		_set_stance("")
	_windup_left = 0.0
	_dash_left = 0.0
	_stagger_left = maxf(_stagger_left, stagger_time)
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 3.4, 0), "GUARD BROKEN!", Color(1.0, 0.85, 0.3), 70)
	Effects.add_trauma(get_viewport(), 0.35)
	return true


## False while he swings his UNPARRYABLE overhead.
func can_be_parried() -> bool:
	return not _unparryable


## The boss parried his blow: he reels, open for a punish.
func parried(stun_time: float) -> void:
	_leap_left = 0.0
	_combo_left = 0
	if model:
		model.position.y = 0.0
	_windup_left = 0.0
	_dash_left = 0.0
	_open_after_dash = false
	_stagger_left = maxf(_stagger_left, stun_time)


## His counter is over: he is OPEN for a moment (your punish window).
func _open() -> void:
	_stagger_left = maxf(_stagger_left, DuelSettings.current().open_seconds)
	Effects.spawn_text(get_parent(), global_position + Vector3(0, 2.8, 0), "OPEN!", Color(1.0, 0.95, 0.4), 58)


func _dir_to(unit: Node3D) -> Vector3:
	var to := unit.global_position - global_position
	to.y = 0.0
	return to.normalized() if to.length() > 0.01 else Vector3.FORWARD


func _is_in_front(point: Vector3) -> bool:
	var facing := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	var to := point - global_position
	to.y = 0.0
	return to.length() > 0.01 and facing.dot(to.normalized()) > 0.2


# ---------------------------------------------------------------- Helpers

func _get_boss() -> Boss:
	return get_tree().get_first_node_in_group("boss") as Boss


## Shows the gear for every habit the hero has (sword, amulet, hammer, bow, shield).
func _update_gear_visuals() -> void:
	if model == null:
		return
	for counter in GEAR_NODES:
		var gear := model.find_child(GEAR_NODES[counter]) as Node3D
		if gear:
			gear.visible = has_counter(counter)
	# The plain starting sword is hidden once he has the whirlwind sword.
	var basic := model.find_child("BasicSword") as Node3D
	if basic:
		basic.visible = not has_counter("whirlwind")


func _on_death() -> void:
	collision_layer = 0
	collision_mask = 0
	if _state_label:
		_state_label.visible = false
	var tween := create_tween()
	tween.tween_property(self, "rotation:x", PI / 2.0, 0.5)
	tween.tween_interval(0.8)
	tween.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), 0.3)
	tween.tween_callback(queue_free)
