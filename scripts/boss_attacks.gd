class_name BossAttacks
## THE BOSS'S EXTRA ATTACKS (duel). You buy them at the War Table and they go
## into your 3 attack slots (keys 1, 2, 3). With 4 attacks and 3 slots you
## choose your build. All numbers are in data/duel_settings.tres
## ("Boss attacks you buy").
##
## To add a new attack: add it to INFO, write a _my_attack(boss) function
## below, add it to use(), and add a card for it in war_table_list.gd.

const INFO := {
	"fire_breath": {"title": "Fire Breath", "short": "FIRE", "color": Color(1.0, 0.5, 0.15),
		"text": "A cone of fire. Burns around his shield: never blocked."},
	"horn_charge": {"title": "Horn Charge", "short": "HORNS", "color": Color(1.0, 0.3, 0.25),
		"text": "Rush forward on your horns. A hit staggers him: OPEN."},
	"earthquake": {"title": "Earthquake", "short": "QUAKE", "color": Color(0.95, 0.7, 0.35),
		"text": "The floor erupts around you and knocks him DOWN."},
	"wing_gust": {"title": "Wing Gust", "short": "GUST", "color": Color(0.6, 0.9, 1.0),
		"text": "Blows him away and CANCELS his attack. Push him into your brute!"},
}

## These go around his shield (he can't block them).
const UNBLOCKABLE := ["fire_breath", "horn_charge", "earthquake"]


static func cooldown_of(boss: Boss, attack: String) -> float:
	var duel := DuelSettings.current()
	var base: float = {"fire_breath": duel.fire_breath_cooldown, "horn_charge": duel.horn_charge_cooldown,
		"earthquake": duel.earthquake_cooldown, "wing_gust": duel.wing_gust_cooldown}[attack]
	return base / boss.mult("attack_speed")


## Uses the attack in slot "attack". Does nothing while it recharges.
static func use(boss: Boss, attack: String) -> void:
	if not INFO.has(attack) or not boss.can_use_attack(attack):
		return
	boss.attack_cooldowns[attack] = cooldown_of(boss, attack)
	# Aim first: the attack goes where the mouse is.
	boss.face_towards(boss.aim_point, true)
	boss._record_action(attack)
	Effects.spawn_text(boss._units_parent, boss.global_position + Vector3(0, 5.2, 0), String(INFO[attack]["title"]).to_upper(),
		INFO[attack]["color"], 52)
	match attack:
		"fire_breath": _fire_breath(boss)
		"horn_charge": _horn_charge(boss)
		"earthquake": _earthquake(boss)
		"wing_gust": _wing_gust(boss)


static func _forward(boss: Boss) -> Vector3:
	return Vector3(sin(boss.rotation.y), 0.0, cos(boss.rotation.y))


static func _alive(boss: Boss) -> bool:
	return is_instance_valid(boss) and not boss.is_dead and boss.in_arena


## FIRE BREATH: a short warning, then a stream of fire that burns everything
## in the cone for a second. You stand still while you breathe.
static func _fire_breath(boss: Boss) -> void:
	var duel := DuelSettings.current()
	var windup := 0.25
	boss._committed_left = windup + duel.fire_breath_seconds + 0.15
	var forward := _forward(boss)
	Effects.spawn_telegraph_cone(boss._units_parent, boss.global_position, boss.rotation.y, duel.fire_breath_range,
		duel.fire_breath_arc_degrees, windup, Color(1.0, 0.45, 0.1))
	boss.play_action_animation("roar", windup)
	await boss.get_tree().create_timer(windup, false).timeout
	if not _alive(boss):
		return
	Effects.spawn_flame_stream(boss._units_parent, boss.global_position + Vector3(0, 2.0, 0) + forward * 1.2,
		boss.rotation.y, duel.fire_breath_range, duel.fire_breath_arc_degrees, duel.fire_breath_seconds)
	Effects.play_sound(boss, "roar", -4.0, 0.1)
	var ticks := maxi(int(duel.fire_breath_seconds / 0.1), 1)
	for i in ticks:
		boss.current_move = "fire_breath"
		for unit in boss._heroes_in_cone(forward, duel.fire_breath_range, duel.fire_breath_arc_degrees):
			unit.take_damage(duel.fire_breath_damage_per_second * 0.1 * boss.mult("attack_power"), "boss")
			if i % 3 == 0:
				Effects.spawn_sparks(boss._units_parent, unit.global_position + Vector3(0, 1.0, 0), Color(1.0, 0.55, 0.15), 6, 3.0, 0.1)
		boss.current_move = ""
		Effects.add_trauma(boss.get_viewport(), 0.05)
		await boss.get_tree().create_timer(0.1, false).timeout
		if not _alive(boss):
			boss.current_move = ""
			return


## HORN CHARGE: a short red strip, then you rush along it. A hit staggers him.
static func _horn_charge(boss: Boss) -> void:
	var duel := DuelSettings.current()
	var forward := _forward(boss)
	boss._committed_left = duel.horn_charge_windup + 0.3 + 0.15
	Effects.spawn_telegraph_line(boss._units_parent, boss.global_position, forward, duel.horn_charge_distance + 1.0, 2.4,
		duel.horn_charge_windup, Color(1.0, 0.35, 0.15))
	boss.play_action_animation("attack", duel.horn_charge_windup)
	if boss.model:
		var crouch := boss.model.create_tween()
		crouch.tween_property(boss.model, "scale", Vector3(1.1, 0.85, 1.1) * boss.base_model_scale, duel.horn_charge_windup)
	await boss.get_tree().create_timer(duel.horn_charge_windup, false).timeout
	if not _alive(boss):
		return
	if boss.model:
		boss.model.scale = Vector3.ONE * boss.base_model_scale
	boss._rush_left = 0.3
	boss._rush_velocity = forward * duel.horn_charge_distance / 0.3
	boss._rush_hit = false
	Effects.spawn_puff(boss._units_parent, boss.global_position, Color(0.5, 0.42, 0.38, 0.6), 14, 1.3)
	Effects.add_trauma(boss.get_viewport(), 0.15)


## Called every frame while the boss rushes (horn charge): trail + hit check.
static func rush_tick(boss: Boss, before: Vector3) -> void:
	var duel := DuelSettings.current()
	Effects.spawn_streak(boss._units_parent, before + Vector3(0, 1.4, 0), boss.global_position + Vector3(0, 1.4, 0),
		Color(1.0, 0.35, 0.15, 0.7), 1.1, 0.3)
	if boss._rush_hit:
		return
	for node in boss.get_tree().get_nodes_in_group("hero_side"):
		var unit := node as Unit
		if unit.is_dead or boss.edge_distance_to(unit) > 0.6:
			continue
		boss._rush_hit = true
		boss.current_move = "horn_charge"
		unit.take_damage(duel.horn_charge_damage * boss.mult("attack_power"), "boss")
		boss.current_move = ""
		unit.apply_knockback(boss._rush_velocity.normalized() * 12.0)
		if unit is Hero:
			(unit as Hero).interrupt()
			(unit as Hero).stagger(duel.horn_charge_stagger)
		Effects.spawn_impact(boss._units_parent, unit.global_position + Vector3(0, 1.2, 0), Color(1.0, 0.4, 0.2), 1.6)
		Effects.hit_stop(boss.get_tree(), 0.1)
		Effects.add_trauma(boss.get_viewport(), 0.45)
		boss._rush_left = minf(boss._rush_left, 0.05)
		break


## EARTHQUAKE: a big circle around you fills up, then the floor erupts and
## knocks him DOWN (a long punish window).
static func _earthquake(boss: Boss) -> void:
	var duel := DuelSettings.current()
	boss._committed_left = duel.earthquake_windup + 0.35
	var center := boss.global_position
	Effects.spawn_telegraph_circle(boss._units_parent, center, duel.earthquake_radius, duel.earthquake_windup, Color(1.0, 0.45, 0.1))
	boss.play_action_animation("slam", duel.earthquake_windup)
	if boss.model:
		var hop := boss.model.create_tween()
		hop.tween_property(boss.model, "position:y", 1.2, duel.earthquake_windup * 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		hop.tween_property(boss.model, "position:y", 0.0, duel.earthquake_windup * 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await boss.get_tree().create_timer(duel.earthquake_windup, false).timeout
	if not _alive(boss):
		return
	var parent := boss._units_parent
	Effects.add_trauma(boss.get_viewport(), 0.8)
	Effects.punch_zoom(boss.get_viewport(), 0.06)
	Effects.spawn_shockwave(parent, center, duel.earthquake_radius * 1.2, Color(1.0, 0.55, 0.2, 0.95), 0.5)
	Effects.spawn_shockwave(parent, center, duel.earthquake_radius * 0.7, Color(1.0, 0.85, 0.5, 0.9), 0.35)
	Effects.spawn_ground_cracks(parent, center, duel.earthquake_radius, 10)
	Effects.spawn_debris(parent, center, 30, 10.0)
	Effects.spawn_puff(parent, center, Color(0.45, 0.38, 0.36, 0.6), 18, 2.0)
	Effects.spawn_light_flash(parent, center + Vector3(0, 1.0, 0), Color(1.0, 0.5, 0.2), 7.0, duel.earthquake_radius * 2.0, 0.5)
	Effects.play_sound(boss, "slam", 3.0, 0.05)
	boss.current_move = "earthquake"
	for node in boss.get_tree().get_nodes_in_group("hero_side"):
		var unit := node as Unit
		if unit.is_dead:
			continue
		var d := Vector2(unit.global_position.x - center.x, unit.global_position.z - center.z).length()
		if d > duel.earthquake_radius + unit.body_radius:
			continue
		unit.take_damage(duel.earthquake_damage * boss.mult("attack_power"), "boss")
		if unit is Hero:
			(unit as Hero).knock_down(true)
	boss.current_move = ""


## WING GUST: a gust of wind in a cone: he is blown away and his attack is
## cancelled. Blow him into your brute's ring for a free knockdown!
static func _wing_gust(boss: Boss) -> void:
	var duel := DuelSettings.current()
	var windup := 0.22
	boss._committed_left = windup + 0.25
	var forward := _forward(boss)
	Effects.spawn_telegraph_cone(boss._units_parent, boss.global_position, boss.rotation.y, duel.wing_gust_range,
		duel.wing_gust_arc_degrees, windup, Color(0.6, 0.9, 1.0))
	boss.play_action_animation("roar", windup)
	await boss.get_tree().create_timer(windup, false).timeout
	if not _alive(boss):
		return
	Effects.spawn_wind(boss._units_parent, boss.global_position, boss.rotation.y, duel.wing_gust_range, duel.wing_gust_arc_degrees)
	Effects.add_trauma(boss.get_viewport(), 0.2)
	boss.current_move = "wing_gust"
	for unit in boss._heroes_in_cone(forward, duel.wing_gust_range, duel.wing_gust_arc_degrees):
		if unit is Hero:
			(unit as Hero).interrupt()
		unit.take_damage(duel.wing_gust_damage * boss.mult("attack_power"), "boss")
		var away := unit.global_position - boss.global_position
		away.y = 0.0
		unit.apply_knockback(away.normalized() * duel.wing_gust_push)
	boss.current_move = ""
