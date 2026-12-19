class_name BossAttacks
## THE BOSS'S EXTRA ATTACKS (duel). You buy them at the War Table and they go
## into your 3 attack slots (keys 1, 2, 3). With 9 attacks and 3 slots you
## choose your build. Every attack also has an UPGRADE you can buy once you
## own it ("up_<attack>" bonus), and your 3 base moves can get a VARIANT
## (boss.gd, "var_..." bonuses). All numbers are in data/duel_settings.tres.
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
	"blood_whip": {"title": "Blood Whip", "short": "WHIP", "color": Color(0.9, 0.15, 0.2),
		"text": "A long lash that PULLS him to you and cancels his attack."},
	"shadow_step": {"title": "Shadow Step", "short": "SHADOW", "color": Color(0.7, 0.45, 1.0),
		"text": "Teleport BEHIND him and strike his back (never blocked)."},
	"demon_roar": {"title": "Demon Roar", "short": "ROAR", "color": Color(1.0, 0.45, 0.2),
		"text": "All your demons storm him at once."},
	"hellfire_pillars": {"title": "Hellfire Pillars", "short": "PILLARS", "color": Color(1.0, 0.6, 0.2),
		"text": "Pillars of fire erupt in a line where you aim."},
	"soul_chains": {"title": "Soul Chains", "short": "CHAINS", "color": Color(0.6, 0.4, 0.95),
		"text": "Chain him: he is slowed and CAN'T BLOCK for a while."},
}

## The upgrade you can buy for each attack once you own it.
const UPGRADES := {
	"fire_breath": {"title": "Wall of Fire", "text": "Fire Breath leaves the floor burning."},
	"horn_charge": {"title": "Trampling Horns", "text": "Horn Charge goes further and knocks him DOWN."},
	"earthquake": {"title": "Aftershock", "text": "Earthquake hits a second time, wider."},
	"wing_gust": {"title": "Hurricane", "text": "Wing Gust blows harder and stuns him longer."},
	"blood_whip": {"title": "Barbed Whip", "text": "Blood Whip makes him bleed."},
	"shadow_step": {"title": "Assassin's Mark", "text": "Shadow Step hits much harder and staggers him (OPEN)."},
	"demon_roar": {"title": "Legion", "text": "Demon Roar also summons 4 imps beside you."},
	"hellfire_pillars": {"title": "Inferno", "text": "Hellfire Pillars: 5 pillars instead of 3."},
	"soul_chains": {"title": "Heavier Chains", "text": "Soul Chains last much longer."},
}

## These go around his shield (he can't block them).
const UNBLOCKABLE := ["fire_breath", "horn_charge", "earthquake", "shadow_step", "hellfire_pillars", "fire_patch"]


## True when you bought the upgrade for "attack".
static func upgraded(boss: Boss, attack: String) -> bool:
	return boss.bonus("up_" + attack) > 0.0


static func cooldown_of(boss: Boss, attack: String) -> float:
	var duel := DuelSettings.current()
	var base: float = {"fire_breath": duel.fire_breath_cooldown, "horn_charge": duel.horn_charge_cooldown,
		"earthquake": duel.earthquake_cooldown, "wing_gust": duel.wing_gust_cooldown,
		"blood_whip": duel.blood_whip_cooldown, "shadow_step": duel.shadow_step_cooldown,
		"demon_roar": duel.demon_roar_cooldown, "hellfire_pillars": duel.pillars_cooldown,
		"soul_chains": duel.chains_cooldown}[attack]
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
		"blood_whip": _blood_whip(boss)
		"shadow_step": _shadow_step(boss)
		"demon_roar": _demon_roar(boss)
		"hellfire_pillars": _hellfire_pillars(boss)
		"soul_chains": _soul_chains(boss)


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
	if upgraded(boss, "fire_breath"):
		# Wall of Fire: the floor in front of you keeps burning.
		for k in 3:
			spawn_fire_patch(boss, boss.global_position + forward * (2.0 + 1.8 * k), 1.4, duel.fire_wall_seconds)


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
	var reach := duel.horn_charge_distance * (1.3 if upgraded(boss, "horn_charge") else 1.0)
	boss._rush_velocity = forward * reach / 0.3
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
			if upgraded(boss, "horn_charge"):
				(unit as Hero).knock_down(true)
			else:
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
	if upgraded(boss, "earthquake"):
		# Aftershock: a second, wider quake.
		var wide := duel.earthquake_radius * 1.4
		Effects.spawn_telegraph_circle(parent, center, wide, 0.6, Color(1.0, 0.45, 0.1))
		await boss.get_tree().create_timer(0.6, false).timeout
		if not _alive(boss):
			return
		Effects.add_trauma(boss.get_viewport(), 0.5)
		Effects.spawn_shockwave(parent, center, wide * 1.15, Color(1.0, 0.6, 0.25, 0.9), 0.45)
		Effects.spawn_debris(parent, center, 20, 9.0)
		Effects.spawn_light_flash(parent, center + Vector3(0, 1.0, 0), Color(1.0, 0.5, 0.2), 5.0, wide * 2.0, 0.4)
		boss.current_move = "earthquake"
		for node in boss.get_tree().get_nodes_in_group("hero_side"):
			var unit := node as Unit
			if not unit.is_dead and Vector2(unit.global_position.x - center.x, unit.global_position.z - center.z).length() <= wide + unit.body_radius:
				unit.take_damage(duel.earthquake_damage * 0.6 * boss.mult("attack_power"), "boss")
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
		var hurricane := upgraded(boss, "wing_gust")
		if unit is Hero:
			(unit as Hero).interrupt()
			if hurricane:
				(unit as Hero).stagger(1.2)
		unit.take_damage(duel.wing_gust_damage * boss.mult("attack_power"), "boss")
		var away := unit.global_position - boss.global_position
		away.y = 0.0
		unit.apply_knockback(away.normalized() * duel.wing_gust_push * (1.4 if hurricane else 1.0))
	boss.current_move = ""



## Heroes (and his sigil) in a strip from the boss along "dir".
static func _heroes_in_line(boss: Boss, dir: Vector3, length: float, width: float) -> Array[Unit]:
	var found: Array[Unit] = []
	for node in boss.get_tree().get_nodes_in_group("hero_side"):
		var unit := node as Unit
		if unit.is_dead:
			continue
		var to := unit.global_position - boss.global_position
		to.y = 0.0
		var along := to.dot(dir)
		if along < 0.0 or along > length + unit.body_radius:
			continue
		if (to - dir * along).length() <= width * 0.5 + unit.body_radius:
			found.append(unit)
	return found


## BLOOD WHIP: a crimson lash. Whoever it hits is pulled to you.
static func _blood_whip(boss: Boss) -> void:
	var duel := DuelSettings.current()
	var windup := 0.2
	boss._committed_left = windup + 0.25
	var forward := _forward(boss)
	Effects.spawn_telegraph_line(boss._units_parent, boss.global_position, forward, duel.blood_whip_range, 1.1, windup, Color(0.9, 0.15, 0.2))
	boss.play_action_animation("attack", windup)
	await boss.get_tree().create_timer(windup, false).timeout
	if not _alive(boss):
		return
	var parent := boss._units_parent
	var start := boss.global_position + Vector3(0, 1.6, 0)
	var end := start + forward * duel.blood_whip_range
	Effects.spawn_streak(parent, start, end, Color(0.9, 0.1, 0.15, 0.9), 0.25, 0.35)
	Effects.spawn_streak(parent, start, end, Color(1.0, 0.6, 0.6, 0.8), 0.07, 0.25)
	Effects.spawn_sparks(parent, end, Color(0.9, 0.15, 0.2), 12, 4.0, 0.09)
	for unit in _heroes_in_line(boss, forward, duel.blood_whip_range, 1.1):
		unit.take_damage(duel.blood_whip_damage * boss.mult("attack_power"), "boss")
		var to_boss := boss.global_position - unit.global_position
		to_boss.y = 0.0
		unit.apply_knockback(to_boss.normalized() * duel.blood_whip_pull)
		if unit is Hero:
			(unit as Hero).interrupt()
		if upgraded(boss, "blood_whip"):
			unit.apply_poison(12.0 * boss.mult("attack_power"), 4.0, "boss")
		Effects.spawn_impact(parent, unit.global_position + Vector3(0, 1.2, 0), Color(0.9, 0.15, 0.2), 1.0)
		Effects.spawn_text(parent, unit.global_position + Vector3(0, 3.0, 0), "PULLED!", Color(1.0, 0.35, 0.35), 50)


## SHADOW STEP: vanish, appear behind him, and strike his back.
static func _shadow_step(boss: Boss) -> void:
	var duel := DuelSettings.current()
	var hero := boss.get_tree().get_first_node_in_group("hero") as Hero
	var parent := boss._units_parent
	if hero == null or hero.is_dead or boss.global_position.distance_to(hero.global_position) > duel.shadow_step_range:
		Effects.spawn_text(parent, boss.global_position + Vector3(0, 4.0, 0), "too far", Color(0.7, 0.6, 0.9), 40)
		boss.attack_cooldowns["shadow_step"] = 0.5
		return
	boss._committed_left = 0.45
	var facing := Vector3(sin(hero.rotation.y), 0.0, cos(hero.rotation.y))
	var goal := Arena.clamp_position(hero.global_position - facing * (hero.body_radius + boss.body_radius + 0.4), boss.body_radius)
	var smoke := Color(0.35, 0.15, 0.55, 0.7)
	Effects.spawn_puff(parent, boss.global_position, smoke, 16, 1.6)
	Effects.spawn_streak(parent, boss.global_position + Vector3(0, 1.5, 0), goal + Vector3(0, 1.5, 0), Color(0.7, 0.45, 1.0, 0.7), 0.8, 0.3)
	boss.global_position = goal
	boss.face_towards(hero.global_position, true)
	Effects.spawn_puff(parent, goal, smoke, 16, 1.6)
	Effects.spawn_light_flash(parent, goal + Vector3(0, 1.5, 0), Color(0.7, 0.45, 1.0), 4.0, 6.0, 0.35)
	await boss.get_tree().create_timer(0.15, false).timeout
	if not _alive(boss) or not is_instance_valid(hero) or hero.is_dead:
		return
	var forward := _forward(boss)
	Effects.spawn_claw_slash(parent, boss.global_position + Vector3(0, 1.6, 0) + forward * 0.4, boss.rotation.y, 3.6,
		Color(0.75, 0.5, 1.0, 1.0), 1.0, 120.0)
	var mark := upgraded(boss, "shadow_step")
	boss.current_move = "shadow_step"
	for unit in boss._heroes_in_cone(forward, 3.8, 140.0):
		unit.take_damage(duel.shadow_step_damage * (1.6 if mark else 1.0) * boss.mult("attack_power"), "boss")
		if mark and unit is Hero:
			(unit as Hero).stagger(0.8)
		Effects.spawn_impact(parent, unit.global_position + Vector3(0, 1.2, 0), Color(0.75, 0.5, 1.0), 1.3)
		Effects.spawn_text(parent, unit.global_position + Vector3(0, 3.0, 0), "BACKSTAB!", Color(0.8, 0.6, 1.0), 56)
		Effects.hit_stop(boss.get_tree(), 0.08)
	boss.current_move = ""


## DEMON ROAR: every demon storms the hero.
static func _demon_roar(boss: Boss) -> void:
	var duel := DuelSettings.current()
	boss._committed_left = 0.45
	var parent := boss._units_parent
	boss.play_action_animation("roar", 0.3)
	Effects.play_sound(boss, "roar", 2.0, 0.05)
	Effects.spawn_shockwave(parent, boss.global_position, 9.0, Color(1.0, 0.3, 0.1, 0.8), 0.6)
	Effects.spawn_shockwave(parent, boss.global_position, 5.0, Color(1.0, 0.7, 0.3, 0.8), 0.4)
	Effects.spawn_light_flash(parent, boss.global_position + Vector3(0, 2.0, 0), Color(1.0, 0.35, 0.15), 5.0, 10.0, 0.5)
	Effects.add_trauma(boss.get_viewport(), 0.35)
	Effects.punch_zoom(boss.get_viewport(), 0.05)
	if upgraded(boss, "demon_roar"):
		boss.spawn_troops("imp", boss.global_position + _forward(boss) * 2.0, 4)
	for minion in Minion.all_alive(boss.get_tree()):
		minion.storm(duel.demon_roar_storm_seconds)


## HELLFIRE PILLARS: a row of fire pillars towards where you aim.
static func _hellfire_pillars(boss: Boss) -> void:
	var duel := DuelSettings.current()
	boss._committed_left = 0.35
	var forward := _forward(boss)
	var parent := boss._units_parent
	var count := 5 if upgraded(boss, "hellfire_pillars") else duel.pillars_count
	boss.play_action_animation("slam", 0.3)
	for i in count:
		var point := Arena.clamp_position(boss.global_position + forward * (boss.body_radius + 1.5 + duel.pillars_spacing * i), 0.5)
		var land_in := duel.pillars_windup + 0.12 * i
		Effects.spawn_telegraph_circle(parent, point, duel.pillars_radius, land_in, Color(1.0, 0.4, 0.1))
		boss.get_tree().create_timer(land_in, false).timeout.connect(_pillar.bind(boss, point))


static func _pillar(boss: Boss, point: Vector3) -> void:
	if not _alive(boss):
		return
	var duel := DuelSettings.current()
	var parent := boss._units_parent
	Effects.spawn_light_beam(parent, point, duel.pillars_radius * 0.6, Color(1.0, 0.5, 0.15, 0.7), 0.45, false)
	Effects.spawn_puff(parent, point, Color(1.0, 0.45, 0.1, 0.55), 12, 1.3)
	Effects.spawn_sparks(parent, point + Vector3(0, 0.5, 0), Color(1.0, 0.6, 0.2), 18, 7.0, 0.1)
	Effects.spawn_shockwave(parent, point, duel.pillars_radius * 1.3, Color(1.0, 0.5, 0.15, 0.9), 0.3)
	Effects.spawn_light_flash(parent, point + Vector3(0, 1.5, 0), Color(1.0, 0.5, 0.15), 4.0, 5.0, 0.3)
	Effects.add_trauma(boss.get_viewport(), 0.12)
	boss.current_move = "hellfire_pillars"
	for node in boss.get_tree().get_nodes_in_group("hero_side"):
		var unit := node as Unit
		if not unit.is_dead and Vector2(unit.global_position.x - point.x, unit.global_position.z - point.z).length() <= duel.pillars_radius + unit.body_radius:
			unit.take_damage(duel.pillars_damage * boss.mult("attack_power"), "boss")
	boss.current_move = ""


## SOUL CHAINS: a purple chain. He is slowed and can't block for a while.
static func _soul_chains(boss: Boss) -> void:
	var duel := DuelSettings.current()
	var windup := 0.25
	boss._committed_left = windup + 0.2
	var forward := _forward(boss)
	Effects.spawn_telegraph_line(boss._units_parent, boss.global_position, forward, duel.chains_range, 1.4, windup, Color(0.6, 0.4, 0.95))
	boss.play_action_animation("roar", windup)
	await boss.get_tree().create_timer(windup, false).timeout
	if not _alive(boss):
		return
	var parent := boss._units_parent
	var start := boss.global_position + Vector3(0, 1.5, 0)
	Effects.spawn_streak(parent, start, start + forward * duel.chains_range, Color(0.6, 0.4, 0.95, 0.8), 0.18, 0.3)
	var seconds := duel.chains_seconds * (1.7 if upgraded(boss, "soul_chains") else 1.0)
	for unit in _heroes_in_line(boss, forward, duel.chains_range, 1.4):
		unit.take_damage(duel.chains_damage * boss.mult("attack_power"), "boss")
		if unit is Hero:
			(unit as Hero).chain(seconds, duel.chains_slow)
		else:
			unit.apply_slow(duel.chains_slow, seconds)


# ================================================================ Burning floor

## Fire on the floor that burns the hero while he stands in it (Wall of Fire,
## Burning Claws, Ember Dash).
static func spawn_fire_patch(boss: Boss, pos: Vector3, radius: float, seconds: float) -> void:
	var patch := FirePatch.new()
	patch.boss = boss
	patch.radius = radius
	patch.seconds = seconds
	boss._units_parent.add_child(patch)
	patch.global_position = Vector3(pos.x, 0.0, pos.z)


class FirePatch extends Node3D:
	var boss: Boss
	var radius: float = 1.4
	var seconds: float = 2.0
	var _tick: float = 0.0
	var _flames: CPUParticles3D
	var _light: OmniLight3D

	func _ready() -> void:
		var disc := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius
		cyl.height = 0.02
		disc.mesh = cyl
		disc.material_override = Effects.glow_material(Color(1.0, 0.35, 0.05, 0.22))
		disc.position.y = 0.04
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(disc)
		_flames = CPUParticles3D.new()
		_flames.amount = int(10 + radius * 8)
		_flames.lifetime = 0.7
		_flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_flames.emission_sphere_radius = radius * 0.8
		_flames.direction = Vector3.UP
		_flames.spread = 15.0
		_flames.gravity = Vector3(0, 2.0, 0)
		_flames.initial_velocity_min = 0.8
		_flames.initial_velocity_max = 1.8
		_flames.scale_amount_min = 0.5
		_flames.scale_amount_max = 1.0
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1.0, 0.75, 0.3, 0.6))
		gradient.set_color(1, Color(0.4, 0.05, 0.02, 0.0))
		_flames.color_ramp = gradient
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.vertex_color_use_as_albedo = true
		mat.albedo_texture = Effects.soft_circle_texture()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.7, 0.9)
		quad.material = mat
		_flames.mesh = quad
		add_child(_flames)
		_flames.emitting = true
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.45, 0.15)
		_light.light_energy = 1.5
		_light.omni_range = radius * 2.5
		_light.position.y = 0.6
		add_child(_light)
		var tween := create_tween()
		tween.tween_interval(seconds)
		tween.tween_callback(func(): _flames.emitting = false)
		tween.tween_property(_light, "light_energy", 0.0, 0.5)
		tween.tween_callback(queue_free)

	func _physics_process(delta: float) -> void:
		seconds -= delta
		if seconds <= 0.0 or not is_instance_valid(boss):
			return
		_tick -= delta
		if _tick > 0.0:
			return
		_tick = 0.25
		var dps := DuelSettings.current().fire_patch_dps * boss.mult("attack_power")
		boss.current_move = "fire_patch"
		for node in get_tree().get_nodes_in_group("hero_side"):
			var unit := node as Unit
			if not unit.is_dead and Vector2(unit.global_position.x - global_position.x, unit.global_position.z - global_position.z).length() <= radius + unit.body_radius * 0.5:
				unit.take_damage(dps * 0.25, "boss", true)
		boss.current_move = ""
