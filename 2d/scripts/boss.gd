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

var spell_cooldowns: Dictionary = {"fire_rain": 0.0, "fear_roar": 0.0, "dash": 0.0, "breath": 0.0, "heavy": 0.0}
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
		enrage_left = enrage_max_seconds
		Effects.spawn_text(_units_parent, global_position + Vector2(0, -5.0 * Arena.PX), "ENRAGED!", Color(1, 0.15, 0.1), 74)
		Effects.spawn_ring(_units_parent, global_position, 4.0, Color(1, 0.1, 0.05, 0.55), 0.5)
		Effects.shake_camera(get_viewport(), 0.3, 0.35)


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
	face_towards(aim_point)

	var input := ai_move_input
	if not controlled_by_ai:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var speed := get_move_speed()
	if _is_slamming:
		speed *= 0.3
	velocity = input * speed * Arena.PX
	move_and_slide()
	global_position = Arena.clamp_position(global_position, body_radius)


func _unhandled_input(event: InputEvent) -> void:
	if is_dead or controlled_by_ai or not in_arena:
		return
	if Features.duel_test_mode:
		# Duel test: left click Reap, right click Heavy Break, Space dash. Nothing else.
		if event.is_action_pressed("attack"):
			try_slam()
		elif event.is_action_pressed("boss_dash"):
			try_dash()
		elif event.is_action_pressed("boss_breath"):
			try_heavy_break()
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
		return _slam_cooldown_left / DUEL_REAP_COOLDOWN
	return _slam_cooldown_left / get_slam_cooldown()


func get_slam_center() -> Vector2:
	return global_position + facing * slam_reach * Arena.PX


func try_slam() -> void:
	if not can_slam():
		return
	if Features.duel_test_mode:
		_duel_reap()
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
		Effects.hit_stop(get_tree(), 0.05)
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


## DEMON DASH: a fast rush towards the mouse. Hits the hero on the way.
func try_dash() -> void:
	if spell_cooldowns["dash"] > 0.0 or not in_arena or is_dead or _stun_left > 0.0:
		return
	spell_cooldowns["dash"] = dash_cooldown
	var dir := (aim_point - global_position).normalized()
	if dir == Vector2.ZERO:
		dir = facing
	var start := global_position
	var goal := Arena.clamp_position(start + dir * dash_distance * Arena.PX, body_radius)
	var hit := false
	var steps := 8
	_dashing = true
	for i in steps:
		global_position = start.lerp(goal, float(i + 1) / steps)
		Effects.spawn_ring(_units_parent, global_position, 1.0, Color(1, 0.25, 0.05, 0.35), 0.25)
		if not hit:
			for hero in get_tree().get_nodes_in_group("hero"):
				var unit := hero as Unit
				if not unit.is_dead and edge_distance_to(unit) < 0.6:
					hit = true
					if Features.duel_test_mode and unit is Hero:
						(unit as Hero).duel_hit("dash", dash_damage * mult("slam_damage"), {}, 15.0, false, start)
					else:
						unit.take_damage(dash_damage * mult("slam_damage"), "boss")
					unit.apply_knockback(dir * 14.0)
					Effects.hit_stop(get_tree(), 0.06)
					Effects.spawn_sparks(_units_parent, unit.global_position, Color(1, 0.4, 0.1), 24, 7.0, 0.14)
		await get_tree().physics_frame
		if is_dead:
			_dashing = false
			return
	_dashing = false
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


# ================================================================ DUEL TEST
# (Features.duel_test_mode) REAP = fast strike that puts a MARK on the hero (if he
# doesn't block it). HEAVY BREAK = slow, telegraphed blow that cracks his guard and
# USES UP the marks. EXECUTION only with setup: guard broken (he is stunned) AND
# Hero.EXECUTE_AT marks or more.
const DUEL_REAP_WINDUP := 0.12
const DUEL_REAP_COOLDOWN := 0.45
const DUEL_REAP_DAMAGE := 45.0
const DUEL_REAP_REACH := 1.6
const DUEL_REAP_RADIUS := 1.6
const DUEL_REAP_GUARD := 10.0
const HEAVY_BREAK_WINDUP := 0.45
const HEAVY_BREAK_COOLDOWN := 2.5
const HEAVY_BREAK_DAMAGE := 110.0
const HEAVY_BREAK_REACH := 2.0
const HEAVY_BREAK_RADIUS := 2.0
## Guard damage: base + per mark used up.
const HEAVY_BREAK_GUARD := 30.0
const HEAVY_BREAK_GUARD_PER_MARK := 12.0
## The mark bonus is multiplied by this on an EXECUTION.
const DUEL_EXECUTION_MULT := 2.5


func _duel_reap() -> void:
	_is_slamming = true
	_slam_cooldown_left = DUEL_REAP_COOLDOWN
	attack_started.emit("reap", DUEL_REAP_WINDUP)
	play_attack_animation(DUEL_REAP_WINDUP)
	await get_tree().create_timer(DUEL_REAP_WINDUP, false).timeout
	_is_slamming = false
	if is_dead or not in_arena:
		return
	var center := global_position + facing * DUEL_REAP_REACH * Arena.PX
	Effects.spawn_slash(_units_parent, global_position, facing, DUEL_REAP_REACH + DUEL_REAP_RADIUS * 0.6, 50.0, Color(1, 0.55, 0.45))
	for node in get_tree().get_nodes_in_group("hero"):
		var hero := node as Hero
		if hero == null or hero.is_dead or Arena.meters(hero.global_position, center) > DUEL_REAP_RADIUS + hero.body_radius:
			continue
		var dmg := DUEL_REAP_DAMAGE * maxf(mult("slam_damage"), 0.2) * (1.0 + enrage_slam_bonus * enrage_factor())
		hero.duel_hit("reap", dmg, {}, DUEL_REAP_GUARD, false, global_position)
		if not hero.last_hit_blocked:
			hero.add_mark("boss", 1.0)
			hero.apply_knockback((hero.global_position - global_position).normalized() * 3.0)
			Effects.hit_stop(get_tree(), 0.03)
		Effects.spawn_sparks(_units_parent, hero.global_position, Color(1.0, 0.5, 0.3), 10, 5.0, 0.1)


func get_heavy_break_ratio() -> float:
	return spell_cooldowns["heavy"] / HEAVY_BREAK_COOLDOWN


## HEAVY BREAK (right click in the duel).
func try_heavy_break() -> void:
	if spell_cooldowns["heavy"] > 0.0 or not in_arena or is_dead or _stun_left > 0.0 or _is_slamming:
		return
	spell_cooldowns["heavy"] = HEAVY_BREAK_COOLDOWN
	_is_slamming = true
	attack_started.emit("heavy", HEAVY_BREAK_WINDUP)
	var center := global_position + facing * HEAVY_BREAK_REACH * Arena.PX
	Effects.spawn_ring(_units_parent, center, HEAVY_BREAK_RADIUS, Color(1, 0.75, 0.2, 0.3), HEAVY_BREAK_WINDUP)
	play_attack_animation(HEAVY_BREAK_WINDUP)
	await get_tree().create_timer(HEAVY_BREAK_WINDUP, false).timeout
	_is_slamming = false
	if is_dead or not in_arena:
		return
	center = global_position + facing * HEAVY_BREAK_REACH * Arena.PX
	Effects.spawn_ring(_units_parent, center, HEAVY_BREAK_RADIUS, Color(1, 0.75, 0.2, 0.85), 0.35)
	Effects.spawn_sparks(_units_parent, center, Color(1.0, 0.7, 0.2), 24, 7.0, 0.14)
	Effects.shake_camera(get_viewport(), 0.22, 0.2)
	for node in get_tree().get_nodes_in_group("hero"):
		var hero := node as Hero
		if hero == null or hero.is_dead or Arena.meters(hero.global_position, center) > HEAVY_BREAK_RADIUS + hero.body_radius:
			continue
		# Execution needs setup: his guard broken / stunned AND enough marks.
		var was_open := hero.is_staggered()
		var marks := hero.consume_marks()
		var count: float = marks["count"]
		var execution := was_open and count >= Hero.EXECUTE_AT
		var base := HEAVY_BREAK_DAMAGE * maxf(mult("slam_damage"), 0.2) * (1.0 + enrage_slam_bonus * enrage_factor())
		var bonus_total := base * reap_bonus_per_mark * count * (DUEL_EXECUTION_MULT if execution else 1.0)
		var by_source := {}
		for source in marks["by_source"]:
			by_source[source] = bonus_total * float(marks["by_source"][source]) / maxf(count, 0.001)
		var total := hero.duel_hit("heavy", base, by_source, HEAVY_BREAK_GUARD + HEAVY_BREAK_GUARD_PER_MARK * count, execution, global_position)
		hero.apply_knockback((hero.global_position - global_position).normalized() * (14.0 if execution else 7.0))
		Effects.hit_stop(get_tree(), 0.06)
		reaped.emit(count, execution and total > 0.0)
		if execution and total > 0.0:
			_execution_juice(hero)
		elif count >= 1.0 and total > 0.0 and not hero.last_hit_blocked:
			Effects.spawn_text(_units_parent, hero.global_position + Vector2(0, -3.2 * Arena.PX), "BREAK x%d" % floori(count), Color(1.0, 0.6, 0.25), 50, true)


## F5: full health and mana, no cooldowns.
func debug_reset() -> void:
	health = max_health
	health_changed.emit(health, max_health)
	mana = max_mana
	mana_changed.emit(mana, max_mana)
	_slam_cooldown_left = 0.0
	_stun_left = 0.0
	_is_slamming = false
	for spell in spell_cooldowns:
		spell_cooldowns[spell] = 0.0
	rage = 0.0
	enrage_left = 0.0
	rage_changed.emit(rage)
