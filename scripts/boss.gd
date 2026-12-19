class_name Boss
extends Unit
## The player: a demon lord with two forms.
## NORMAL FORM (the horde phase): small and weak. You walk among your demons:
## - WASD walks. Demons near you (inside the faint ring) FOLLOW you while you
##   move; stand still and they go for the hero. Lead them where you want them.
## - Left click = shove: little damage, pushes the hero into your demons.
## - Right click = command roar: demons near you do their special move.
## - E = Blood Sacrifice (demons near you die for rage), R = War Drums (unlock).
## - F at full rage = TRANSFORM (transform()) into the full-size demon.
## DEMON FORM (after transforming):
## - WASD moves, the mouse aims.
## - Left click = claw swipe: his normal, fast attack (left and right claw in turn).
## - Right click = ground slam: his big, slow second attack (huge area damage,
##   long cooldown, the hero can parry or dodge it).
## - Keys 1-4 = summon troops with leftover mana (mana refills slowly).
## - Q / E = spells, once unlocked by upgrades (Fire Rain, Fear Roar).
##
## All the numbers below are the BASE values. Upgrades add percent bonuses on
## top (see upgrade_list.gd). Use bonus("stat") / mult("stat") to read them.

signal mana_changed(current: float, maximum: float)
## Sent when a slam starts winding up, so the hero can try to dodge it.
signal slam_started(center: Vector3, radius: float)
## Sent when a claw swipe starts (the hero may jump back).
signal claw_started(from: Vector3, reach: float)
## Sent when the boss lands in the arena after jumping in.
signal landed
## Sent when the rage meter changes (0 - 100).
signal rage_changed(current: float)
## Sent once when the rage meter becomes full (the boss may transform now).
signal rage_full
## Sent when the boss gives the command roar (the hero may come for him).
signal command_roared(from: Vector3)
## An order was given to one demon type (the HUD shows it).
signal order_given(minion_type: String)
## A demon died during the horde phase: its soul flies into the rage meter (HUD).
signal troop_soul(world_position: Vector3, is_large: bool)
## DUEL TEST: sent after every committed move ("slash", "break" or "dash").
signal action_used(action: String)

@export_group("Movement")
@export var move_speed: float = 4.0

@export_group("Claw swipe (left click)")
@export var claw_damage: float = 24.0
## How far the claws reach, measured from the middle of the boss (meters).
@export var claw_range: float = 3.6
## How wide the swipe is (degrees). 120 = everything in a wide cone in front.
@export var claw_arc_degrees: float = 120.0
@export var claw_cooldown: float = 0.5
## Time from the click until the claws hit.
@export var claw_windup: float = 0.16
## How hard the claws push the hero away.
@export var claw_knockback: float = 4.0

@export_group("Ground slam (right click)")
@export var slam_damage: float = 85.0
@export var slam_radius: float = 4.2
## How far in front of the boss the slam lands.
@export var slam_reach: float = 2.6
@export var slam_cooldown: float = 4.0
## Delay before the slam hits: the boss rears up (gives the hero a chance to dodge).
@export var slam_windup: float = 0.55

@export_group("Transformation (the blast around the boss)")
## Damage and radius of the blast around the boss when he transforms.
@export var landing_damage: float = 50.0
@export var landing_radius: float = 4.0

@export_group("Mana")
## Mana to spend in round 1 (it grows every round, see main.gd).
@export var max_mana: float = 150.0
@export var mana_regen: float = 4.0  # mana per second, only in the boss fight

@export_group("Rage")
## The rage meter (0 - 100) fills while the hordes fight. The boss can only
## transform (F) when it is FULL, and is enraged afterwards. It fills from:
## Rage every second during the horde (so it always fills up).
@export var rage_per_second_waiting: float = 0.6
## Rage for every 1 % of the hero's health the troops take away.
@export var rage_per_hero_damage_percent: float = 0.25
## Rage for every troop that dies (they die for you...).
@export var rage_per_troop_death: float = 0.05
## Rage for every brute that dies (on top of rage_per_troop_death).
@export var rage_per_brute_death: float = 1.0
## Rage per second while the hero is surrounded (surround_count troops close to him).
@export var rage_surrounded_per_second: float = 0.5
@export var surround_count: int = 6
## With FULL rage: the landing does this much extra damage (1.0 = double).
@export var rage_landing_bonus: float = 1.0
## With FULL rage: the boss is enraged this many seconds after landing.
@export var enrage_max_seconds: float = 12.0
## While enraged (at full rage): claw and slam damage bonus (0.5 = +50 %).
@export var enrage_slam_bonus: float = 0.5
## While enraged (at full rage): claw and slam cooldowns are this much shorter (0.3 = 30 % faster).
@export var enrage_cooldown_cut: float = 0.3
## While enraged (at full rage): move speed bonus.
@export var enrage_speed_bonus: float = 0.2

@export_group("Rally")
## When the boss lands, the troops that are still alive fight harder:
@export var rally_damage_bonus: float = 0.25
@export var rally_speed_bonus: float = 0.15

@export_group("Normal form (horde phase)")
## In the horde phase you walk around as a SMALL, weak version of the boss.
## The damage must come from your horde. At full rage you TRANSFORM (F).
@export var normal_speed: float = 6.5
## Size of the boss model in normal form (1 = full size).
@export var normal_scale: float = 0.62
## Left click in normal form: a shove. Little damage, but it pushes the hero
## away (into your demons!) and staggers him for a moment.
@export var shove_damage: float = 10.0
@export var shove_range: float = 2.6
@export var shove_knockback: float = 9.0
@export var shove_stagger: float = 0.5
@export var shove_cooldown: float = 1.1
## Demons within this distance FOLLOW you while you move. Stand still and
## they go for the hero.
@export var follow_radius: float = 9.0
## Right click in normal form: the COMMAND ROAR. Every demon within this
## distance does its special move (imps swarm, minions shield wall, brutes
## charge, gargoyles dive). The hero hears it and may come for you!
@export var command_radius: float = 12.0
@export var command_cooldown: float = 7.0
@export var sacrifice_cooldown: float = 12.0
## Blood Sacrifice (E): demons within this distance of the boss are sacrificed...
@export var sacrifice_range: float = 10.0
## ...but at most this many...
@export var sacrifice_count: int = 6
## ...and each gives this much extra rage (on top of the normal rage for a dying demon).
@export var sacrifice_rage_each: float = 1.2
## War Drums (R, a Throne Room unlock): every demon charges the hero at once.
@export var war_drums_cooldown: float = 30.0
@export var war_drums_seconds: float = 3.5

@export_group("Spells")
@export var fire_rain_damage_per_second: float = 30.0
@export var fire_rain_radius: float = 2.8
@export var fire_rain_duration: float = 3.0
@export var fire_rain_cooldown: float = 12.0
@export var fear_roar_range: float = 9.0
@export var fear_roar_duration: float = 2.0
@export var fear_roar_cooldown: float = 15.0

## How many times each upgrade was picked: upgrade id -> count.
var upgrade_levels: Dictionary = {}
## Total bonus per stat: stat name -> number (see upgrade_list.gd).
var bonuses: Dictionary = {}

var base_max_health: float = 0.0
var mana: float = 0.0
## False while the boss waits outside (planning and horde phases).
var in_arena: bool = false
## Where the mouse points on the ground.
var aim_point: Vector3 = Vector3.ZERO
## Set to true by the automatic test (scripts/debug/autotest.gd) so it can steer.
var controlled_by_ai: bool = false
## Movement input used when controlled_by_ai is true.
var ai_move_input: Vector2 = Vector2.ZERO

var spell_cooldowns: Dictionary = {"fire_rain": 0.0, "fear_roar": 0.0}
## True in the horde phase: the small, weak boss walks around with his horde.
var normal_form: bool = false
## Cooldowns of the normal-form abilities (seconds left).
var ability_cooldowns: Dictionary = {"shove": 0.0, "command": 0.0, "sacrifice": 0.0, "war_drums": 0.0}
var _full_body_radius: float = 0.0
## The rage meter, 0 - 100 (see the "Rage" group above).
var rage: float = 0.0
## Seconds of enrage left, and how strong it is (0 - 1, from the rage at landing).
var enrage_left: float = 0.0
var enrage_power: float = 0.0
var _enrage_spark_timer: float = 0.0
var _slam_cooldown_left: float = 0.0
var _claw_cooldown_left: float = 0.0
var _is_clawing: bool = false
## 1 = the next swipe is the right claw, -1 = the left claw.
var _claw_side: float = 1.0
var _stun_left: float = 0.0
var _is_slamming: bool = false
var _second_wind_used: bool = false

# ---- Duel test (data/duel_settings.tres): three committed moves.
## The last 3 moves, oldest first, e.g. ["slash", "slash", "break"] (HUD + hero).
var action_history: Array[String] = []
## The move whose hit is landing right now ("slash" / "break"), so the hero
## knows what hit him.
var current_move: String = ""
var duel_cooldowns: Dictionary = {"slash": 0.0, "break": 0.0, "dash": 0.0}
## While > 0 the boss is committed: no walking, no turning, no other move.
var _committed_left: float = 0.0
var _dash_left: float = 0.0
var _dash_dir: Vector3 = Vector3.ZERO
var _parry_left: float = 0.0
## The attacks you bought at the War Table (boss_attacks.gd), keys 1 2 3.
var attack_slots: Array[String] = []
var attack_cooldowns: Dictionary = {}
# Horn Charge: rushing forward.
var _rush_left: float = 0.0
var _rush_velocity: Vector3 = Vector3.ZERO
var _rush_hit: bool = false

## Where new units are added (the "Units" node in main.tscn).
@onready var _units_parent: Node = get_parent()


func _ready() -> void:
	super()
	add_to_group("boss")
	damage_number_color = Color(1, 0.6, 0.2)
	base_max_health = max_health
	_full_body_radius = body_radius
	mana = max_mana
	leave_arena()


# ---------------------------------------------------------------- Upgrades

## The total bonus for a stat, e.g. bonus("slam_damage") = 30 after two +15% upgrades.
func bonus(stat: String) -> float:
	return bonuses.get(stat, 0.0)


## A percent bonus as a multiplier: 30% -> 1.3
func mult(stat: String) -> float:
	return 1.0 + bonus(stat) / 100.0


func upgrade_level(upgrade_id: String) -> int:
	return upgrade_levels.get(upgrade_id, 0)


func has_spell(spell: String) -> bool:
	return bonus("spell_" + spell) > 0.0


## Called by Upgrades.apply().
func add_upgrade(upgrade: Dictionary) -> void:
	upgrade_levels[upgrade["id"]] = upgrade_level(upgrade["id"]) + 1
	# A new attack from the War Table goes into a free slot (keys 1 2 3).
	var attack: String = upgrade.get("attack", "")
	if attack != "" and not attack_slots.has(attack) and attack_slots.size() < 3:
		attack_slots.append(attack)
	for stat in String(upgrade["stat"]).split(","):
		bonuses[stat.strip_edges()] = bonus(stat.strip_edges()) + float(upgrade["value"])
	# Max health may have changed: keep the same amount of missing health.
	var new_max := base_max_health * mult("boss_health")
	var gained := new_max - max_health
	max_health = new_max
	heal(gained)


# Effective values (base value + upgrades).
func get_claw_damage() -> float: return claw_damage * mult("claw_damage") * (1.0 + enrage_slam_bonus * enrage_factor())
func get_claw_cooldown() -> float: return claw_cooldown * maxf(1.0 - bonus("claw_speed") / 100.0, 0.4) * (1.0 - enrage_cooldown_cut * enrage_factor())
func get_slam_damage() -> float: return slam_damage * mult("slam_damage") * (1.0 + enrage_slam_bonus * enrage_factor())
func get_slam_radius() -> float: return slam_radius * mult("slam_radius")
func get_slam_cooldown() -> float: return slam_cooldown * maxf(1.0 - bonus("slam_cooldown") / 100.0, 0.3) * (1.0 - enrage_cooldown_cut * enrage_factor())
func get_move_speed() -> float: return move_speed * mult("boss_speed") * (1.0 + enrage_speed_bonus * enrage_factor())


# ---------------------------------------------------------------- Rage

## How enraged the boss is right now: 0 = not at all, 1 = full rage.
func enrage_factor() -> float:
	return enrage_power if enrage_left > 0.0 else 0.0


## Adds rage (only while the boss waits outside; the hordes build it up).
## Upgrades with the stat "rage_gain" make it fill faster.
func add_rage(amount: float) -> void:
	if in_arena or amount <= 0.0 or rage >= 100.0:
		return
	rage = clampf(rage + amount * mult("rage_gain"), 0.0, 100.0)
	rage_changed.emit(rage)
	if rage >= 100.0:
		rage_full.emit()


## True when the rage meter is full and the boss may transform (F).
func is_rage_full() -> bool:
	return rage >= 100.0


func _update_enrage(delta: float) -> void:
	if enrage_left <= 0.0:
		return
	enrage_left = maxf(enrage_left - delta, 0.0)
	# The meter drains while the enrage lasts.
	rage = 100.0 * enrage_power * enrage_left / maxf(enrage_max_seconds * enrage_power, 0.01)
	rage_changed.emit(rage)
	_enrage_spark_timer -= delta
	if _enrage_spark_timer <= 0.0:
		_enrage_spark_timer = 0.25
		Effects.spawn_sparks(_units_parent, global_position + Vector3(0, 2.0, 0), Color(1, 0.15, 0.05), 6, 3.0, 0.12)
	if enrage_left <= 0.0:
		Effects.spawn_text(_units_parent, global_position + Vector3(0, 4.5, 0), "rage fades", Color(0.8, 0.5, 0.4), 40)


# ---------------------------------------------------------------- Every frame

func _physics_process(delta: float) -> void:
	if normal_form and not is_dead:
		_normal_form_process(delta)
		return
	if is_dead or not in_arena:
		return
	update_status_effects(delta)
	_update_enrage(delta)

	# Mana refills slowly during the boss fight.
	if mana < max_mana:
		mana = minf(mana + mana_regen * mult("mana_regen") * delta, max_mana)
		mana_changed.emit(mana, max_mana)
	_slam_cooldown_left = maxf(_slam_cooldown_left - delta, 0.0)
	_claw_cooldown_left = maxf(_claw_cooldown_left - delta, 0.0)
	for spell in spell_cooldowns:
		spell_cooldowns[spell] = maxf(spell_cooldowns[spell] - delta, 0.0)

	# Stunned (the hero parried us): can't move or attack.
	if _stun_left > 0.0:
		_stun_left -= delta
		velocity = Vector3.ZERO
		return

	if not controlled_by_ai:
		aim_point = get_mouse_ground_point()
	# Duel test: a committed move holds the boss in place (no turning either).
	for move in duel_cooldowns:
		duel_cooldowns[move] = maxf(duel_cooldowns[move] - delta, 0.0)
	_parry_left = maxf(_parry_left - delta, 0.0)
	for attack in attack_cooldowns:
		attack_cooldowns[attack] = maxf(attack_cooldowns[attack] - delta, 0.0)
	if _rush_left > 0.0:
		_rush_left -= delta
		var before := global_position
		velocity = _rush_velocity
		move_and_slide()
		global_position = Arena.clamp_position(global_position, body_radius)
		BossAttacks.rush_tick(self, before)
		if _rush_left <= 0.0:
			Effects.spawn_puff(_units_parent, global_position, Color(0.5, 0.42, 0.38, 0.6), 12, 1.2)
		return
	if _dash_left > 0.0:
		_dash_left -= delta
		var duel := DuelSettings.current()
		velocity = _dash_dir * duel.dash_distance / duel.dash_seconds
		move_and_slide()
		global_position = Arena.clamp_position(global_position, body_radius)
		return
	if _committed_left > 0.0:
		_committed_left -= delta
		velocity = Vector3.ZERO
		return
	# The boss turns instantly to the mouse: your claws go where you aim.
	face_towards(aim_point, true)

	# Read WASD. The camera looks "north" (towards -Z), so up on the keyboard = -Z.
	var input := ai_move_input
	if not controlled_by_ai:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var speed := get_move_speed()
	if _is_slamming:
		speed *= 0.2  # The boss almost stops while slamming.
	elif _is_clawing:
		speed *= 0.6
	velocity = Vector3(input.x, 0.0, input.y) * speed
	move_and_slide()
	global_position = Arena.clamp_position(global_position, body_radius)


func _unhandled_input(event: InputEvent) -> void:
	if is_dead or controlled_by_ai:
		return
	if normal_form:
		if event.is_action_pressed("attack"):
			try_shove()
		elif event.is_action_pressed("slam"):
			try_command_roar()
		elif event.is_action_pressed("spell_2"):
			try_sacrifice()
		elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
			try_war_drums()
		return
	if not in_arena:
		return
	if DuelSettings.enabled():
		if event.is_action_pressed("attack"):
			try_fast_slash()
		elif event.is_action_pressed("slam"):
			try_heavy_break()
		elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_SPACE, KEY_SHIFT]:
			try_dash_parry()
		elif event.is_action_pressed("summon_1"):
			try_attack_slot(0)
		elif event.is_action_pressed("summon_2"):
			try_attack_slot(1)
		elif event.is_action_pressed("summon_3"):
			try_attack_slot(2)
		elif event.is_action_pressed("spell_1"):
			try_fire_rain()
		elif event.is_action_pressed("spell_2"):
			try_fear_roar()
		return
	if event.is_action_pressed("attack"):
		try_claw()
	elif event.is_action_pressed("slam"):
		try_slam()
	elif event.is_action_pressed("spell_1"):
		try_fire_rain()
	elif event.is_action_pressed("spell_2"):
		try_fear_roar()
	for i in MinionData.ORDER.size():
		if event.is_action_pressed("summon_%d" % (i + 1)):
			try_summon(MinionData.ORDER[i])


# ---------------------------------------------------------------- Entering / leaving

## Hides the boss (he waits outside while his hordes fight).
func leave_arena() -> void:
	in_arena = false
	normal_form = false
	_set_form_size(1.0)
	visible = false
	collision_layer = 0
	velocity = Vector3.ZERO
	_second_wind_used = false
	action_history.clear()
	current_move = ""
	_committed_left = 0.0
	_dash_left = 0.0
	_parry_left = 0.0
	_rush_left = 0.0
	for move in duel_cooldowns:
		duel_cooldowns[move] = 0.0
	attack_cooldowns.clear()
	rage = 0.0
	enrage_left = 0.0
	enrage_power = 0.0
	rage_changed.emit(rage)
	for spell in spell_cooldowns:
		spell_cooldowns[spell] = 0.0


## FULL RAGE + F: the boss TRANSFORMS where he stands: he grows to full
## size and the ground explodes around him. Sends "landed" when it is done.
func transform() -> void:
	if not normal_form or not is_rage_full():
		return
	normal_form = false
	velocity = Vector3.ZERO
	play_action_animation("roar", 0.3)
	Effects.play_sound(self, "roar", 2.0, 0.05)
	Effects.spawn_ring(_units_parent, global_position, landing_radius, Color(1, 0.2, 0.05, 0.35), 0.5)
	# He swells up: small -> too big -> full size.
	if model:
		var grow := model.create_tween()
		grow.tween_property(model, "scale", Vector3.ONE * 1.25, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		grow.tween_property(model, "scale", Vector3.ONE, 0.2)
	await get_tree().create_timer(0.4).timeout
	if is_dead:
		return
	_set_form_size(1.0)
	_land(global_position)


## The ground explodes around the boss (end of the transformation).
func _land(target: Vector3) -> void:
	in_arena = true
	collision_layer = 2
	_slam_cooldown_left = 0.5
	Effects.spawn_ring(_units_parent, target, landing_radius, Color(1, 0.45, 0.1, 0.5), 0.5)
	Effects.spawn_text(_units_parent, target + Vector3(0, 6, 0), "THE BOSS TRANSFORMS", Color(1, 0.4, 0.2), 80)
	# The biggest moment of the round: full shake, zoom punch, a longer freeze.
	Effects.add_trauma(get_viewport(), 1.0)
	Effects.punch_zoom(get_viewport(), 0.18)
	Effects.spawn_debris(_units_parent, target, 26, 10.0)
	Effects.spawn_ground_cracks(_units_parent, target, landing_radius * 1.1, 12)
	Effects.spawn_sparks(_units_parent, target + Vector3(0, 0.2, 0), Color(1.0, 0.4, 0.1), 70, 10.0, 0.18)
	Effects.spawn_shockwave(_units_parent, target, landing_radius * 2.2, Color(1, 0.5, 0.15, 0.8), 0.6)
	Effects.spawn_shockwave(_units_parent, target, landing_radius * 1.3, Color(1, 0.85, 0.5, 0.9), 0.35)
	Effects.spawn_puff(_units_parent, target, Color(0.4, 0.33, 0.3, 0.7), 26, 2.0)
	Effects.spawn_splat(_units_parent, target, Color(0.1, 0.04, 0.02, 0.45), landing_radius * 0.4)
	Effects.screen_flash(get_tree(), Color(1, 0.5, 0.2, 0.35), 0.3)
	Effects.play_sound(self, "boss_land", 2.0, 0.05)
	Effects.hit_stop(get_tree(), 0.15)
	# Rage: a harder blast, then the boss is enraged for a while.
	var power := rage / 100.0
	_damage_heroes_in_circle(target, landing_radius * (1.0 + 0.25 * power),
		landing_damage * mult("landing_damage") * (1.0 + rage_landing_bonus * power))
	if power > 0.05:
		enrage_power = power
		enrage_left = enrage_max_seconds * power
		Effects.spawn_text(_units_parent, target + Vector3(0, 7.5, 0), "ENRAGED! (%d%%)" % roundi(rage), Color(1, 0.15, 0.1), 70)
	landed.emit()


## Normal form is smaller: the model, and how wide he is for hits.
func _set_form_size(size: float) -> void:
	base_model_scale = size
	if model:
		model.scale = Vector3.ONE * size
	if _full_body_radius > 0.0:
		body_radius = _full_body_radius * size


# ---------------------------------------------------------------- Normal form (horde phase)

## The horde starts: the boss appears in NORMAL FORM at the south end of the
## arena (the hero comes in from the north). He is small and weak: lead your
## horde, shove the hero into it, and roar commands.
func enter_normal_form() -> void:
	normal_form = true
	in_arena = false
	visible = true
	collision_layer = 2
	_set_form_size(normal_scale)
	global_position = Vector3(0.0, 0.0, Arena.ARENA_HALF_SIZE.y - 4.0)
	aim_point = global_position + Vector3(0, 0, -1)
	for key in ability_cooldowns:
		ability_cooldowns[key] = 0.0


func _normal_form_process(delta: float) -> void:
	update_status_effects(delta)
	for key in ability_cooldowns:
		ability_cooldowns[key] = maxf(ability_cooldowns[key] - delta, 0.0)
	if _stun_left > 0.0:
		_stun_left -= delta
		velocity = consume_knockback(delta)
		move_and_slide()
		return
	if not controlled_by_ai:
		aim_point = get_mouse_ground_point()
	var input := ai_move_input
	if not controlled_by_ai:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = smooth_move(Vector3(input.x, 0.0, input.y) * normal_speed * mult("boss_speed"), delta, 14.0) + consume_knockback(delta)
	move_and_slide()
	global_position = Arena.clamp_position(global_position, body_radius)
	# Face where you walk; standing still, face the mouse (where you shove).
	if Vector2(velocity.x, velocity.z).length() > 0.5:
		face_towards(global_position + velocity)
	else:
		face_towards(aim_point)


## True while the boss walks (his demons nearby follow him).
func is_leading() -> bool:
	return normal_form and Vector2(velocity.x, velocity.z).length() > 1.0


## The hero can hit the boss in normal form AND in demon form.
func is_targetable() -> bool:
	return not is_dead and (in_arena or normal_form)


## 0 = ready, 1 = just used (HUD).
func get_ability_cooldown_ratio(ability: String) -> float:
	var total: float = {"shove": shove_cooldown, "command": command_cooldown, "sacrifice": sacrifice_cooldown, "war_drums": war_drums_cooldown}[ability]
	return ability_cooldowns[ability] / total


## Left click in normal form: shove. Pushes the hero away (into your demons)
## and staggers him. An EXHAUSTED hero is knocked to the ground!
func try_shove() -> void:
	if not normal_form or ability_cooldowns["shove"] > 0.0 or _stun_left > 0.0:
		return
	ability_cooldowns["shove"] = shove_cooldown
	play_action_animation("attack", 0.12)
	var forward := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	Effects.spawn_claw_slash(_units_parent, global_position + Vector3(0, 1.0, 0) + forward * 0.3,
		rotation.y, shove_range, Color(1.0, 0.6, 0.3, 1.0), 1.0, 110.0)
	for node in get_tree().get_nodes_in_group("hero_side"):
		var unit := node as Unit
		if unit.is_dead:
			continue
		var to_unit := unit.global_position - global_position
		to_unit.y = 0.0
		if to_unit.length() > shove_range + unit.body_radius + body_radius:
			continue
		if to_unit.length() > 0.5 and rad_to_deg(forward.angle_to(to_unit)) > 70.0:
			continue
		unit.take_damage(shove_damage * mult("claw_damage"), "boss")
		unit.apply_knockback(to_unit.normalized() * shove_knockback)
		if unit is Hero:
			(unit as Hero).shoved(shove_stagger)
		Effects.spawn_sparks(_units_parent, unit.global_position + Vector3(0, 1.1, 0), Color(1.0, 0.5, 0.2), 10, 5.0, 0.1)
		Effects.play_sound(self, "hit", -2.0, 0.1)
		Effects.shake_camera(get_viewport(), 0.1, 0.1)


## Right click in normal form: the COMMAND ROAR. Demons near you do their
## special move. Loud: the hero hears it and may come for you.
func try_command_roar() -> void:
	if not normal_form or ability_cooldowns["command"] > 0.0:
		return
	var obeying := 0
	for minion in Minion.near(get_tree(), global_position, command_radius):
		minion.obey_order()
		obeying += 1
	ability_cooldowns["command"] = command_cooldown
	play_action_animation("roar", 0.3)
	Effects.play_sound(self, "roar", 0.0, 0.05)
	Effects.spawn_shockwave(_units_parent, global_position, command_radius, Color(1, 0.3, 0.1, 0.7), 0.5)
	Effects.spawn_text(_units_parent, global_position + Vector3(0, 4.5, 0),
		"ROAR! (%d demons)" % obeying, Color(1, 0.4, 0.2), 64)
	Effects.add_trauma(get_viewport(), 0.25)
	order_given.emit("command")
	command_roared.emit(global_position)


## E in normal form: sacrifice the demons close to the boss for rage.
func try_sacrifice() -> void:
	if not normal_form or ability_cooldowns["sacrifice"] > 0.0:
		return
	var victims: Array[Minion] = []
	for minion in Minion.all_alive(get_tree()):
		if minion.global_position.distance_to(global_position) <= sacrifice_range:
			victims.append(minion)
	if victims.is_empty():
		Effects.spawn_text(_units_parent, global_position + Vector3(0, 5, 0), "no demons close enough", Color(0.8, 0.6, 0.6), 44)
		return
	ability_cooldowns["sacrifice"] = sacrifice_cooldown
	# The weakest first: imps before brutes.
	victims.sort_custom(func(a, b): return a.max_health < b.max_health)
	victims.resize(mini(victims.size(), sacrifice_count))
	play_action_animation("attack", 0.2)
	Effects.spawn_text(_units_parent, global_position + Vector3(0, 5.5, 0), "BLOOD SACRIFICE", Color(0.9, 0.1, 0.15), 72)
	Effects.spawn_shockwave(_units_parent, global_position, sacrifice_range, Color(0.8, 0.05, 0.1, 0.7), 0.5)
	for victim in victims:
		Effects.spawn_sparks(_units_parent, victim.global_position + Vector3(0, 0.8, 0), Color(0.9, 0.05, 0.1), 14, 5.0, 0.14)
		victim.die()
		add_rage(sacrifice_rage_each)


## R in normal form (needs the Throne Room unlock "War Drums"):
## EVERY demon on the field storms the hero at once.
func try_war_drums() -> void:
	if not normal_form or not Progress.is_unlocked("war_drums") or ability_cooldowns["war_drums"] > 0.0:
		return
	var demons := Minion.all_alive(get_tree())
	if demons.is_empty():
		return
	ability_cooldowns["war_drums"] = war_drums_cooldown
	play_action_animation("roar", 0.3)
	Effects.play_sound(self, "roar", 0.0, 0.05)
	Effects.add_trauma(get_viewport(), 0.45)
	Effects.spawn_text(_units_parent, global_position + Vector3(0, 5.5, 0), "WAR DRUMS!", Color(1, 0.55, 0.2), 80)
	for minion in demons:
		minion.storm(war_drums_seconds)
	order_given.emit("war_drums")


# ---------------------------------------------------------------- Claw swipe

func can_claw() -> bool:
	return _claw_cooldown_left <= 0.0 and not _is_slamming and not _is_clawing and _stun_left <= 0.0 and not is_dead and in_arena


## Which claw swiped last: 1 = right, -1 = left (used by the automatic test).
func claw_side_used() -> float:
	return -_claw_side


## 0 = ready, 1 = just used. Used by the HUD.
func get_claw_cooldown_ratio() -> float:
	return _claw_cooldown_left / get_claw_cooldown()


## Left click: a fast swipe with one claw. The claws take turns (right, left,
## right ...) and every swipe hits everything in a wide cone in front.
func try_claw() -> void:
	if not can_claw():
		return
	_is_clawing = true
	_claw_cooldown_left = get_claw_cooldown()
	var side := _claw_side
	_claw_side = -_claw_side
	claw_started.emit(global_position, claw_range)
	play_action_animation("attack" if side > 0.0 else "attack_left", claw_windup)
	Effects.play_sound(self, "swing", -4.0, 0.15)
	await get_tree().create_timer(claw_windup, false).timeout
	_is_clawing = false
	if is_dead or not in_arena:
		return
	var forward := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	Effects.spawn_claw_slash(_units_parent, global_position + Vector3(0, 1.6, 0) + forward * 0.4,
		rotation.y, claw_range, Color(1.0, 0.55, 0.2, 1.0), side, claw_arc_degrees)
	var hits := 0
	var damage := get_claw_damage()
	for hero in get_tree().get_nodes_in_group("hero_side"):
		var unit := hero as Unit
		if unit.is_dead:
			continue
		var to_unit := unit.global_position - global_position
		to_unit.y = 0.0
		if to_unit.length() > claw_range + unit.body_radius:
			continue
		# Inside the cone in front of the boss? (Very close counts too.)
		if to_unit.length() > body_radius and rad_to_deg(forward.angle_to(to_unit)) > claw_arc_degrees / 2.0:
			continue
		unit.take_damage(damage, "boss")
		unit.apply_knockback(to_unit.normalized() * claw_knockback)
		Effects.spawn_sparks(_units_parent, unit.global_position + Vector3(0, 1.1, 0), Color(1.0, 0.3, 0.15), 12, 5.0, 0.1)
		hits += 1
	if hits > 0:
		Effects.hit_stop(get_tree(), 0.04)
		Effects.shake_camera(get_viewport(), 0.12, 0.12)
		Effects.play_sound(self, "hit", 0.0, 0.1)
		if bonus("slam_lifesteal") > 0.0:
			heal(damage * hits * bonus("slam_lifesteal") / 200.0)


# ---------------------------------------------------------------- Ground slam

func can_slam() -> bool:
	return _slam_cooldown_left <= 0.0 and not _is_slamming and not _is_clawing and _stun_left <= 0.0 and not is_dead and in_arena


## 0 = ready, 1 = just used. Used by the HUD.
func get_slam_cooldown_ratio() -> float:
	return _slam_cooldown_left / get_slam_cooldown()


func get_slam_center() -> Vector3:
	var forward := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	return global_position + forward * slam_reach


## Right click: the boss rears up with both fists and wings high, hops, and
## crashes down. Big damage in a wide circle, but slow and with a long cooldown.
func try_slam() -> void:
	if not can_slam():
		return
	_is_slamming = true
	_slam_cooldown_left = get_slam_cooldown()
	var radius := get_slam_radius()
	var center := get_slam_center()
	slam_started.emit(center, radius)
	# Warning circle on the ground while winding up.
	Effects.spawn_ring(_units_parent, center, radius, Color(1, 0.3, 0.1, 0.3), slam_windup)
	play_action_animation("slam", slam_windup)
	Effects.play_sound(self, "roar", -6.0, 0.1)
	# A small hop: up while rearing, then a fast fall into the impact.
	if model:
		var hop := model.create_tween()
		hop.tween_property(model, "position:y", 0.7, slam_windup * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		hop.tween_property(model, "position:y", 0.0, slam_windup * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(slam_windup, false).timeout
	_is_slamming = false
	if is_dead:
		return
	if model:
		model.position.y = 0.0
		model.scale = Vector3(1.18, 0.82, 1.18) * base_model_scale
		model.create_tween().tween_property(model, "scale", Vector3.ONE * base_model_scale, 0.25)
	# The slam lands in front of the boss right now, so turning during the windup moves it.
	center = get_slam_center()
	Effects.spawn_ring(_units_parent, center, radius, Color(1, 0.5, 0.1, 0.8), 0.35)
	Effects.add_trauma(get_viewport(), 0.6)
	Effects.spawn_sparks(_units_parent, center + Vector3(0, 0.2, 0), Color(1.0, 0.5, 0.15), 40, 9.0, 0.15)
	Effects.spawn_shockwave(_units_parent, center, radius * 1.5, Color(1, 0.5, 0.15, 0.85), 0.45)
	Effects.spawn_shockwave(_units_parent, center, radius * 0.9, Color(1, 0.85, 0.5, 0.9), 0.25)
	Effects.spawn_puff(_units_parent, center, Color(0.4, 0.33, 0.3, 0.65), 18, 1.6)
	Effects.spawn_debris(_units_parent, center, 20, 8.0)
	Effects.spawn_ground_cracks(_units_parent, center, radius * 0.9)
	Effects.screen_flash(get_tree(), Color(1, 0.55, 0.2, 0.2), 0.2)
	Effects.play_sound(self, "slam", 2.0, 0.08)
	var damage := get_slam_damage()
	var hits := _damage_heroes_in_circle(center, radius, damage)
	# Demons in the slam are knocked over too, but not hurt (the slam is for the hero).
	for troop in get_tree().get_nodes_in_group("minions"):
		var unit := troop as Unit
		if unit and not unit.is_dead and unit.global_position.distance_to(center) <= radius:
			var away := unit.global_position - center
			away.y = 0.0
			unit.apply_knockback(away.normalized() * 3.0 if away.length() > 0.1 else Vector3.ZERO)
	if hits > 0:
		Effects.hit_stop(get_tree(), 0.1)
		Effects.shake_camera(get_viewport(), 0.25, 0.15)
		if bonus("slam_lifesteal") > 0.0:
			heal(damage * hits * bonus("slam_lifesteal") / 100.0)


## Hurts every hero inside the circle. Returns how many were hit.
func _damage_heroes_in_circle(center: Vector3, radius: float, amount: float) -> int:
	var hits := 0
	for hero in get_tree().get_nodes_in_group("hero_side"):
		var unit := hero as Unit
		if unit.is_dead:
			continue
		var dist := Vector2(unit.global_position.x - center.x, unit.global_position.z - center.z).length()
		if dist <= radius + unit.body_radius:
			unit.take_damage(amount, "boss")
			var away := unit.global_position - center
			unit.apply_knockback(away.normalized() * 10.0 if away.length() > 0.1 else Vector3.BACK * 10.0)
			hits += 1
	return hits


## Called by the hero's shield when he parries a slam.
func stun(duration: float) -> void:
	_stun_left = maxf(_stun_left, duration)
	Effects.spawn_text(_units_parent, global_position + Vector3(0, 3.5, 0), "STUNNED", Color(1, 1, 0.4))


# ---------------------------------------------------------------- Duel test

## DUEL TEST: the boss starts the round in his full demon form at the south
## end of the arena (no horde phase, no rage meter, no transformation).
func enter_duel() -> void:
	normal_form = false
	visible = true
	in_arena = true
	collision_layer = 2
	_set_form_size(1.0)
	global_position = Vector3(0.0, 0.0, Arena.ARENA_HALF_SIZE.y - 8.0)
	aim_point = global_position + Vector3(0, 0, -1)
	_slam_cooldown_left = 0.0
	_claw_cooldown_left = 0.0
	play_action_animation("roar", 0.3)
	Effects.spawn_shockwave(_units_parent, global_position, 4.0, Color(1, 0.45, 0.15, 0.8), 0.5)


func is_committed() -> bool:
	return _committed_left > 0.0 or _dash_left > 0.0 or _rush_left > 0.0 or _is_clawing or _is_slamming


## Keys 1 2 3: the attack in that slot (bought at the War Table).
func try_attack_slot(index: int) -> void:
	if index < attack_slots.size():
		BossAttacks.use(self, attack_slots[index])


func can_use_attack(attack: String) -> bool:
	return in_arena and not is_dead and _stun_left <= 0.0 and not is_committed() and attack_cooldowns.get(attack, 0.0) <= 0.0


## 0 = ready, 1 = just used (HUD).
func get_attack_cooldown_ratio(attack: String) -> float:
	return clampf(attack_cooldowns.get(attack, 0.0) / maxf(BossAttacks.cooldown_of(self, attack), 0.01), 0.0, 1.0)


## True while a hero blow that hits the boss would be parried.
func is_parrying() -> bool:
	return _parry_left > 0.0


func can_use_move(move: String) -> bool:
	return in_arena and not is_dead and _stun_left <= 0.0 and not is_committed() and duel_cooldowns[move] <= 0.0


## 0 = ready, 1 = just used (HUD).
func get_move_cooldown_ratio(move: String) -> float:
	var duel := DuelSettings.current()
	var total: float = {"slash": duel.slash_cooldown + duel.slash_windup + duel.slash_recovery,
		"break": duel.break_cooldown + duel.break_windup + duel.break_recovery,
		"dash": duel.dash_cooldown + duel.dash_seconds + duel.dash_recovery}[move]
	var left: float = duel_cooldowns[move]
	if is_committed() and move != "dash" and _committed_left > left:
		left = _committed_left
	return clampf(left / total, 0.0, 1.0)


func _record_action(move: String) -> void:
	action_history.append(move)
	while action_history.size() > 3:
		action_history.pop_front()
	action_used.emit(move)


## LEFT CLICK: a quick claw slash in a cone. The cone shows on the floor for a
## split second, then it hits. You are committed until it is over.
func try_fast_slash() -> void:
	if not can_use_move("slash"):
		return
	var duel := DuelSettings.current()
	_committed_left = duel.slash_windup + duel.slash_recovery
	duel_cooldowns["slash"] = duel.slash_windup + duel.slash_recovery + duel.slash_cooldown
	_is_clawing = true
	var side := _claw_side
	_claw_side = -_claw_side
	_record_action("slash")
	claw_started.emit(global_position, duel.slash_range)
	Effects.spawn_telegraph_cone(_units_parent, global_position, rotation.y, duel.slash_range, duel.slash_arc_degrees,
		duel.slash_windup, Color(1.0, 0.6, 0.2))
	play_action_animation("attack" if side > 0.0 else "attack_left", duel.slash_windup)
	Effects.play_sound(self, "swing", -4.0, 0.15)
	await get_tree().create_timer(duel.slash_windup, false).timeout
	_is_clawing = false
	if is_dead or not in_arena:
		return
	var forward := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	Effects.spawn_claw_slash(_units_parent, global_position + Vector3(0, 1.6, 0) + forward * 0.4,
		rotation.y, duel.slash_range, Color(1.0, 0.55, 0.2, 1.0), side, duel.slash_arc_degrees)
	current_move = "slash"
	var hits := 0
	# Variant "Burning Claws": the floor in front of you burns.
	if bonus("var_burning_claws") > 0.0:
		BossAttacks.spawn_fire_patch(self, global_position + forward * duel.slash_range * 0.6, 1.4, duel.burning_claws_seconds)
	for unit in _heroes_in_cone(forward, duel.slash_range, duel.slash_arc_degrees):
		var before := unit.health
		unit.take_damage(duel.slash_damage * mult("claw_damage"), "boss")
		# Variant "Vampire Claws": heal from the damage you deal.
		if bonus("var_vampire_claws") > 0.0 and unit.health < before:
			heal((before - unit.health) * duel.vampire_claws_heal)
			Effects.spawn_sparks(_units_parent, global_position + Vector3(0, 2.0, 0), Color(0.9, 0.1, 0.2), 6, 2.0, 0.08)
		var push := unit.global_position - global_position
		push.y = 0.0
		if unit is Hero:
			(unit as Hero).recoil(push.normalized() * duel.knockback_slash, 0.12)
		else:
			unit.apply_knockback(push.normalized() * claw_knockback)
		Effects.spawn_sparks(_units_parent, unit.global_position + Vector3(0, 1.1, 0), Color(1.0, 0.3, 0.15), 14, 5.0, 0.1)
		Effects.kick_camera(get_viewport(), push, duel.kick_slash)
		hits += 1
	current_move = ""
	if hits > 0:
		Effects.hit_stop(get_tree(), duel.hitstop_slash)
		Effects.shake_camera(get_viewport(), 0.08, 0.08)
		Effects.play_sound(self, "hit", 0.0, 0.1)


## RIGHT CLICK: a slow, heavy overhead blow. A red circle fills up in front of
## the boss, then it lands. It CRACKS the hero's SHIELD UP and GUARD STANCE.
func try_heavy_break() -> void:
	if not can_use_move("break"):
		return
	var duel := DuelSettings.current()
	_committed_left = duel.break_windup + duel.break_recovery
	duel_cooldowns["break"] = duel.break_windup + duel.break_recovery + duel.break_cooldown
	_is_slamming = true
	_record_action("break")
	var forward := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	# Variant "Wide Break": a bigger circle.
	var break_radius := duel.break_radius * (duel.wide_break_mult if bonus("var_wide_break") > 0.0 else 1.0)
	var center := global_position + forward * (body_radius + break_radius * 0.6)
	slam_started.emit(center, break_radius)
	Effects.spawn_telegraph_circle(_units_parent, center, break_radius, duel.break_windup, Color(1.0, 0.2, 0.1))
	play_action_animation("slam", duel.break_windup)
	Effects.play_sound(self, "roar", -6.0, 0.1)
	if model:
		var hop := model.create_tween()
		hop.tween_property(model, "position:y", 0.7, duel.break_windup * 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		hop.tween_property(model, "position:y", 0.0, duel.break_windup * 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(duel.break_windup, false).timeout
	_is_slamming = false
	if is_dead or not in_arena:
		return
	if model:
		model.position.y = 0.0
		model.scale = Vector3(1.18, 0.82, 1.18) * base_model_scale
		model.create_tween().tween_property(model, "scale", Vector3.ONE * base_model_scale, 0.25)
	Effects.add_trauma(get_viewport(), 0.6)
	Effects.spawn_sparks(_units_parent, center + Vector3(0, 0.2, 0), Color(1.0, 0.5, 0.15), 40, 9.0, 0.15)
	Effects.spawn_shockwave(_units_parent, center, break_radius * 1.5, Color(1, 0.5, 0.15, 0.85), 0.45)
	Effects.spawn_debris(_units_parent, center, 16, 8.0)
	Effects.spawn_ground_cracks(_units_parent, center, break_radius * 0.9)
	Effects.spawn_light_flash(_units_parent, center + Vector3(0, 0.8, 0), Color(1.0, 0.5, 0.2), 4.0, break_radius * 2.0, 0.3)
	Effects.play_sound(self, "slam", 2.0, 0.08)
	current_move = "break"
	var hits := 0
	for hero in get_tree().get_nodes_in_group("hero_side"):
		var unit := hero as Unit
		if unit.is_dead:
			continue
		var dist := Vector2(unit.global_position.x - center.x, unit.global_position.z - center.z).length()
		if dist > break_radius + unit.body_radius:
			continue
		var damage := duel.break_damage * mult("slam_damage")
		# Variant "Bone Breaker": the Break knocks him DOWN (not more often than his down cooldown).
		if unit is Hero and bonus("var_bone_breaker") > 0.0:
			(unit as Hero).knock_down()
		# The Break cracks his guard: more damage and a long stagger (your opening).
		if unit is Hero and (unit as Hero).crack_guard(duel.break_vs_guard_stagger):
			damage *= duel.break_vs_guard_damage
		unit.take_damage(damage, "boss")
		var away := unit.global_position - center
		away.y = 0.0
		var push_dir := away.normalized() if away.length() > 0.1 else forward
		if unit is Hero:
			(unit as Hero).recoil(push_dir * duel.knockback_heavy, 0.3)
		else:
			unit.apply_knockback(push_dir * 7.0)
		# White, then hot orange: you SEE the blow land.
		Effects.impact_flash(unit.model, duel.heavy_flash_color)
		Effects.spawn_impact(_units_parent, unit.global_position + Vector3(0, 1.2, 0), Color(1.0, 0.55, 0.2), 1.3)
		Effects.kick_camera(get_viewport(), push_dir, duel.kick_heavy)
		hits += 1
	current_move = ""
	if hits > 0:
		Effects.hit_stop(get_tree(), duel.hitstop_heavy)
		Effects.shake_camera(get_viewport(), 0.18, 0.12)


## SPACE / SHIFT: a short dash (where you walk, or towards the mouse). For a
## moment you PARRY: a hero blow that lands now is stopped and stuns him.
func try_dash_parry() -> void:
	if not can_use_move("dash"):
		return
	var duel := DuelSettings.current()
	var input := ai_move_input if controlled_by_ai else Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := Vector3(input.x, 0.0, input.y)
	if dir.length() < 0.1:
		dir = aim_point - global_position
		dir.y = 0.0
	_dash_dir = dir.normalized() if dir.length() > 0.1 else Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	_dash_left = duel.dash_seconds
	_committed_left = duel.dash_recovery
	_parry_left = duel.parry_window
	duel_cooldowns["dash"] = duel.dash_seconds + duel.dash_recovery + duel.dash_cooldown / mult("dash_speed")
	_record_action("dash")
	Effects.spawn_puff(_units_parent, global_position, Color(0.5, 0.45, 0.4, 0.5), 10, 1.0)
	Effects.flash_model(model, Color(0.6, 0.85, 1.0, 0.6), duel.parry_window)
	# Variant "Ember Dash": fire where you start and where you land.
	if bonus("var_ember_dash") > 0.0:
		BossAttacks.spawn_fire_patch(self, global_position, 1.3, duel.ember_dash_seconds)
		get_tree().create_timer(duel.dash_seconds, false).timeout.connect(func():
			if in_arena and not is_dead:
				BossAttacks.spawn_fire_patch(self, global_position, 1.3, duel.ember_dash_seconds))
	Effects.play_sound(self, "swing", -2.0, 0.2)


func _on_parry(hero: Hero) -> void:
	var duel := DuelSettings.current()
	_parry_left = 0.0
	hero.parried(duel.parry_stun)
	# Variant "Riposte Dash": the parry hits back.
	if bonus("var_riposte_dash") > 0.0:
		hero.take_damage(duel.riposte_dash_damage * mult("attack_power"), "boss")
	Effects.hit_stop(get_tree(), 0.15)
	Effects.punch_zoom(get_viewport(), 0.08)
	Effects.add_trauma(get_viewport(), 0.35)
	Effects.spawn_sparks(_units_parent, global_position + Vector3(0, 2.0, 0), Color(0.6, 0.85, 1.0), 30, 7.0, 0.14)
	Effects.spawn_shockwave(_units_parent, global_position, 2.5, Color(0.6, 0.85, 1.0, 0.9), 0.3)
	Effects.spawn_text(_units_parent, global_position + Vector3(0, 6.0, 0), "PARRY!", Color(0.6, 0.85, 1.0), 72)
	Effects.play_sound(self, "hit", 2.0, 0.05)


## Heroes (and companions) inside the cone in front of the boss.
func _heroes_in_cone(forward: Vector3, reach: float, arc_degrees: float) -> Array[Unit]:
	var found: Array[Unit] = []
	for hero in get_tree().get_nodes_in_group("hero_side"):
		var unit := hero as Unit
		if unit.is_dead:
			continue
		var to_unit := unit.global_position - global_position
		to_unit.y = 0.0
		if to_unit.length() > reach + unit.body_radius:
			continue
		if to_unit.length() > body_radius and rad_to_deg(forward.angle_to(to_unit)) > arc_degrees / 2.0:
			continue
		found.append(unit)
	return found


# ---------------------------------------------------------------- Spells

## 0 = ready, 1 = just used. Used by the HUD.
func get_spell_cooldown_ratio(spell: String) -> float:
	var total := fire_rain_cooldown if spell == "fire_rain" else fear_roar_cooldown
	return spell_cooldowns[spell] / total


## Q: fire rains down around the aim point for a few seconds.
func try_fire_rain() -> void:
	if not has_spell("fire_rain") or spell_cooldowns["fire_rain"] > 0.0 or not in_arena or is_dead:
		return
	spell_cooldowns["fire_rain"] = fire_rain_cooldown
	var center := aim_point
	var dps := fire_rain_damage_per_second * mult("fire_rain_power")
	Effects.spawn_text(_units_parent, global_position + Vector3(0, 4.5, 0), "FIRE RAIN", Color(1, 0.5, 0.1), 64)
	var ticks := int(fire_rain_duration / 0.25)
	for i in ticks:
		Effects.spawn_ring(_units_parent, center, fire_rain_radius, Color(1, 0.3, 0.05, 0.18), 0.25)
		for k in 2:
			var offset := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf() * fire_rain_radius
			Effects.spawn_fireball(_units_parent, center + offset)
		for hero in get_tree().get_nodes_in_group("hero_side"):
			var unit := hero as Unit
			var d := Vector2(unit.global_position.x - center.x, unit.global_position.z - center.z).length()
			if not unit.is_dead and d <= fire_rain_radius + unit.body_radius:
				unit.take_damage(dps * 0.25, "boss")
		await get_tree().create_timer(0.25, false).timeout
		if is_dead or not in_arena:
			return


## E: a terrifying roar. The hero runs away and can't attack for a moment.
func try_fear_roar() -> void:
	if not has_spell("fear_roar") or spell_cooldowns["fear_roar"] > 0.0 or not in_arena or is_dead:
		return
	spell_cooldowns["fear_roar"] = fear_roar_cooldown
	Effects.spawn_ring(_units_parent, global_position, fear_roar_range, Color(0.6, 0.2, 1.0, 0.35), 0.6)
	Effects.spawn_text(_units_parent, global_position + Vector3(0, 4.5, 0), "ROAAAR!", Color(0.8, 0.5, 1.0), 80)
	play_action_animation("roar", 0.3)
	Effects.play_sound(self, "roar", 0.0, 0.05)
	Effects.shake_camera(get_viewport(), 0.3, 0.5)
	for hero in get_tree().get_nodes_in_group("hero"):
		var h := hero as Hero
		if h and not h.is_dead and global_position.distance_to(h.global_position) <= fear_roar_range:
			h.fear(global_position, fear_roar_duration + bonus("fear_duration"))


# ---------------------------------------------------------------- Troops

func get_minion_cost(minion_type: String) -> float:
	var discount := (bonus("troop_cost") + bonus(minion_type + "_cost")) / 100.0
	return roundf(MinionData.INFO[minion_type]["cost"] * maxf(1.0 - discount, 0.3))


## How many units one pack of this type brings (3 imps + upgrades, 1 brute, ...).
func get_pack_size(minion_type: String) -> int:
	return MinionData.INFO[minion_type]["count"] + int(bonus(minion_type + "_count"))


## Summons troops next to the boss during the boss fight (keys 1-4), paid with mana.
func try_summon(minion_type: String) -> bool:
	if is_dead or not in_arena or not MinionData.INFO.has(minion_type):
		return false
	var cost := get_minion_cost(minion_type)
	if mana < cost:
		return false
	mana -= cost
	mana_changed.emit(mana, max_mana)
	# Troops appear between the boss and the mouse.
	var forward := (aim_point - global_position)
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.1 else Vector3.FORWARD
	spawn_troops(minion_type, global_position + forward * (body_radius + 1.2))
	return true


## Puts one "pack" of a troop type into the arena around "center"
## (3 imps, 1 brute, ...). Used both for summoning and by the wave manager.
## "count" = how many (-1 = one normal pack).
func spawn_troops(minion_type: String, center: Vector3, count: int = -1) -> Array[Minion]:
	var info: Dictionary = MinionData.INFO[minion_type]
	var scene: PackedScene = load(info["scene"])
	var spawned: Array[Minion] = []
	if count < 0:
		count = get_pack_size(minion_type)
	# Bigger packs spread out over a bigger circle.
	var spread := 0.8 + 0.35 * sqrt(float(count))
	for i in count:
		var minion: Minion = DemonPool.take(minion_type, scene)
		var offset := Vector3(randf_range(-spread, spread), 0.0, randf_range(-spread, spread))
		_units_parent.add_child(minion)
		minion.global_position = Arena.clamp_position(center + offset)
		minion.apply_boss_bonuses(self)
		if not minion.died.is_connected(_on_troop_died):
			minion.died.connect(_on_troop_died)
		Effects.spawn_ring(_units_parent, minion.global_position, 0.7, info["color"] * Color(1, 1, 1, 0.6), 0.4)
		# Pop into the world: starts tiny, overshoots a little, settles.
		minion.scale = Vector3(0.05, 0.05, 0.05)
		minion.create_tween().tween_property(minion, "scale", Vector3.ONE, 0.3).set_delay(randf() * 0.12) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		spawned.append(minion)
	Effects.spawn_puff(_units_parent, center, info["color"].darkened(0.6) * Color(1, 1, 1, 0.6), 8 + count, 1.0)
	Effects.spawn_sparks(_units_parent, center + Vector3(0, 0.4, 0), info["color"], 8 + count * 2, 5.0, 0.12)
	Effects.play_sound(self, "troop_spawn", -4.0, 0.15)
	return spawned


func _on_troop_died(unit: Unit) -> void:
	# Troops dying during the hordes make the boss angrier.
	add_rage(rage_per_troop_death + (rage_per_brute_death if unit.is_large else 0.0))
	if not in_arena:
		troop_soul.emit(unit.global_position, unit.is_large)
	# Soul Harvest upgrade: dying troops give mana.
	if bonus("mana_per_death") > 0.0:
		mana = minf(mana + bonus("mana_per_death"), max_mana)
		mana_changed.emit(mana, max_mana)


# ---------------------------------------------------------------- Damage

func take_damage(amount: float, source: String, is_poison: bool = false) -> void:
	# Duel test: inside the parry window the hero's blow is PARRIED.
	if source == "hero" and not is_poison and _parry_left > 0.0 and is_targetable():
		var hero := get_tree().get_first_node_in_group("hero") as Hero
		if hero and hero.hit_is_ranged:
			# Arrows and light can't be parried: your dash just dodges them.
			Effects.spawn_text(_units_parent, global_position + Vector3(0, 4.5, 0), "DODGED", Color(0.6, 0.85, 1.0), 52)
			return
		if hero and hero.can_be_parried():
			_on_parry(hero)
			return
	super(amount, source, is_poison)
	# The hero's sword on the boss: a small jolt, so his hits feel dangerous.
	if source == "hero" and not is_poison and is_targetable():
		Effects.add_trauma(get_viewport(), clampf(amount / max_health * 6.0, 0.1, 0.2))
		var hitter := get_tree().get_first_node_in_group("hero") as Node3D
		if hitter:
			Effects.kick_camera(get_viewport(), global_position - hitter.global_position, 0.1)
	# Second Wind upgrade: once per round, heal when health gets low.
	if not is_dead and not _second_wind_used and bonus("second_wind") > 0.0 and health < max_health * 0.25:
		_second_wind_used = true
		heal(max_health * bonus("second_wind") / 100.0)
		Effects.spawn_text(_units_parent, global_position + Vector3(0, 4.5, 0), "SECOND WIND", Color(0.4, 1, 0.5), 72)


# ---------------------------------------------------------------- Helpers

## Finds the point on the ground (y = 0) that is under the mouse cursor.
func get_mouse_ground_point() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return aim_point
	var mouse := get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(mouse)
	var dir := camera.project_ray_normal(mouse)
	var hit = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
	if hit == null:
		return aim_point
	return hit


func _on_death() -> void:
	# The boss falls over instead of shrinking away.
	collision_layer = 0
	var tween := create_tween()
	tween.tween_property(self, "rotation:x", -PI / 2.0, 0.6)
