class_name Boss
extends Unit
## The player: a big, slow demon. He lands in the arena at the start of every
## round and fights the WHOLE round, inside the horde:
## - WASD moves, the mouse aims, Space = Demon Dash (dodge through the hero's strikes).
## - Left click = REAP: heavy attack in front of the boss. It uses up the MARKS your
##   demons put on the hero for bonus damage (an EXECUTION at 6+ marks). See _reap().
## - Right click = Hellfire Breath. Q / E = spells, once unlocked by upgrades.
## - Keys 1-4 = demon orders, Shift = Shift Gates (horde_control.gd).
##
## All the numbers below are the BASE values (distances in meters). Upgrades add
## percent bonuses on top (see upgrade_list.gd). Use bonus("stat") / mult("stat") to read them.

signal mana_changed(current: float, maximum: float)
signal slam_started(center: Vector2, radius: float)
signal landed
## Sent when the rage meter changes (0 - 100).
signal rage_changed(current: float)
## A Reap hit the hero: how many marks it used, and if it was an Execution.
signal reaped(marks: float, execution: bool)
## Duel test: the boss starts an attack ("reap" or "heavy"), so the hero can react.
signal attack_started(kind: String, windup: float)

@export_group("Movement")
@export var move_speed: float = 4.0
@export_group("Ground slam")
@export var slam_damage: float = 90.0
@export var slam_radius: float = 3.3
@export var slam_reach: float = 2.2
@export var slam_cooldown: float = 1.6
@export var slam_windup: float = 0.35
@export_group("Jump in")
@export var landing_damage: float = 120.0
@export var landing_radius: float = 4.0
@export_group("Mana")
@export var max_mana: float = 150.0
@export_group("Reap (marks)")
## Extra Reap damage for every mark on the hero (0.3 = +30 % of the Reap per mark).
@export var reap_bonus_per_mark: float = 0.3
## An EXECUTION (Reap with Hero.EXECUTE_AT marks or more) multiplies the mark bonus by this.
@export var execution_mult: float = 1.5
## Rage and blood for every Execution.
@export var execution_rage: float = 18.0
@export var execution_blood: float = 3.0
@export var mana_regen: float = 4.0  # mana per second, only in the boss fight

@export_group("Rage")
## The rage meter (0 - 100) fills while the hordes fight, and makes the boss
## stronger when he jumps in. It fills from:
## Rage for every 1 % of the hero's health the troops take away.
@export var rage_per_hero_damage_percent: float = 1.0
## Rage for every troop that dies (they die for you...).
@export var rage_per_troop_death: float = 0.3
## Rage for every brute that dies (on top of rage_per_troop_death).
@export var rage_per_brute_death: float = 3.0
## Rage per second while the hero is surrounded (surround_count troops close to him).
@export var rage_surrounded_per_second: float = 3.0
@export var surround_count: int = 6
## With FULL rage: the landing does this much extra damage (1.0 = double).
@export var rage_landing_bonus: float = 1.0
## With FULL rage: the boss is enraged this many seconds after landing.
@export var enrage_max_seconds: float = 12.0
## While enraged (at full rage): slam damage bonus (0.5 = +50 %).
@export var enrage_slam_bonus: float = 0.5
## While enraged (at full rage): slam cooldown is this much shorter (0.3 = 30 % faster).
@export var enrage_cooldown_cut: float = 0.3
## While enraged (at full rage): move speed bonus.
@export var enrage_speed_bonus: float = 0.2

@export_group("Rally")
## When the boss lands, the troops that are still alive fight harder:
@export var rally_damage_bonus: float = 0.25
@export var rally_speed_bonus: float = 0.15
@export_group("Spells")
@export var fire_rain_damage_per_second: float = 30.0
@export var fire_rain_radius: float = 2.8
@export var fire_rain_duration: float = 3.0
@export var fire_rain_cooldown: float = 12.0
@export var fear_roar_range: float = 9.0
@export var fear_roar_duration: float = 2.0
@export var fear_roar_cooldown: float = 15.0
@export_group("Demon Dash (Space)")
@export var dash_distance: float = 6.0
@export var dash_damage: float = 60.0
@export var dash_cooldown: float = 4.0
@export_group("Hellfire Breath (right click)")
## Damage per second to the hero inside the cone, and to... nobody else (demons are fireproof).
@export var breath_damage_per_second: float = 70.0
@export var breath_range: float = 6.0
@export var breath_half_angle: float = 30.0
@export var breath_duration: float = 1.5
@export var breath_cooldown: float = 8.0

var upgrade_levels: Dictionary = {}
var bonuses: Dictionary = {}
## Cards picked per family (tag), and the synergies unlocked (see synergy_list.gd).
var tag_counts: Dictionary = {}
## The round being played (cards for newer demons only show up once they have appeared).
var current_round: int = 1
var synergies: Array = []
var base_max_health: float = 0.0
var mana: float = 0.0
var in_arena: bool = false
## Where the mouse points (pixels).
var aim_point: Vector2 = Vector2.ZERO
var controlled_by_ai: bool = false
var ai_move_input: Vector2 = Vector2.ZERO
## True during the horde: the boss walks on the sideline and gives orders (horde_control.gd).
var on_sideline: bool = false
## BLOOD: the money of this run (round_extras.gd). Dying demons give it.
var blood: float = 0.0

var spell_cooldowns: Dictionary = {"fire_rain": 0.0, "fear_roar": 0.0, "dash": 0.0, "breath": 0.0, "heavy": 0.0, "beam": 0.0, "lava": 0.0, "spikes": 0.0,
	"fire_thrust": 0.0, "horn_charge": 0.0, "earthquake": 0.0, "wing_beat": 0.0}
## The rage meter, 0 - 100 (see the "Rage" group above).
var rage: float = 0.0
## Seconds of enrage left, and how strong it is (0 - 1, from the rage at landing).
var enrage_left: float = 0.0
var enrage_power: float = 0.0
var _enrage_spark_timer: float = 0.0
var _slam_cooldown_left: float = 0.0
var _stun_left: float = 0.0
var _is_slamming: bool = false
var _second_wind_used: bool = false

@onready var _units_parent: Node = get_parent()


func _ready() -> void:
	super()
	add_to_group("boss")
	_add_input_actions()
	damage_number_color = Color(1, 0.6, 0.2)
	base_max_health = max_health
	mana = max_mana
	leave_arena()


# ---------------------------------------------------------------- Upgrades (same as boss.gd)

func bonus(stat: String) -> float:
	return bonuses.get(stat, 0.0)


func mult(stat: String) -> float:
	return 1.0 + bonus(stat) / 100.0


func upgrade_level(upgrade_id: String) -> int:
	return upgrade_levels.get(upgrade_id, 0)


func has_spell(spell: String) -> bool:
	return bonus("spell_" + spell) > 0.0


func add_upgrade(upgrade: Dictionary) -> void:
	upgrade_levels[upgrade["id"]] = upgrade_level(upgrade["id"]) + 1
	var stats := String(upgrade["stat"]).split(",")
	var values: Array = upgrade.get("values", [])
	var added := {}
	for i in stats.size():
		added[stats[i].strip_edges()] = float(values[i]) if i < values.size() else float(upgrade["value"])
	add_stats(added)


## Adds bonuses (stat -> value) and updates the max health.
func add_stats(stats: Dictionary) -> void:
	for stat in stats:
		bonuses[stat] = bonus(stat) + float(stats[stat])
	var new_max := base_max_health * maxf(mult("boss_health"), 0.3)
	var gained := new_max - max_health
	max_health = new_max
	if gained > 0.0:
		heal(gained)
	else:
		health = minf(health, max_health)
		health_changed.emit(health, max_health)


## How many cards of a family (tag) the boss has picked (pacts count double).
func tag_count(tag: String) -> int:
	return tag_counts.get(tag, 0)


func has_pact() -> bool:
	for id in upgrade_levels:
		if String(id).begins_with("pact_"):
			return true
	return false

# Effective values (base value + upgrades + enrage).
func get_slam_damage() -> float: return slam_damage * maxf(mult("slam_damage"), 0.2) * (1.0 + enrage_slam_bonus * enrage_factor())
func get_slam_radius() -> float: return slam_radius * mult("slam_radius")
func get_slam_cooldown() -> float: return slam_cooldown * maxf(1.0 - bonus("slam_cooldown") / 100.0, 0.3) * (1.0 - enrage_cooldown_cut * enrage_factor())
func get_move_speed() -> float: return move_speed * mult("boss_speed") * (1.0 + enrage_speed_bonus * enrage_factor())


# ---------------------------------------------------------------- Rage

## How enraged the boss is right now: 0 = not at all, 1 = full rage.
func enrage_factor() -> float:
	return enrage_power if enrage_left > 0.0 else 0.0


## Adds rage. The meter fills from the demons' work, Executions and scars.
## When it is FULL the boss becomes ENRAGED by himself (harder, faster Reaps).
func add_rage(amount: float) -> void:
	if amount <= 0.0 or enrage_left > 0.0 or is_dead:
		return
	rage = clampf(rage + amount, 0.0, 100.0)
	rage_changed.emit(rage)
	if rage >= 100.0 and in_arena:
		enrage_power = 1.0
		enrage_left = DUEL_ENRAGE_TIME if Features.duel_test_mode else enrage_max_seconds
		Sfx.play(self, "roar", 2.0)
		Effects.spawn_text(_units_parent, global_position + Vector2(0, -5.0 * Arena.PX), "ENRAGED!", Color(1, 0.15, 0.1), 74)
		Effects.spawn_ring(_units_parent, global_position, 4.0, Color(1, 0.1, 0.05, 0.55), 0.5)
		Effects.shake_camera(get_viewport(), 0.3, 0.35)


func _update_enrage(delta: float) -> void:
	if enrage_left <= 0.0:
		return
	enrage_left = maxf(enrage_left - delta, 0.0)
	# The meter drains while the enrage lasts.
	rage = 100.0 * enrage_power * enrage_left / maxf((DUEL_ENRAGE_TIME if Features.duel_test_mode else enrage_max_seconds) * enrage_power, 0.01)
	rage_changed.emit(rage)
	_enrage_spark_timer -= delta
	if _enrage_spark_timer <= 0.0:
		_enrage_spark_timer = 0.25
		Effects.spawn_sparks(_units_parent, global_position + Vector2(0, -2.0 * Arena.PX), Color(1, 0.15, 0.05), 6, 3.0, 0.12)
	if enrage_left <= 0.0:
		rage = 0.0
		rage_changed.emit(rage)
		Effects.spawn_text(_units_parent, global_position + Vector2(0, -4.0 * Arena.PX), "rage fades", Color(0.8, 0.5, 0.4), 40)


# ---------------------------------------------------------------- Every frame

func _physics_process(delta: float) -> void:
	if is_dead or not in_arena:
		return
	update_status_effects(delta)
	_update_enrage(delta)
	if mana < max_mana:
		mana = minf(mana + mana_regen * mult("mana_regen") * delta, max_mana)
		mana_changed.emit(mana, max_mana)
	_slam_cooldown_left = maxf(_slam_cooldown_left - delta, 0.0)
	for spell in spell_cooldowns:
		spell_cooldowns[spell] = maxf(spell_cooldowns[spell] - delta, 0.0)

	if _stun_left > 0.0:
		_stun_left -= delta
		velocity = Vector2.ZERO
		return

	if not controlled_by_ai:
		aim_point = get_mouse_ground_point()
	if Features.duel_test_mode:
		_duel_update(delta)
	else:
		face_towards(aim_point)

	var input := ai_move_input
	if not controlled_by_ai:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var speed := get_move_speed()
	if _is_slamming:
		speed *= 0.3
	if Features.duel_test_mode:
		speed *= _duel_speed_mult()
		_update_input_buffer(delta)
	# Smooth start and stop (accel / friction), in both modes.
	velocity = smooth_move(input * speed * Arena.PX, delta)
	move_and_slide()
	global_position = Arena.clamp_position(global_position, body_radius)


func _unhandled_input(event: InputEvent) -> void:
	if is_dead or controlled_by_ai or not in_arena:
		return
	if Features.duel_test_mode:
		# Hunt duel: left click combo, right click Ground Slam, Q / E / R War Arsenal slots, Space dash.
		# Left click buffers itself (combo). The rest goes through the input buffer.
		if event.is_action_pressed("attack"):
			try_slam()
		elif event.is_action_pressed("boss_dash"):
			_press("dash")
		elif event.is_action_pressed("boss_breath"):
			_press("slam")
		elif event.is_action_pressed("spell_1"):
			_press("slot0")
		elif event.is_action_pressed("spell_2"):
			_press("slot1")
		elif event.is_action_pressed("boss_spikes"):
			_press("slot2")
		return
	if event.is_action_pressed("attack"):
		try_slam()
	elif event.is_action_pressed("spell_1"):
		try_fire_rain()
	elif event.is_action_pressed("boss_dash"):
		try_dash()
	elif event.is_action_pressed("boss_breath"):
		try_breath()
	elif event.is_action_pressed("spell_2"):
		try_fear_roar()
	# Keys 1-4 are demon ORDERS now (horde_control.gd). try_summon() is kept for upgrades and tests.


# ---------------------------------------------------------------- Entering / leaving

func leave_arena() -> void:
	if Features.duel_test_mode and is_inside_tree():
		if _beam_left > 0.0:
			_end_beam()
		_recovery = 0.0
		clear_lava()
	on_sideline = false
	in_arena = false
	visible = false
	collision_layer = 0
	velocity = Vector2.ZERO
	_second_wind_used = false
	rage = 0.0
	enrage_left = 0.0
	enrage_power = 0.0
	rage_changed.emit(rage)
	for spell in spell_cooldowns:
		spell_cooldowns[spell] = 0.0


## The boss drops from the sky and lands at "target" (pixels) with a big slam.
func jump_in(target: Vector2) -> void:
	on_sideline = false
	target = Arena.clamp_position(target, body_radius)
	global_position = target
	aim_point = target + Vector2(0, -Arena.PX)
	visible = true
	Effects.spawn_ring(_units_parent, target, landing_radius, Color(1, 0.2, 0.05, 0.35), 0.7)
	if model:
		model.position = Vector2(0, -16.0 * Arena.PX)
		var tween := model.create_tween()
		tween.tween_property(model, "position", Vector2.ZERO, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(0.7, false).timeout
	in_arena = true
	collision_layer = 2
	collision_mask = 4
	_slam_cooldown_left = 0.5
	Effects.spawn_ring(_units_parent, target, landing_radius, Color(1, 0.45, 0.1, 0.5), 0.5)
	Effects.spawn_text(_units_parent, target + Vector2(0, -3.5 * Arena.PX), "THE BOSS ARRIVES", Color(1, 0.4, 0.2), 80)
	Effects.shake_camera(get_viewport(), 0.5, 0.6)
	Effects.spawn_sparks(_units_parent, target, Color(1.0, 0.4, 0.1), 70, 10.0, 0.18)
	Effects.slow_motion(get_tree(), 0.3, 0.45)
	Effects.zoom_punch(get_viewport(), 0.18, 0.6)
	if model:
		model.scale = Vector2(1.25, 0.7)
		model.create_tween().tween_property(model, "scale", Vector2.ONE, 0.3)
	# Rage: a harder landing, then the boss is enraged for a while.
	var power := rage / 100.0
	_damage_heroes_in_circle(target, landing_radius * (1.0 + 0.25 * power),
		landing_damage * mult("landing_damage") * (1.0 + rage_landing_bonus * power))
	if power > 0.05:
		enrage_power = power
		enrage_left = enrage_max_seconds * power
		Effects.spawn_text(_units_parent, target + Vector2(0, -5.0 * Arena.PX), "ENRAGED! (%d%%)" % roundi(rage), Color(1, 0.15, 0.1), 70)
	landed.emit()


# ---------------------------------------------------------------- Ground slam

func can_slam() -> bool:
	return _slam_cooldown_left <= 0.0 and not _is_slamming and _stun_left <= 0.0 and not is_dead and in_arena


func get_slam_cooldown_ratio() -> float:
	if Features.duel_test_mode:
		return _slam_cooldown_left / CLEAVE_COOLDOWN
	return _slam_cooldown_left / get_slam_cooldown()


func get_slam_center() -> Vector2:
	return global_position + facing * slam_reach * Arena.PX


func try_slam() -> void:
	if Features.duel_test_mode:
		_cleave()
		return
	if not can_slam():
		return
	_is_slamming = true
	_slam_cooldown_left = get_slam_cooldown()
	var radius := get_slam_radius()
	var center := get_slam_center()
	slam_started.emit(center, radius)
	Effects.spawn_ring(_units_parent, center, radius, Color(1, 0.3, 0.1, 0.25), slam_windup)
	play_attack_animation(slam_windup)
	await get_tree().create_timer(slam_windup, false).timeout
	_is_slamming = false
	if is_dead:
		return
	center = get_slam_center()
	Effects.spawn_ring(_units_parent, center, radius, Color(1, 0.5, 0.1, 0.8), 0.35)
	Effects.shake_camera(get_viewport(), 0.18, 0.2)
	Effects.spawn_sparks(_units_parent, center, Color(1.0, 0.5, 0.15), 28, 7.0, 0.14)
	var damage := get_slam_damage()
	var hits := _reap(center, radius, damage)
	if hits > 0:
		# Hit-stop is kept for heavy impacts and Executions (_execution_juice), not every Reap.
		if bonus("slam_lifesteal") > 0.0:
			heal(damage * hits * bonus("slam_lifesteal") / 100.0)
	# Aftershock synergy: a second, bigger ring hits a moment later.
	if bonus("slam_aftershock") > 0.0:
		await get_tree().create_timer(0.35, false).timeout
		if is_dead or not in_arena:
			return
		Effects.spawn_ring(_units_parent, center, radius * 1.3, Color(1, 0.7, 0.2, 0.7), 0.35)
		Effects.spawn_sparks(_units_parent, center, Color(1.0, 0.7, 0.2), 20, 9.0, 0.14)
		_damage_heroes_in_circle(center, radius * 1.3, damage * bonus("slam_aftershock") / 100.0)


## "center" in pixels, "radius" in meters.
func _damage_heroes_in_circle(center: Vector2, radius: float, amount: float) -> int:
	var hits := 0
	for hero in get_tree().get_nodes_in_group("hero"):
		var unit := hero as Unit
		if unit.is_dead:
			continue
		if Arena.meters(unit.global_position, center) <= radius + unit.body_radius:
			var dealt := amount
			if unit.health < unit.max_health * 0.5:
				dealt *= mult("execute_bonus")
			unit.take_damage(dealt, "boss")
			var away := unit.global_position - center
			unit.apply_knockback(away.normalized() * 10.0 if away.length() > 5.0 else Vector2.DOWN * 10.0)
			hits += 1
	return hits


func stun(duration: float) -> void:
	_stun_left = maxf(_stun_left, duration)
	Effects.spawn_text(_units_parent, global_position + Vector2(0, -3.5 * Arena.PX), "STUNNED", Color(1, 1, 0.4))


# ---------------------------------------------------------------- Spells

func get_spell_cooldown_ratio(spell: String) -> float:
	var total := fire_rain_cooldown if spell == "fire_rain" else fear_roar_cooldown
	return spell_cooldowns[spell] / total


func try_fire_rain() -> void:
	if not has_spell("fire_rain") or spell_cooldowns["fire_rain"] > 0.0 or not in_arena or is_dead:
		return
	spell_cooldowns["fire_rain"] = fire_rain_cooldown * _spell_cooldown_mult()
	var rain_radius := fire_rain_radius * mult("fire_rain_radius")
	var center := aim_point
	var dps := fire_rain_damage_per_second * mult("fire_rain_power")
	Effects.spawn_text(_units_parent, global_position + Vector2(0, -4.0 * Arena.PX), "FIRE RAIN", Color(1, 0.5, 0.1), 64)
	var ticks := int(fire_rain_duration / 0.25)
	for i in ticks:
		Effects.spawn_ring(_units_parent, center, rain_radius, Color(1, 0.3, 0.05, 0.18), 0.25)
		for k in 2:
			var offset := Vector2.from_angle(randf() * TAU) * randf() * rain_radius * Arena.PX
			Effects.spawn_fireball(_units_parent, center + offset)
		for hero in get_tree().get_nodes_in_group("hero"):
			var unit := hero as Unit
			if not unit.is_dead and Arena.meters(unit.global_position, center) <= rain_radius + unit.body_radius:
				unit.take_damage(dps * 0.25, "boss")
		await get_tree().create_timer(0.25, false).timeout
		if is_dead or not in_arena:
			return


func try_fear_roar() -> void:
	if not has_spell("fear_roar") or spell_cooldowns["fear_roar"] > 0.0 or not in_arena or is_dead:
		return
	spell_cooldowns["fear_roar"] = fear_roar_cooldown * _spell_cooldown_mult()
	Effects.spawn_ring(_units_parent, global_position, fear_roar_range, Color(0.6, 0.2, 1.0, 0.35), 0.6)
	Effects.spawn_text(_units_parent, global_position + Vector2(0, -4.0 * Arena.PX), "ROAAAR!", Color(0.8, 0.5, 1.0), 80)
	Effects.shake_camera(get_viewport(), 0.3, 0.5)
	for hero in get_tree().get_nodes_in_group("hero"):
		var h := hero as Hero
		if h and not h.is_dead and Arena.meters(global_position, h.global_position) <= fear_roar_range:
			h.fear(global_position, fear_roar_duration + bonus("fear_duration"))
			if bonus("fear_damage") > 0.0:
				h.take_damage(bonus("fear_damage"), "boss")


# ---------------------------------------------------------------- Troops

func get_minion_cost(minion_type: String) -> float:
	var discount := (bonus("troop_cost") + bonus(minion_type + "_cost")) / 100.0
	return roundf(MinionData.INFO[minion_type]["cost"] * maxf(1.0 - discount, 0.3))


func get_pack_size(minion_type: String) -> int:
	return MinionData.INFO[minion_type]["count"] + int(bonus(minion_type + "_count"))


func try_summon(minion_type: String) -> bool:
	if is_dead or not in_arena or not MinionData.INFO.has(minion_type):
		return false
	var cost := get_minion_cost(minion_type)
	if mana < cost:
		return false
	mana -= cost
	mana_changed.emit(mana, max_mana)
	var forward := aim_point - global_position
	forward = forward.normalized() if forward.length() > 5.0 else Vector2.UP
	spawn_troops(minion_type, global_position + forward * (body_radius + 1.2) * Arena.PX)
	return true


## Puts one "pack" of a troop type into the arena around "center" (pixels)
## (6 imps, 1 brute, ...). Used both for summoning and by the wave manager.
func spawn_troops(minion_type: String, center: Vector2) -> Array:
	var info: Dictionary = MinionData.INFO[minion_type]
	var scene: PackedScene = load(info["scene"])
	var spawned: Array = []
	var count := get_pack_size(minion_type)
	var spread := (0.8 + 0.35 * sqrt(float(count))) * Arena.PX
	for i in count:
		var minion: Minion = _take_from_pool(minion_type, scene)
		var offset := Vector2(randf_range(-spread, spread), randf_range(-spread, spread))
		if minion.get_parent() == null:
			_units_parent.add_child(minion)
		minion.global_position = Arena.clamp_position(center + offset)
		minion.apply_boss_bonuses(self)
		if not minion.died.is_connected(_on_troop_died):
			minion.died.connect(_on_troop_died)
		Effects.spawn_ring(_units_parent, minion.global_position, 0.7, info["color"] * Color(1, 1, 1, 0.6), 0.4)
		spawned.append(minion)
	return spawned


func _on_troop_died(unit: Unit) -> void:
	# Troops dying during the hordes make the boss angrier.
	add_rage(rage_per_troop_death + (rage_per_brute_death if unit.is_large else 0.0))
	blood += (RoundExtras.BLOOD_PER_BIG_DEATH if unit.is_large else RoundExtras.BLOOD_PER_DEATH) * maxf(mult("blood_gain"), 0.0)
	# Soul Harvest upgrade: dying troops give mana.
	if bonus("mana_per_death") > 0.0:
		mana = minf(mana + bonus("mana_per_death"), max_mana)
		mana_changed.emit(mana, max_mana)


func take_damage(amount: float, source: String, is_poison: bool = false) -> void:
	super(amount, source, is_poison)
	if Features.duel_test_mode and source == "hero" and amount > 0.0:
		Sfx.play(self, "bolt_hit", -3.0, 0.8)
	if not is_dead and not _second_wind_used and bonus("second_wind") > 0.0 and health < max_health * 0.25:
		_second_wind_used = true
		heal(max_health * bonus("second_wind") / 100.0)
		Effects.spawn_text(_units_parent, global_position + Vector2(0, -4.0 * Arena.PX), "SECOND WIND", Color(0.4, 1, 0.5), 72)


## The point under the mouse, in world pixels.
func get_mouse_ground_point() -> Vector2:
	return get_global_mouse_position()


func _on_death() -> void:
	collision_layer = 0
	if model:
		model.create_tween().tween_property(model, "rotation", -PI / 2.0, 0.6)


func _spell_cooldown_mult() -> float:
	return maxf(1.0 - bonus("spell_cooldown") / 100.0, 0.3)


## Iron Will synergy (and pact drawbacks never make the boss take MORE damage).
func _modify_incoming_damage(amount: float, _source: String, _is_poison: bool) -> float:
	return amount * maxf(1.0 - bonus("boss_armor") / 100.0, 0.3)


## Puts ONE troop into the arena at "pos" (pixels). Used when an imp rises again.
func spawn_one(minion_type: String, pos: Vector2) -> Minion:
	var minion: Minion = _take_from_pool(minion_type, load(MinionData.INFO[minion_type]["scene"]))
	if minion.get_parent() == null:
		_units_parent.add_child(minion)
	minion.global_position = Arena.clamp_position(pos)
	minion.apply_boss_bonuses(self)
	if not minion.died.is_connected(_on_troop_died):
		minion.died.connect(_on_troop_died)
	if in_arena:
		minion.rally(rally_damage_bonus * mult("rally_bonus"), rally_speed_bonus)
	return minion


# ---------------------------------------------------------------- More boss attacks

## Space = Demon Dash, right click = Hellfire Breath. Added here so project.godot needs no change.
static func _add_input_actions() -> void:
	if not InputMap.has_action("boss_spikes"):
		InputMap.add_action("boss_spikes")
		var r := InputEventKey.new()
		r.physical_keycode = KEY_R
		InputMap.action_add_event("boss_spikes", r)
	if not InputMap.has_action("boss_dash"):
		InputMap.add_action("boss_dash")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_SPACE
		InputMap.action_add_event("boss_dash", key)
	if not InputMap.has_action("boss_breath"):
		InputMap.add_action("boss_breath")
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_RIGHT
		InputMap.action_add_event("boss_breath", mouse)


# ---------------------------------------------------------------- Input buffer (duel)

var _buffered_action: String = ""
var _buffer_left: float = 0.0


## Tries an action now; if it can't happen yet, remembers it for input_buffer_time.
func _press(action: String) -> void:
	if _do_action(action):
		_buffered_action = ""
	else:
		_buffered_action = action
		_buffer_left = input_buffer_time


func _update_input_buffer(delta: float) -> void:
	if _buffered_action == "":
		return
	_buffer_left -= delta
	if _buffer_left <= 0.0:
		_buffered_action = ""
	elif _stun_left <= 0.0 and _do_action(_buffered_action):
		_buffered_action = ""


## Runs one action. True if it really started (its cooldown began).
func _do_action(action: String) -> bool:
	var key := ""
	match action:
		"dash": key = "dash"
		"slam": key = "heavy"
		"slot0", "slot1", "slot2":
			var i := int(action.right(1))
			if i >= attack_slots.size():
				return true  # Empty slot: nothing to wait for.
			key = String(attack_slots[i])
	var before: float = spell_cooldowns.get(key, 0.0)
	match action:
		"dash": try_dash()
		"slam": try_ground_slam()
		_: use_slot(int(action.right(1)))
	return float(spell_cooldowns.get(key, 0.0)) > before


## DEMON DASH: a fast rush towards the mouse. Hits the hero on the way.
func try_dash() -> void:
	if spell_cooldowns["dash"] > 0.0 or not in_arena or is_dead or _stun_left > 0.0:
		return
	if Features.duel_test_mode and _dashing:
		return
	if Features.duel_test_mode and cancel_attack():
		Effects.spawn_text(_units_parent, global_position + Vector2(0, -4.0 * Arena.PX), "CANCEL", Color(0.85, 0.85, 0.9), 34)
	spell_cooldowns["dash"] = dash_cooldown * (0.75 if Features.duel_test_mode else 1.0)
	if Features.duel_test_mode:
		attack_started.emit("dash", 0.0)
		Sfx.play(self, "whoosh_big", -2.0, 1.2)
	var dir := (aim_point - global_position).normalized()
	if dir == Vector2.ZERO:
		dir = facing
	var start := global_position
	var goal := Arena.clamp_position(start + dir * dash_distance * Arena.PX, body_radius)
	var hit := false
	var steps := 8
	_dashing = true
	for i in steps:
		# Ease-out: fast off the mark, then it settles (no linear snap at the end).
		var t := float(i + 1) / steps
		global_position = start.lerp(goal, 1.0 - pow(1.0 - t, 2.2))
		Effects.spawn_ring(_units_parent, global_position, 1.0, Color(1, 0.25, 0.05, 0.35), 0.25)
		if Features.duel_test_mode and i % 2 == 0:
			Effects.spawn_decal(_units_parent, global_position, 0.6, Color(0.9, 0.3, 0.05, 0.45), 1.5)
			Effects.spawn_sparks(_units_parent, global_position, Color(1, 0.5, 0.1), 5, 3.0, 0.12)
		if not hit:
			for hero in get_tree().get_nodes_in_group("hero"):
				var unit := hero as Unit
				if not unit.is_dead and edge_distance_to(unit) < 0.6:
					hit = true
					if Features.duel_test_mode and unit is Hero:
						var dealt := (unit as Hero).duel_hit("dash", dash_damage * mult("slam_damage"), {}, false)
						if dealt > 0.0:
							(unit as Hero).add_mark("boss", 1.0)
					else:
						unit.take_damage(dash_damage * mult("slam_damage"), "boss")
					unit.apply_knockback(dir * 14.0)
					Effects.spawn_sparks(_units_parent, unit.global_position, Color(1, 0.4, 0.1), 24, 7.0, 0.14)
		await get_tree().physics_frame
		if is_dead:
			_dashing = false
			return
	_dashing = false
	# Carry some momentum out of the dash, so he glides to a stop (friction) instead of halting.
	_move_vel = dir * get_move_speed() * Arena.PX * 0.8
	_move_frame = Engine.get_physics_frames()
	Effects.shake_camera(get_viewport(), 0.15, 0.15)


## HELLFIRE BREATH: a cone of fire in front of the boss for a moment.
func try_breath() -> void:
	if spell_cooldowns["breath"] > 0.0 or not in_arena or is_dead or _stun_left > 0.0:
		return
	spell_cooldowns["breath"] = breath_cooldown
	Effects.spawn_text(_units_parent, global_position + Vector2(0, -4.0 * Arena.PX), "HELLFIRE!", Color(1, 0.45, 0.1), 60)
	var ticks := int(breath_duration / 0.1)
	var max_cos := cos(deg_to_rad(breath_half_angle))
	for i in ticks:
		if is_dead or not in_arena:
			return
		for k in 3:
			var a := facing.angle() + deg_to_rad(randf_range(-breath_half_angle, breath_half_angle))
			var d := randf_range(1.0, breath_range)
			Effects.spawn_sparks(_units_parent, global_position + Vector2.from_angle(a) * d * Arena.PX, Color(1, randf_range(0.3, 0.7), 0.05), 4, 2.0, 0.18)
		for hero in get_tree().get_nodes_in_group("hero"):
			var unit := hero as Unit
			var to_hero := unit.global_position - global_position
			if unit.is_dead or to_hero.length() / Arena.PX > breath_range + unit.body_radius:
				continue
			if to_hero.length() > 5.0 and facing.dot(to_hero.normalized()) < max_cos:
				continue
			unit.take_damage(breath_damage_per_second * 0.1 * mult("slam_damage"), "boss")
		await get_tree().create_timer(0.1, false).timeout


# ---------------------------------------------------------------- Demon pool (reuse)
## Dead demons waiting to be reused, by type: { "imp": [Minion, ...], ... }
var _pool: Dictionary = {}
## How many demon nodes were ever made, and how many spawns reused an old one.
var pool_made: int = 0
var pool_reused: int = 0


func _take_from_pool(minion_type: String, scene: PackedScene) -> Minion:
	var waiting: Array = _pool.get(minion_type, [])
	while not waiting.is_empty():
		var old = waiting.pop_back()
		if is_instance_valid(old):
			old.reset_for_reuse()
			pool_reused += 1
			return old
	var minion: Minion = scene.instantiate()
	minion.pool_owner = self
	pool_made += 1
	return minion


## A demon finished dying: hide it and keep it for the next spawn.
func return_to_pool(minion: Minion) -> void:
	if minion.is_in_group("minions"):
		minion.remove_from_group("minions")
	minion.visible = false
	minion.process_mode = Node.PROCESS_MODE_DISABLED
	minion.global_position = Vector2(-99999, -99999)
	if not _pool.has(minion.minion_type):
		_pool[minion.minion_type] = []
	if not _pool[minion.minion_type].has(minion):
		_pool[minion.minion_type].append(minion)


## The horde starts: the boss stands on the sideline at "pos" (pixels). The hero can't hit him there.
func enter_sideline(pos: Vector2) -> void:
	on_sideline = true
	visible = true
	collision_layer = 0
	global_position = pos
	if model:
		model.position = Vector2.ZERO
		model.rotation = 0.0


# ---------------------------------------------------------------- Reap (the new core attack)
## THE REAP: the boss's heavy attack (left click). It hits like the old slam, and it
## USES UP the marks your demons put on the hero for bonus damage. With
## Hero.EXECUTE_AT marks or more it is an EXECUTION: big hit-stop, bonus blood and rage.
## Returns how many heroes it hit.
func _reap(center: Vector2, radius: float, damage: float) -> int:
	var hits := 0
	for node in get_tree().get_nodes_in_group("hero"):
		var unit := node as Unit
		if unit.is_dead or Arena.meters(unit.global_position, center) > radius + unit.body_radius:
			continue
		hits += 1
		var dealt := damage
		if unit.health < unit.max_health * 0.5:
			dealt *= mult("execute_bonus")
		var hero := unit as Hero
		if hero == null:
			unit.take_damage(dealt, "boss")
			continue
		var marks := hero.consume_marks()
		var count: float = marks["count"]
		var execution := count >= Hero.EXECUTE_AT
		var bonus_total := dealt * reap_bonus_per_mark * count * (execution_mult if execution else 1.0)
		var by_source := {}
		for source in marks["by_source"]:
			by_source[source] = bonus_total * float(marks["by_source"][source]) / maxf(count, 0.001)
		var total := hero.take_reap(dealt, by_source, execution)
		if total > 0.0:
			var away := hero.global_position - center
			hero.apply_knockback(away.normalized() * (14.0 if execution else 8.0) if away.length() > 5.0 else Vector2.DOWN * 8.0)
		reaped.emit(count, execution and total > 0.0)
		if execution and total > 0.0:
			_execution_juice(hero)
		elif count >= 1.0 and total > 0.0:
			Effects.spawn_text(_units_parent, hero.global_position + Vector2(0, -3.2 * Arena.PX), "REAP x%d" % floori(count), Color(0.9, 0.3, 0.3), 40)
	return hits


func _execution_juice(hero: Hero) -> void:
	Sfx.play(self, "execution", 3.0)
	blood += execution_blood
	add_rage(execution_rage)
	Effects.hit_stop(get_tree(), 0.14)
	Effects.slow_motion(get_tree(), 0.35, 0.25)
	Effects.zoom_punch(get_viewport(), 0.12, 0.35)
	Effects.shake_camera(get_viewport(), 0.35, 0.3)
	Effects.spawn_ring(_units_parent, hero.global_position, 2.6, Color(1, 0.78, 0.25, 0.85), 0.45)
	Effects.spawn_sparks(_units_parent, hero.global_position, Color(1.0, 0.75, 0.25), 46, 9.0, 0.16)
	Effects.spawn_text(_units_parent, hero.global_position + Vector2(0, -3.6 * Arena.PX), "EXECUTION", Color(1.0, 0.8, 0.3), 78)


var _dashing: bool = false


## True while the Demon Dash is moving (the hero's heavy strike misses a dashing boss).
func is_dashing() -> bool:
	return _dashing


# ================================================================ HUNT DUEL
# (Features.duel_test_mode) The boss is BIG and HEAVY: he turns slowly, every attack
# is aimed and telegraphed, and after it he is stuck in RECOVERY for a moment (the
# hero dives in then). Miss and you are open.
#   Left click  CLEAVE      3-hit combo (Cleave, Backhand, Smash), +1 mark per hit.
#   R           BONE SPIKES a line of spikes toward the mouse, pins him.
#   Right click GROUND SLAM circle at the mouse (in range). Uses up the marks.
#               EXECUTION: 6+ marks AND the hero is exhausted or knocked down.
#   Q           FIRE BEAM   a long beam you steer with the mouse (slowly), marks him.
#   E           LAVA        a pool at the mouse. Hurts only a little: it closes his
#               escape lanes and drains his stamina when he stands in it.
## Radians per second the boss can turn: fast while walking, slow only while attacking.
## No turning in wind-ups. (Dec 19: "he moves far too clumsy and stiff".)
@export_group("Feel")
@export var turn_rate: float = 16.0
## Turning while in recovery after an attack (slow), and while the Fire Beam burns.
@export var recovery_turn_rate: float = 3.0
@export var beam_turn_rate: float = 1.4
## A key pressed a little too early (dash, Slam, Q / E / R) still fires when it becomes possible.
@export var input_buffer_time: float = 0.2
@export_group("")
## Walking: a bit faster than the old boss. Acceleration / friction: "accel" and
## "friction" on the Boss node (Unit, Feel group).
const DUEL_MOVE_MULT := 1.2
## RAGE in the duel: fills when you HIT him, drains when you stay passive.
## Full = ENRAGED: bigger, faster wind-ups, larger attacks.
const RAGE_PER_HP_PERCENT := 3.5
const RAGE_IDLE_DELAY := 2.5
const RAGE_DRAIN := 9.0
const DUEL_ENRAGE_TIME := 8.0
const ENRAGE_SIZE := 0.3
const ENRAGE_SPEEDUP := 0.25
## (Cleave numbers: see COMBO below.)
const CLEAVE_COOLDOWN := 1.2
const SLAM_WINDUP := 0.7
const SLAM_RECOVERY := 0.8
const SLAM_COOLDOWN := 3.0
const SLAM_DAMAGE := 130.0
const SLAM_RANGE := 6.0
const SLAM_RADIUS := 2.6
const SLAM_KNOCKDOWN := 1.0
const BEAM_WINDUP := 0.4
const BEAM_TIME := 1.8
const BEAM_RECOVERY := 0.7
const BEAM_COOLDOWN := 8.0
const BEAM_LENGTH := 10.0
const BEAM_WIDTH := 0.7
const BEAM_DPS := 90.0
const LAVA_COOLDOWN := 3.5
const LAVA_RANGE := 10.0
const LAVA_RADIUS := 1.7
const LAVA_LIFE := 9.0
const LAVA_MAX := 3
## The mark bonus is multiplied by this on an EXECUTION.
const DUEL_EXECUTION_MULT := 2.5

## Where the current ground slam will land (pixels).
var slam_target: Vector2 = Vector2.ZERO
var _committed: float = 0.0  # wind-up: can't turn
var _recovery: float = 0.0   # after an attack: can't move or turn
var _beam_left: float = 0.0
var _beam_tick: float = 0.0
var _beam_mark: float = 0.0
var _beam_node: Node2D


func is_recovering() -> bool:
	return _recovery > 0.0


func recovery_left() -> float:
	return _recovery


func is_beaming() -> bool:
	return _beam_left > 0.0


func _duel_speed_mult() -> float:
	if _recovery > 0.0:
		return 0.0
	if _beam_left > 0.0:
		return 0.25
	return DUEL_MOVE_MULT


## Attack size (1 = normal, bigger when ENRAGED) and wind-up length (shorter when enraged).
func _rs() -> float:
	return 1.0 + ENRAGE_SIZE * enrage_factor()


func _rw() -> float:
	return 1.0 - ENRAGE_SPEEDUP * enrage_factor()


## Every attack gets an id. A dash during the wind-up CANCELS it (the id changes).
var _attack_id: int = 0
var _rage_idle: float = 0.0
var _step_timer: float = 0.0
var _smooth_vel: Vector2 = Vector2.ZERO


func _begin_attack() -> int:
	_attack_id += 1
	return _attack_id


func cancel_attack() -> bool:
	if not (_is_slamming or _committed > 0.0 or _recovery > 0.0 or _beam_left > 0.0) or _dashing:
		return false
	_attack_id += 1
	_is_slamming = false
	_committed = 0.0
	if _beam_left > 0.0:
		_end_beam()
	_recovery = 0.0
	_buffered = false
	return true


## You hit him: rage builds up (main.gd calls this).
func on_duel_hit(hero_percent: float) -> void:
	_rage_idle = 0.0
	if enrage_left <= 0.0:
		add_rage(RAGE_PER_HP_PERCENT * hero_percent)


## The weight of a swing: the body stretches into the blow, then settles.
func _swing_punch() -> void:
	if model == null:
		return
	var tween := model.create_tween()
	tween.tween_property(model, "scale", Vector2(1.12, 0.9), 0.05)
	tween.tween_property(model, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play(self, "swing" if _rs() < 1.1 else "whoosh_big", -4.0, 0.9)


func _duel_update(delta: float) -> void:
	_committed = maxf(_committed - delta, 0.0)
	_recovery = maxf(_recovery - delta, 0.0)
	_combo_window = maxf(_combo_window - delta, 0.0)
	if _combo_window <= 0.0 and not _is_slamming:
		_combo = 0
	if _buffered and _can_attack() and _slam_cooldown_left <= 0.0:
		_cleave()
	var rate := turn_rate
	if _beam_left > 0.0:
		rate = beam_turn_rate
	if _recovery > 0.0:
		rate = recovery_turn_rate
	if _committed > 0.0:
		rate = 0.0
	# Rage drains while you are passive; enraged he grows.
	_rage_idle += delta
	if enrage_left <= 0.0 and _rage_idle > RAGE_IDLE_DELAY and rage > 0.0:
		rage = maxf(rage - RAGE_DRAIN * delta, 0.0)
		rage_changed.emit(rage)
	var target_scale := Vector2.ONE * (1.0 + 0.2 * enrage_factor())
	scale = scale.lerp(target_scale, minf(delta * 5.0, 1.0))
	modulate = modulate.lerp(Color(1.25, 0.8, 0.75) if enrage_factor() > 0.0 else Color.WHITE, minf(delta * 4.0, 1.0))
	# Weight: he leans into the way he walks, and his feet kick up dust (no screen shake).
	_smooth_vel = _smooth_vel.lerp(velocity, minf(delta * 8.0, 1.0))
	if model:
		var lean := clampf(_smooth_vel.x / (get_move_speed() * Arena.PX), -1.0, 1.0) * 0.12
		model.rotation = lerpf(model.rotation, lean, minf(delta * 10.0, 1.0))
	if _smooth_vel.length() > Arena.PX:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.32
			Effects.spawn_sparks(_units_parent, global_position + Vector2(randf_range(-0.6, 0.6), 0.4) * Arena.PX, Color(0.45, 0.4, 0.36), 4, 1.5, 0.12)
	var want := aim_point - global_position
	if want.length() > 2.0 and rate > 0.0:
		var angle := facing.angle()
		var diff := wrapf(want.angle() - angle, -PI, PI)
		angle += clampf(diff, -rate * delta, rate * delta)
		facing = Vector2.from_angle(angle)
		if model and model.has_method("set_facing"):
			model.set_facing(facing)
	if _beam_left > 0.0:
		_update_beam(delta)


## Is "point" (pixels) inside the attack "kind" right now? The hero uses this to roll.
func in_danger(kind: String, point: Vector2, margin: float) -> bool:
	var to := point - global_position
	var dist := to.length() / Arena.PX
	match kind:
		"cleave", "smash":
			var cone: Dictionary = _current_cone if _is_slamming or _recovery > 0.0 else COMBO[_combo if _combo_window > 0.0 else 0]
			return dist <= float(cone["reach"]) * _rs() + body_radius + margin and (dist < 0.5 or facing.dot(to.normalized()) >= cos(deg_to_rad(float(cone["half"]) + 8.0)))
		"fire_thrust":
			return dist <= (THRUST_REACH * _rs()) + body_radius + margin and (dist < 0.5 or facing.dot(to.normalized()) >= cos(deg_to_rad(THRUST_HALF + 6.0)))
		"wing_beat":
			return dist <= (WING_REACH * _rs()) + body_radius + margin and (dist < 0.5 or facing.dot(to.normalized()) >= cos(deg_to_rad(WING_HALF + 6.0)))
		"earthquake":
			return dist >= QUAKE_INNER - margin * 0.5 and dist <= (QUAKE_OUTER * _rs()) + margin
		"horn_charge":
			var rel := point - _horn_from
			var along_h := rel.dot(_horn_dir) / Arena.PX
			var off_h := absf(rel.dot(_horn_dir.orthogonal())) / Arena.PX
			return along_h > -0.5 and along_h < (HORN_DISTANCE * _rs()) + margin and off_h < body_radius + 0.5 + margin
		"spikes":
			var seg := _spike_end - _spike_start
			var t := clampf((point - _spike_start).dot(seg) / maxf(seg.length_squared(), 1.0), 0.0, 1.0)
			return point.distance_to(_spike_start + seg * t) / Arena.PX <= SPIKE_RADIUS + margin
		"slam":
			return Arena.meters(point, slam_target) <= (SLAM_RADIUS * _rs()) + margin
		"beam":
			var along := to.dot(facing) / Arena.PX
			var off := absf(to.dot(facing.orthogonal())) / Arena.PX
			return along > 0.0 and along < BEAM_LENGTH + margin and off < (BEAM_WIDTH * _rs()) + margin
		"dash":
			var along_d := to.dot(facing) / Arena.PX
			var off_d := absf(to.dot(facing.orthogonal())) / Arena.PX
			return along_d > -0.5 and along_d < dash_distance + margin and off_d < body_radius + margin
	return false


func _duel_hero() -> Hero:
	var hero := get_tree().get_first_node_in_group("hero") as Hero
	return hero if hero and not hero.is_dead else null


func _can_attack() -> bool:
	return in_arena and not is_dead and _stun_left <= 0.0 and not _is_slamming and _recovery <= 0.0 and _beam_left <= 0.0


# ---------------------------------------------------------------- Cleave combo (left click)
## Left click again right after a hit for a COMBO: 1 Cleave (wide), 2 Backhand (fast,
## sweeps back), 3 Overhead SMASH (narrow, long reach, knocks him down, long recovery).
## Clicks during a recovery are remembered (buffered), so the combo flows.
const COMBO := [
	{"kind": "cleave", "name": "", "windup": 0.32, "recovery": 0.3, "half": 70.0, "reach": 3.8, "damage": 70.0, "sweep": 1.0},
	{"kind": "cleave", "name": "BACKHAND", "windup": 0.2, "recovery": 0.3, "half": 80.0, "reach": 3.6, "damage": 60.0, "sweep": -1.0},
	{"kind": "smash", "name": "SMASH", "windup": 0.45, "recovery": 0.75, "half": 28.0, "reach": 5.2, "damage": 140.0, "sweep": 0.0},
]
const COMBO_WINDOW := 0.55
var _combo: int = 0
var _combo_window: float = 0.0
var _buffered: bool = false
var _current_cone: Dictionary = COMBO[0]


func _cleave() -> void:
	if not _can_attack():
		if _combo_window > 0.0 or _is_slamming or _recovery > 0.0:
			_buffered = true
		return
	_buffered = false
	var step := _combo if _combo_window > 0.0 else 0
	var move: Dictionary = COMBO[step]
	_current_cone = move
	_combo = (step + 1) % COMBO.size()
	_is_slamming = true
	var my_attack := _begin_attack()
	var windup: float = float(move["windup"]) * _rw()
	_slam_cooldown_left = windup + float(move["recovery"])
	_committed = windup
	attack_started.emit(move["kind"], windup)
	play_attack_animation(windup)
	if move["name"] != "":
		Effects.spawn_text(_units_parent, global_position + Vector2(0, -4.2 * Arena.PX), move["name"], Color(1, 0.7, 0.4), 40)
	var tele := Hero._Telegraph.new()
	tele.dir = facing
	tele.reach = (float(move["reach"]) * _rs() + body_radius) * Arena.PX
	tele.half_angle = deg_to_rad(move["half"])
	tele.total = windup
	tele.modulate = Color(1.0, 0.75, 0.4, 0.8) if step < 2 else Color(1.0, 0.5, 1.0, 0.9)
	_units_parent.add_child(tele)
	tele.global_position = global_position
	await get_tree().create_timer(windup, false).timeout
	if is_instance_valid(tele):
		tele.queue_free()
	if my_attack != _attack_id:
		return
	_is_slamming = false
	if is_dead or not in_arena:
		return
	_recovery = move["recovery"]
	_swing_punch()
	_combo_window = float(move["recovery"]) + COMBO_WINDOW if step < 2 else 0.0
	var reach: float = float(move["reach"]) * _rs()
	var slash_dir := facing.rotated(deg_to_rad(12.0 * float(move["sweep"])))
	Effects.spawn_slash(_units_parent, global_position, slash_dir, reach + body_radius, move["half"], Color(1, 0.6, 0.4) if step < 2 else Color(1, 0.55, 0.9))
	if step == 2:
		var tip := global_position + facing * (reach * 0.8) * Arena.PX
		Effects.spawn_ring(_units_parent, tip, 1.4, Color(1, 0.5, 0.9, 0.8), 0.3)
		Effects.spawn_sparks(_units_parent, tip, Color(0.8, 0.7, 0.6), 22, 6.0, 0.14)
		Effects.spawn_decal(_units_parent, tip, 0.9, Color(0.1, 0.07, 0.05, 0.5), 6.0)
		Effects.shake_camera(get_viewport(), 0.25, 0.2)
	var hero := _duel_hero()
	if hero and in_danger(move["kind"], hero.global_position, hero.body_radius):
		var dmg := float(move["damage"]) * maxf(mult("slam_damage"), 0.2) * (1.0 + enrage_slam_bonus * enrage_factor())
		var exhausted := hero.is_exhausted()
		var dealt := hero.duel_hit(move["kind"], dmg, {}, false)
		if dealt > 0.0:
			hero.add_mark("boss", 1.0)
			hero.apply_knockback((hero.global_position - global_position).normalized() * (10.0 if step == 2 else 6.0))
			if step == 2:
				Effects.hit_stop(get_tree(), 0.07)  # Hit-stop only on heavy impacts (Smash).
			Sfx.play(self, "heavy" if step == 2 else "hit")
			Effects.shake_camera(get_viewport(), 0.12, 0.12)
			if step == 2 or exhausted:
				hero.knock_down(0.7 if step == 2 else 0.6)


# ---------------------------------------------------------------- Ground slam (right click)

## Cooldown left as 0..1 (for the HUD key strip).
func cooldown_ratio(id: String) -> float:
	var total := {"heavy": SLAM_COOLDOWN, "beam": BEAM_COOLDOWN, "lava": LAVA_COOLDOWN, "spikes": SPIKE_COOLDOWN,
		"fire_thrust": THRUST_COOLDOWN, "horn_charge": HORN_COOLDOWN, "earthquake": QUAKE_COOLDOWN,
		"wing_beat": WING_COOLDOWN, "dash": dash_cooldown * 0.75}
	return spell_cooldowns.get(id, 0.0) / maxf(float(total.get(id, 1.0)), 0.1)


func try_ground_slam() -> void:
	if spell_cooldowns["heavy"] > 0.0 or not _can_attack():
		return
	spell_cooldowns["heavy"] = SLAM_COOLDOWN
	_is_slamming = true
	var my_attack := _begin_attack()
	_committed = (SLAM_WINDUP * _rw())
	var to_aim := (aim_point - global_position).limit_length(SLAM_RANGE * Arena.PX)
	slam_target = Arena.clamp_position(global_position + to_aim, 0.5)
	attack_started.emit("slam", (SLAM_WINDUP * _rw()))
	var ring := GroundCircle.new()
	ring.radius = (SLAM_RADIUS * _rs()) * Arena.PX
	ring.color = Color(1, 0.35, 0.1, 0.28)
	_units_parent.add_child(ring)
	ring.global_position = slam_target
	Effects.spawn_ring(_units_parent, slam_target, (SLAM_RADIUS * _rs()), Color(1, 0.75, 0.2, 0.5), (SLAM_WINDUP * _rw()))
	play_attack_animation((SLAM_WINDUP * _rw()))
	await get_tree().create_timer((SLAM_WINDUP * _rw()), false).timeout
	if is_instance_valid(ring):
		ring.queue_free()
	if my_attack != _attack_id:
		return
	_is_slamming = false
	if is_dead or not in_arena:
		return
	_recovery = SLAM_RECOVERY
	_swing_punch()
	Effects.spawn_ring(_units_parent, slam_target, (SLAM_RADIUS * _rs()), Color(1, 0.75, 0.2, 0.9), 0.35)
	Sfx.play(self, "heavy", 2.0)
	Effects.spawn_sparks(_units_parent, slam_target, Color(1.0, 0.6, 0.2), 30, 8.0, 0.15)
	Effects.spawn_decal(_units_parent, slam_target, (SLAM_RADIUS * _rs()) * 0.8, Color(0.15, 0.08, 0.05, 0.5), 6.0)
	Effects.spawn_ring(_units_parent, slam_target, (SLAM_RADIUS * _rs()) * 1.7, Color(1, 0.85, 0.5, 0.35), 0.5)
	Effects.spawn_sparks(_units_parent, slam_target, Color(0.7, 0.65, 0.55), 26, 10.0, 0.18)
	Effects.shake_camera(get_viewport(), 0.28, 0.22)
	if bonus("slam_aftershock") > 0.0:
		_duel_aftershock(slam_target, SLAM_RADIUS * _rs() * 1.3)
	var hero := _duel_hero()
	if hero == null or Arena.meters(hero.global_position, slam_target) > (SLAM_RADIUS * _rs()) + hero.body_radius:
		return
	# EXECUTION needs setup: enough marks AND he is exhausted or already knocked down.
	var was_open := hero.is_exhausted() or hero.is_staggered()
	if hero.is_rolling():
		hero.duel_hit("slam", 0.0, {}, false)
		return
	var marks := hero.consume_marks()
	var count: float = marks["count"]
	var execution := was_open and count >= Hero.EXECUTE_AT
	var base := SLAM_DAMAGE * maxf(mult("slam_damage"), 0.2) * (1.0 + enrage_slam_bonus * enrage_factor())
	var bonus_total := base * reap_bonus_per_mark * count * (DUEL_EXECUTION_MULT if execution else 1.0)
	var by_source := {}
	for source in marks["by_source"]:
		by_source[source] = bonus_total * float(marks["by_source"][source]) / maxf(count, 0.001)
	var total := hero.duel_hit("slam", base, by_source, execution)
	hero.apply_knockback((hero.global_position - slam_target).normalized() * (14.0 if execution else 8.0))
	hero.knock_down(SLAM_KNOCKDOWN)
	Effects.hit_stop(get_tree(), 0.07)
	reaped.emit(count, execution and total > 0.0)
	if execution and total > 0.0:
		_execution_juice(hero)
	elif count >= 1.0 and total > 0.0:
		Effects.spawn_text(_units_parent, hero.global_position + Vector2(0, -3.2 * Arena.PX), "SLAM x%d" % floori(count), Color(1.0, 0.6, 0.25), 50, true)


## Aftershock synergy (5 Boss cards) in the hunt duel: a second, wider ring hits a moment
## after your Ground Slam, with slam_aftershock % of the Slam's base damage. It does not use marks.
func _duel_aftershock(center: Vector2, radius: float) -> void:
	Effects.spawn_ring(_units_parent, center, radius, Color(1, 0.55, 0.15, 0.3), 0.3)
	await get_tree().create_timer(0.3, false).timeout
	if is_dead or not is_inside_tree():
		return
	Sfx.play(self, "quake", -6.0, 1.3)
	Effects.spawn_ring(_units_parent, center, radius, Color(1, 0.6, 0.2, 0.6), 0.3)
	Effects.spawn_sparks(_units_parent, center, Color(0.8, 0.6, 0.4), 18, 8.0, 0.14)
	var hero := _duel_hero()
	if hero == null or hero.is_dead or Arena.meters(hero.global_position, center) > radius + hero.body_radius:
		return
	var base := SLAM_DAMAGE * maxf(mult("slam_damage"), 0.2) * (1.0 + enrage_slam_bonus * enrage_factor())
	hero.duel_hit("aftershock", base * bonus("slam_aftershock") / 100.0, {}, false)


# ---------------------------------------------------------------- Fire beam (Q)

func try_fire_beam() -> void:
	if spell_cooldowns["beam"] > 0.0 or not _can_attack():
		return
	spell_cooldowns["beam"] = BEAM_COOLDOWN
	_is_slamming = true
	var my_attack := _begin_attack()
	_committed = (BEAM_WINDUP * _rw())
	attack_started.emit("beam", (BEAM_WINDUP * _rw()))
	Effects.spawn_ring(_units_parent, global_position, 1.8, Color(1, 0.5, 0.1, 0.5), (BEAM_WINDUP * _rw()))
	play_attack_animation((BEAM_WINDUP * _rw()))
	await get_tree().create_timer((BEAM_WINDUP * _rw()), false).timeout
	if my_attack != _attack_id:
		return
	_is_slamming = false
	if is_dead or not in_arena:
		return
	_beam_left = BEAM_TIME
	_beam_tick = 0.0
	_beam_mark = 0.0
	_beam_node = _Beam.new()
	_beam_node.boss = self
	_units_parent.add_child(_beam_node)


func _update_beam(delta: float) -> void:
	_beam_left -= delta
	if is_instance_valid(_beam_node):
		_beam_node.global_position = global_position + Vector2(0, -0.8 * Arena.PX)
	if _beam_left <= 0.0:
		_end_beam()
		return
	_beam_tick -= delta
	_beam_mark -= delta
	if _beam_tick > 0.0:
		return
	_beam_tick = 0.1
	if randf() < 0.3:
		Sfx.play(self, "fire", -8.0, 1.3)
	var tip := global_position + facing * randf_range(2.0, BEAM_LENGTH) * Arena.PX
	Effects.spawn_sparks(_units_parent, tip, Color(1, randf_range(0.4, 0.8), 0.1), 4, 3.0, 0.12)
	if randf() < 0.35:
		Effects.spawn_decal(_units_parent, Arena.clamp_position(tip), 0.45, Color(0.08, 0.04, 0.02, 0.5), 5.0)
	var hero := _duel_hero()
	if hero and in_danger("beam", hero.global_position, hero.body_radius):
		var dealt := hero.duel_hit("beam", BEAM_DPS * 0.1 * maxf(mult("slam_damage"), 0.2), {}, false)
		if dealt > 0.0 and _beam_mark <= 0.0:
			_beam_mark = 0.5
			hero.add_mark("boss", 1.0)


func _end_beam() -> void:
	_beam_left = 0.0
	_recovery = BEAM_RECOVERY
	if is_instance_valid(_beam_node):
		_beam_node.queue_free()


class _Beam extends Node2D:
	var boss: Boss
	var _t: float = 0.0

	func _ready() -> void:
		z_index = 30

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		if boss == null:
			return
		var end := boss.facing * BEAM_LENGTH * Arena.PX
		var w := (BEAM_WIDTH * boss._rs()) * Arena.PX
		draw_line(Vector2.ZERO, end, Color(1.0, 0.3, 0.05, 0.35), w * 2.0)
		draw_line(Vector2.ZERO, end, Color(1.0, 0.6, 0.15, 0.8), w * (1.0 + 0.15 * sin(_t * 30.0)))
		draw_line(Vector2.ZERO, end, Color(1.0, 0.95, 0.7, 0.95), w * 0.35)


# ---------------------------------------------------------------- Bone Spikes (R)
## A line of spikes bursts out of the ground from you toward the mouse, one after
## another. A hit marks him and pins him for a moment (set up a Slam!).
const SPIKE_WINDUP := 0.3
const SPIKE_COUNT := 7
const SPIKE_GAP := 1.1
const SPIKE_STEP := 0.07
const SPIKE_RADIUS := 0.9
const SPIKE_DAMAGE := 50.0
const SPIKE_PIN := 0.6
const SPIKE_RECOVERY := 0.45
const SPIKE_COOLDOWN := 5.0
var _spike_start: Vector2 = Vector2.ZERO
var _spike_end: Vector2 = Vector2.ZERO


func try_spikes() -> void:
	if spell_cooldowns["spikes"] > 0.0 or not _can_attack():
		return
	spell_cooldowns["spikes"] = SPIKE_COOLDOWN
	_is_slamming = true
	var my_attack := _begin_attack()
	_committed = (SPIKE_WINDUP * _rw())
	var dir := facing
	_spike_start = global_position + dir * (body_radius + 0.6) * Arena.PX
	_spike_end = _spike_start + dir * SPIKE_GAP * ((SPIKE_COUNT + int(3.0 * enrage_factor())) - 1) * Arena.PX
	attack_started.emit("spikes", (SPIKE_WINDUP * _rw()))
	play_attack_animation((SPIKE_WINDUP * _rw()))
	var points: Array = []
	for i in (SPIKE_COUNT + int(3.0 * enrage_factor())):
		var p := Arena.clamp_position(_spike_start + dir * SPIKE_GAP * i * Arena.PX, 0.3)
		points.append(p)
		Effects.spawn_ring(_units_parent, p, SPIKE_RADIUS, Color(0.9, 0.85, 0.7, 0.35), (SPIKE_WINDUP * _rw()) + SPIKE_STEP * i)
	await get_tree().create_timer((SPIKE_WINDUP * _rw()), false).timeout
	if my_attack != _attack_id:
		return
	_is_slamming = false
	if is_dead or not in_arena:
		return
	_recovery = SPIKE_RECOVERY
	_swing_punch()
	var hit := false
	for p in points:
		Sfx.play(self, "spikes", -6.0)
		var spike := _Spike.new()
		_units_parent.add_child(spike)
		spike.global_position = p
		Effects.spawn_sparks(_units_parent, p, Color(0.85, 0.8, 0.7), 8, 5.0, 0.1)
		var hero := _duel_hero()
		if hero and not hit and Arena.meters(hero.global_position, p) <= SPIKE_RADIUS + hero.body_radius:
			hit = true
			var dealt := hero.duel_hit("spikes", SPIKE_DAMAGE * maxf(mult("slam_damage"), 0.2), {}, false)
			if dealt > 0.0:
				hero.add_mark("boss", 1.0)
				hero.knock_down(SPIKE_PIN)
				Effects.spawn_text(_units_parent, hero.global_position + Vector2(0, -3.0 * Arena.PX), "PINNED", Color(0.9, 0.85, 0.7), 50, true)
		await get_tree().create_timer(SPIKE_STEP, false).timeout
		if is_dead or not in_arena:
			return
	Effects.shake_camera(get_viewport(), 0.12, 0.15)
	if hit:
		Sfx.play(self, "hit")


class _Spike extends Node2D:
	var _t: float = 0.0

	func _ready() -> void:
		z_index = 5

	func _process(delta: float) -> void:
		_t += delta
		if _t > 0.9:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var up := clampf(_t / 0.08, 0.0, 1.0) * clampf((0.9 - _t) / 0.3, 0.0, 1.0)
		var h := 1.4 * Arena.PX * up
		for k in 3:
			var x := (k - 1) * 0.3 * Arena.PX
			draw_colored_polygon(PackedVector2Array([Vector2(x - 8, 0), Vector2(x + 8, 0), Vector2(x * 1.3, -h * (1.0 if k == 1 else 0.7))]), Color(0.88, 0.84, 0.74))
		draw_circle(Vector2.ZERO, 0.5 * Arena.PX * up, Color(0.15, 0.1, 0.08, 0.4))


# ---------------------------------------------------------------- The 3 free slots (Q / E / R)
## What sits on Q, E and R, and every attack you own (see boss_attacks.gd).
var attack_slots: Array = BossAttacks.START.duplicate()
var owned_attacks: Array = BossAttacks.START.duplicate()


func use_slot(index: int) -> void:
	if index < 0 or index >= attack_slots.size():
		return
	match String(attack_slots[index]):
		"beam": try_fire_beam()
		"lava": try_lava()
		"spikes": try_spikes()
		"fire_thrust": try_fire_thrust()
		"horn_charge": try_horn_charge()
		"earthquake": try_earthquake()
		"wing_beat": try_wing_beat()


func buy_attack(id: String) -> bool:
	if owned_attacks.has(id) or not BossAttacks.INFO.has(id):
		return false
	var cost: int = BossAttacks.INFO[id]["cost"]
	if blood < cost:
		return false
	blood -= cost
	owned_attacks.append(id)
	return true


## Puts an owned attack on a slot. If it already sits on another slot, the two swap.
func equip_attack(id: String, slot: int) -> void:
	if not owned_attacks.has(id) or slot < 0 or slot >= attack_slots.size():
		return
	var old: int = attack_slots.find(id)
	if old >= 0:
		attack_slots[old] = attack_slots[slot]
	attack_slots[slot] = id


# ---------------------------------------------------------------- Fire Thrust
const THRUST_WINDUP := 0.28
const THRUST_RECOVERY := 0.45
const THRUST_COOLDOWN := 4.0
const THRUST_REACH := 5.0
const THRUST_HALF := 32.0
const THRUST_DAMAGE := 85.0


func try_fire_thrust() -> void:
	if spell_cooldowns["fire_thrust"] > 0.0 or not _can_attack():
		return
	spell_cooldowns["fire_thrust"] = THRUST_COOLDOWN
	_is_slamming = true
	var my_attack := _begin_attack()
	_committed = (THRUST_WINDUP * _rw())
	attack_started.emit("fire_thrust", (THRUST_WINDUP * _rw()))
	play_attack_animation((THRUST_WINDUP * _rw()))
	var tele := Hero._Telegraph.new()
	tele.dir = facing
	tele.reach = ((THRUST_REACH * _rs()) + body_radius) * Arena.PX
	tele.half_angle = deg_to_rad(THRUST_HALF)
	tele.total = (THRUST_WINDUP * _rw())
	tele.modulate = Color(1.0, 0.65, 0.2, 0.9)
	_units_parent.add_child(tele)
	tele.global_position = global_position
	await get_tree().create_timer((THRUST_WINDUP * _rw()), false).timeout
	if is_instance_valid(tele):
		tele.queue_free()
	if my_attack != _attack_id:
		return
	_is_slamming = false
	if is_dead or not in_arena:
		return
	_recovery = THRUST_RECOVERY
	_swing_punch()
	Sfx.play(self, "fire")
	for i in 14:
		var a := facing.angle() + deg_to_rad(randf_range(-THRUST_HALF, THRUST_HALF))
		var p := global_position + Vector2.from_angle(a) * randf_range(1.5, (THRUST_REACH * _rs()) + body_radius) * Arena.PX
		Effects.spawn_sparks(_units_parent, p, Color(1, randf_range(0.35, 0.8), 0.1), 5, 4.0, 0.16)
	for i in 3:
		Effects.spawn_decal(_units_parent, Arena.clamp_position(global_position + facing * (2.0 + 1.2 * i) * Arena.PX), 0.6, Color(0.08, 0.04, 0.02, 0.5), 6.0)
	Effects.shake_camera(get_viewport(), 0.12, 0.12)
	var hero := _duel_hero()
	if hero and in_danger("fire_thrust", hero.global_position, hero.body_radius):
		Sfx.play(self, "hit", -2.0, 1.2)
		var dealt := hero.duel_hit("fire_thrust", THRUST_DAMAGE * maxf(mult("slam_damage"), 0.2), {}, false)
		if dealt > 0.0:
			hero.add_mark("boss", 2.0)
			hero.apply_knockback((hero.global_position - global_position).normalized() * 5.0)
			Effects.spawn_text(_units_parent, hero.global_position + Vector2(0, -3.0 * Arena.PX), "BURNING", Color(1, 0.55, 0.15), 46, true)


# ---------------------------------------------------------------- Horn Charge
const HORN_WINDUP := 0.35
const HORN_DISTANCE := 8.0
const HORN_TIME := 0.3
const HORN_RECOVERY := 0.6
const HORN_COOLDOWN := 6.0
const HORN_DAMAGE := 100.0
var _horn_from: Vector2 = Vector2.ZERO
var _horn_dir: Vector2 = Vector2.DOWN


func try_horn_charge() -> void:
	if spell_cooldowns["horn_charge"] > 0.0 or not _can_attack():
		return
	spell_cooldowns["horn_charge"] = HORN_COOLDOWN
	_is_slamming = true
	var my_attack := _begin_attack()
	_committed = (HORN_WINDUP * _rw()) + HORN_TIME
	_horn_from = global_position
	_horn_dir = facing
	attack_started.emit("horn_charge", (HORN_WINDUP * _rw()))
	play_attack_animation((HORN_WINDUP * _rw()))
	var tele := _LaneTele.new()
	tele.dir = _horn_dir
	tele.length = (HORN_DISTANCE * _rs()) * Arena.PX
	tele.width = (body_radius + 0.3) * 2.0 * Arena.PX
	tele.total = (HORN_WINDUP * _rw())
	_units_parent.add_child(tele)
	tele.global_position = global_position
	await get_tree().create_timer((HORN_WINDUP * _rw()), false).timeout
	if is_instance_valid(tele):
		tele.queue_free()
	if my_attack != _attack_id:
		return
	if is_dead or not in_arena:
		_is_slamming = false
		return
	var start := global_position
	var goal := Arena.clamp_position(start + _horn_dir * (HORN_DISTANCE * _rs()) * Arena.PX, body_radius)
	var steps := 12
	var hit := false
	_dashing = true
	for i in steps:
		global_position = start.lerp(goal, float(i + 1) / steps)
		if i % 2 == 0:
			Effects.spawn_sparks(_units_parent, global_position, Color(0.7, 0.6, 0.5), 6, 4.0, 0.14)
		var hero := _duel_hero()
		if hero and not hit and edge_distance_to(hero) < 0.7:
			hit = true
			var dealt := hero.duel_hit("horn_charge", HORN_DAMAGE * maxf(mult("slam_damage"), 0.2), {}, false)
			if dealt > 0.0:
				hero.add_mark("boss", 1.0)
				var side := _horn_dir.orthogonal() * (1.0 if _horn_dir.orthogonal().dot(hero.global_position - global_position) >= 0.0 else -1.0)
				var push := (_horn_dir + side).normalized()
				Effects.hit_stop(get_tree(), 0.07)
				Sfx.play(self, "heavy")
				Effects.spawn_sparks(_units_parent, hero.global_position, Color(0.8, 0.1, 0.1), 20, 7.0, 0.14)
				_throw_hero(hero, push, 4.0, "GORED")
		await get_tree().physics_frame
		if is_dead:
			break
	_dashing = false
	_is_slamming = false
	_recovery = HORN_RECOVERY
	_swing_punch()
	Effects.shake_camera(get_viewport(), 0.2, 0.18)
	Effects.spawn_ring(_units_parent, global_position, 1.8, Color(0.85, 0.3, 0.3, 0.6), 0.3)


## Throws the hero "meters" along "dir". Into a wall or lava he is knocked down.
func _throw_hero(hero: Hero, dir: Vector2, meters: float, wall_text: String) -> void:
	var land := hero.global_position + dir * meters * Arena.PX
	hero.apply_knockback(dir * meters * 5.0)
	if Arena.clamp_position(land, hero.body_radius) != land:
		hero.knock_down(1.0)
		hero.duel_hit("wall", 40.0, {}, false)
		Sfx.play(self, "heavy", 1.0, 1.2)
		Effects.spawn_text(_units_parent, hero.global_position + Vector2(0, -3.4 * Arena.PX), wall_text + " - INTO THE WALL", Color(1, 0.6, 0.4), 52, true)
		Effects.shake_camera(get_viewport(), 0.25, 0.2)
	elif hero._lava_at(land):
		hero.knock_down(0.8)
		hero._spend_stamina(40.0)
		Effects.spawn_text(_units_parent, hero.global_position + Vector2(0, -3.4 * Arena.PX), "INTO THE LAVA", Color(1, 0.45, 0.1), 52, true)


class _LaneTele extends Node2D:
	var dir: Vector2 = Vector2.DOWN
	var length: float = 300.0
	var width: float = 100.0
	var total: float = 0.35
	var _t: float = 0.0

	func _ready() -> void:
		z_index = -1
		rotation = dir.angle()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var p := clampf(_t / maxf(total, 0.01), 0.0, 1.0)
		draw_rect(Rect2(0, -width / 2.0, length, width), Color(0.85, 0.1, 0.1, 0.08))
		draw_rect(Rect2(0, -width / 2.0, length * p, width), Color(1.0, 0.2, 0.15, 0.14 + 0.12 * p))
		draw_line(Vector2(length * p, -width / 2.0), Vector2(length * p, width / 2.0), Color(1, 0.55, 0.35, 0.9), 4.0)
		draw_line(Vector2(0, -width / 2.0), Vector2(length, -width / 2.0), Color(1, 0.3, 0.2, 0.85), 2.0)
		draw_line(Vector2(0, width / 2.0), Vector2(length, width / 2.0), Color(1, 0.3, 0.2, 0.85), 2.0)


# ---------------------------------------------------------------- Earthquake
const QUAKE_WINDUP := 0.6
const QUAKE_INNER := 2.3
const QUAKE_OUTER := 5.8
const QUAKE_RECOVERY := 0.6
const QUAKE_COOLDOWN := 7.0
const QUAKE_DAMAGE := 80.0


func try_earthquake() -> void:
	if spell_cooldowns["earthquake"] > 0.0 or not _can_attack():
		return
	spell_cooldowns["earthquake"] = QUAKE_COOLDOWN
	_is_slamming = true
	var my_attack := _begin_attack()
	_committed = (QUAKE_WINDUP * _rw())
	attack_started.emit("earthquake", (QUAKE_WINDUP * _rw()))
	play_attack_animation((QUAKE_WINDUP * _rw()))
	var tele := _RingTele.new()
	tele.inner = (QUAKE_INNER) * Arena.PX
	tele.outer = ((QUAKE_OUTER * _rs())) * Arena.PX
	tele.total = (QUAKE_WINDUP * _rw())
	_units_parent.add_child(tele)
	tele.global_position = global_position
	await get_tree().create_timer((QUAKE_WINDUP * _rw()), false).timeout
	if is_instance_valid(tele):
		tele.queue_free()
	if my_attack != _attack_id:
		return
	_is_slamming = false
	if is_dead or not in_arena:
		return
	_recovery = QUAKE_RECOVERY
	_swing_punch()
	Effects.shake_camera(get_viewport(), 0.4, 0.35)
	Sfx.play(self, "quake", 2.0)
	Effects.spawn_ring(_units_parent, global_position, (QUAKE_OUTER * _rs()), Color(0.9, 0.7, 0.4, 0.8), 0.4)
	Effects.spawn_ring(_units_parent, global_position, QUAKE_INNER, Color(0.9, 0.7, 0.4, 0.5), 0.3)
	for i in 16:
		var p := global_position + Vector2.from_angle(TAU * i / 16.0) * randf_range(QUAKE_INNER + 0.5, (QUAKE_OUTER * _rs())) * Arena.PX
		Effects.spawn_sparks(_units_parent, p, Color(0.65, 0.55, 0.45), 6, 6.0, 0.16)
		if i % 3 == 0:
			Effects.spawn_decal(_units_parent, Arena.clamp_position(p), 0.7, Color(0.1, 0.07, 0.05, 0.5), 7.0)
	var hero := _duel_hero()
	if hero and in_danger("earthquake", hero.global_position, hero.body_radius):
		var dealt := hero.duel_hit("earthquake", QUAKE_DAMAGE * maxf(mult("slam_damage"), 0.2), {}, false)
		if dealt > 0.0:
			hero.add_mark("boss", 1.0)
			hero.knock_down(0.6)
			Effects.hit_stop(get_tree(), 0.05)


class _RingTele extends Node2D:
	var inner: float = 100.0
	var outer: float = 250.0
	var total: float = 0.6
	var _t: float = 0.0

	func _ready() -> void:
		z_index = -1

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var p := clampf(_t / maxf(total, 0.01), 0.0, 1.0)
		var mid := (inner + outer) / 2.0
		draw_arc(Vector2.ZERO, mid, 0, TAU, 64, Color(0.85, 0.5, 0.2, 0.08 + 0.12 * p), outer - inner)
		draw_arc(Vector2.ZERO, lerpf(inner, outer, p), 0, TAU, 64, Color(1, 0.7, 0.4, 0.5 + 0.4 * p), 4.0)
		draw_arc(Vector2.ZERO, outer, 0, TAU, 64, Color(1, 0.6, 0.3, 0.9), 2.0)
		draw_arc(Vector2.ZERO, inner, 0, TAU, 48, Color(0.5, 1.0, 0.6, 0.8), 2.0)


# ---------------------------------------------------------------- Wing Beat
const WING_WINDUP := 0.25
const WING_RECOVERY := 0.4
const WING_COOLDOWN := 5.0
const WING_REACH := 5.0
const WING_HALF := 60.0
const WING_DAMAGE := 30.0
const WING_THROW := 5.0


func try_wing_beat() -> void:
	if spell_cooldowns["wing_beat"] > 0.0 or not _can_attack():
		return
	spell_cooldowns["wing_beat"] = WING_COOLDOWN
	_is_slamming = true
	var my_attack := _begin_attack()
	_committed = (WING_WINDUP * _rw())
	attack_started.emit("wing_beat", (WING_WINDUP * _rw()))
	play_attack_animation((WING_WINDUP * _rw()))
	var tele := Hero._Telegraph.new()
	tele.dir = facing
	tele.reach = ((WING_REACH * _rs()) + body_radius) * Arena.PX
	tele.half_angle = deg_to_rad(WING_HALF)
	tele.total = (WING_WINDUP * _rw())
	tele.modulate = Color(0.6, 0.6, 1.0, 0.8)
	_units_parent.add_child(tele)
	tele.global_position = global_position
	await get_tree().create_timer((WING_WINDUP * _rw()), false).timeout
	if is_instance_valid(tele):
		tele.queue_free()
	if my_attack != _attack_id:
		return
	_is_slamming = false
	if is_dead or not in_arena:
		return
	_recovery = WING_RECOVERY
	_swing_punch()
	Effects.spawn_slash(_units_parent, global_position, facing, (WING_REACH * _rs()) + body_radius, WING_HALF, Color(0.75, 0.75, 1.0))
	for i in 10:
		var a := facing.angle() + deg_to_rad(randf_range(-WING_HALF, WING_HALF))
		Effects.spawn_sparks(_units_parent, global_position + Vector2.from_angle(a) * randf_range(1.5, (WING_REACH * _rs())) * Arena.PX, Color(0.75, 0.7, 0.9), 4, 7.0, 0.1)
	var hero := _duel_hero()
	if hero and in_danger("wing_beat", hero.global_position, hero.body_radius):
		var dealt := hero.duel_hit("wing_beat", WING_DAMAGE * maxf(mult("slam_damage"), 0.2), {}, false)
		if not hero.last_hit_blocked:
			var away := (hero.global_position - global_position).normalized()
			_throw_hero(hero, away, WING_THROW, "WING BEAT")


# ---------------------------------------------------------------- Lava (E)

func try_lava() -> void:
	if spell_cooldowns["lava"] > 0.0 or not in_arena or is_dead or _stun_left > 0.0:
		return
	spell_cooldowns["lava"] = LAVA_COOLDOWN
	var pools := get_tree().get_nodes_in_group("lava")
	if pools.size() >= LAVA_MAX:
		pools[0].queue_free()
		pools[0].remove_from_group("lava")
	var to_aim := (aim_point - global_position).limit_length(LAVA_RANGE * Arena.PX)
	var pool := _LavaPool.new()
	pool.radius_px = LAVA_RADIUS * Arena.PX
	pool.life = LAVA_LIFE
	_units_parent.add_child(pool)
	pool.global_position = Arena.clamp_position(global_position + to_aim, LAVA_RADIUS * 0.5)
	Effects.spawn_sparks(_units_parent, pool.global_position, Color(1, 0.45, 0.1), 18, 5.0, 0.14)
	Sfx.play(self, "lava")


func clear_lava() -> void:
	for pool in get_tree().get_nodes_in_group("lava"):
		pool.remove_from_group("lava")
		pool.queue_free()


class _LavaPool extends Node2D:
	var radius_px: float = 80.0
	var life: float = 9.0
	var _t: float = 0.0

	func _ready() -> void:
		add_to_group("lava")
		z_index = -2

	var _ember: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		if _t >= life:
			remove_from_group("lava")
			queue_free()
			return
		_ember -= delta
		if _ember <= 0.0:
			_ember = 0.3
			var p := global_position + Vector2.from_angle(randf() * TAU) * randf() * radius_px * 0.8
			Effects.spawn_sparks(get_parent(), p, Color(1, randf_range(0.4, 0.7), 0.1), 3, 2.0, 0.1)
		queue_redraw()

	func _draw() -> void:
		# Layered and see-through (no flat solid disc): dark crust, molten edge band,
		# a few slow molten blobs, a crisp rim and a faint heat halo outside it.
		var fade := clampf((life - _t) / 1.0, 0.0, 1.0) * clampf(_t / 0.3, 0.0, 1.0)
		var r := radius_px
		draw_circle(Vector2.ZERO, r * 1.12, Color(1.0, 0.35, 0.05, 0.07 * fade))
		draw_circle(Vector2.ZERO, r, Color(0.28, 0.04, 0.02, 0.42 * fade))
		var band := r * (0.16 + 0.02 * sin(_t * 3.0))
		draw_arc(Vector2.ZERO, r - band * 0.5, 0, TAU, 48, Color(0.95, 0.32, 0.05, 0.45 * fade), band)
		for i in 5:
			var a := float(i) * TAU / 5.0 + _t * 0.35 * (1.0 if i % 2 == 0 else -0.7)
			var d := r * (0.3 + 0.12 * sin(_t * 0.9 + float(i) * 1.7))
			var br := r * (0.13 + 0.04 * sin(_t * 2.2 + float(i)))
			draw_circle(Vector2.from_angle(a) * d, br, Color(1.0, 0.55, 0.12, 0.3 * fade))
		draw_arc(Vector2.ZERO, r * 0.62, 0, TAU, 40, Color(1.0, 0.6, 0.2, 0.18 * fade), 1.5)
		draw_arc(Vector2.ZERO, r, 0, TAU, 48, Color(1.0, 0.62, 0.22, 0.85 * fade), 2.0)


## F5: full health and mana, no cooldowns, no lava.
func debug_reset() -> void:
	health = max_health
	health_changed.emit(health, max_health)
	mana = max_mana
	mana_changed.emit(mana, max_mana)
	_slam_cooldown_left = 0.0
	_stun_left = 0.0
	_is_slamming = false
	_recovery = 0.0
	_committed = 0.0
	if _beam_left > 0.0:
		_end_beam()
	_recovery = 0.0
	_combo = 0
	_combo_window = 0.0
	_buffered = false
	for spell in spell_cooldowns:
		spell_cooldowns[spell] = 0.0
	rage = 0.0
	enrage_left = 0.0
	rage_changed.emit(rage)
	clear_lava()
