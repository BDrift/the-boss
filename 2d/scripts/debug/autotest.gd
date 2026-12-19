extends Node
## AUTOMATIC TEST - not part of the game.
## Only runs when the game is started with extra command line arguments, e.g.
##   godot --path . -- --autotest --rounds=6 --shots=test_output --speed=2
## A simple "bot" plays: it unleashes the horde, waits, jumps in,
## fights with the boss, picks upgrades, takes screenshots and prints a log.
## Pressing F5 in Godot never starts this.
##
## Options:
##   --rounds=N     stop after N rounds have been won
##   --passive      the boss does nothing after jumping in (to test game over)
##   --favor=TAG    pick upgrades of this family when offered (swarm, poison, brute, flyer, boss...)
##   --speed=X      run the game X times faster
##   --shots=DIR    folder (inside the project) for screenshots
##   --quit_after=S quit after S seconds
##   --give=a,b     start with these upgrades (ids from upgrade_list.gd)

var _args := {}
var _shot_dir := ""
var _time := 0.0
var _game: Node
var _summon_timer := 0.0
var _hordes_shot_taken := -1
var _fight_shot_taken := -1
var _planned_round := -1
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "true"
	_shot_dir = _args.get("shots", "")
	if _shot_dir != "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + _shot_dir))
	_rng.seed = int(_args.get("seed", "1"))
	seed(int(_args.get("seed", "1")))
	Effects.base_time_scale = float(_args.get("speed", "1"))
	Engine.time_scale = Effects.base_time_scale
	_game = get_parent()
	print("[autotest] started with ", _args)
	if _args.has("give"):
		for id in String(_args["give"]).split(","):
			Upgrades.apply(id, _game.boss)
	if _args.has("autotest"):
		_game.boss.controlled_by_ai = true
		_game.horde_control.controlled_by_ai = true
		_game.planning_screen.visibility_changed.connect(_on_planning_visibility)
		_game.round_screen.visibility_changed.connect(_on_round_screen_visibility)
		_game.game_over_screen.visibility_changed.connect(_on_game_over_visibility)
		# The planning screen may already be open.
		_on_planning_visibility.call_deferred()


func _process(delta: float) -> void:
	_time += delta
	if _args.has("quit_after") and _time >= float(_args["quit_after"]):
		set_process(false)
		await take_screenshot("final")
		get_tree().quit()
		return
	if not _args.has("autotest") or get_tree().paused:
		return
	if _game.phase == _game.Phase.BOSS and not _args.has("passive"):
		_play_boss(delta)


# ---------------------------------------------------------------- Planning

func _on_planning_visibility() -> void:
	if not _game.planning_screen.visible or _planned_round == _game.round_number:
		return
	_planned_round = _game.round_number
	await get_tree().create_timer(0.3, true, false, true).timeout
	await take_screenshot("round%d_planning" % _game.round_number)
	_game.planning_screen.confirm()


# ---------------------------------------------------------------- The fight

## A decent-player bot for the new core fight: stay close to the hero, let the demons
## mark him, Reap when an Execution is ready (or to punish a wind-up), dash out of his
## heavy strikes most of the time, give orders, and shift the main gate towards him.
var _reap_wait := 0.0
var _shift_timer := 3.0
var _dodge_roll_done := false

func _play_boss(delta: float) -> void:
	var boss = _game.boss
	var hero = _game.hero
	if boss.is_dead or not boss.in_arena or hero == null or not is_instance_valid(hero) or hero.is_dead:
		boss.ai_move_input = Vector2.ZERO
		return
	boss.aim_point = hero.global_position
	if Features.duel_test_mode:
		_play_duel(boss, hero, delta)
		return
	var to_hero := _flat(hero.global_position - boss.global_position)
	var dist := to_hero.length()
	# His heavy strike is coming: dash out of the cone (a good player does this ~75 % of the time).
	if hero.is_winding_up():
		if not _dodge_roll_done:
			_dodge_roll_done = true
			if _rng.randf() < 0.75:
				var side: Vector2 = to_hero.orthogonal().normalized() * (1.0 if _rng.randf() < 0.5 else -1.0)
				boss.aim_point = boss.global_position + (side - to_hero.normalized()) * Arena.PX
				boss.face_towards(boss.aim_point)
				boss.try_dash()
				boss.aim_point = hero.global_position
			elif dist < boss.slam_reach + boss.get_slam_radius():
				boss.try_slam()  # or punish it
	else:
		_dodge_roll_done = false
	boss.ai_move_input = to_hero.normalized() if dist > boss.slam_reach + 0.8 else Vector2.ZERO
	_reap_wait += delta
	if dist < boss.slam_reach + boss.get_slam_radius():
		if hero.can_be_executed() or hero.mark_count() >= 3.0 or _reap_wait > 3.5:
			if boss.can_slam():
				boss.try_slam()
				_reap_wait = 0.0
	if dist < 8.0:
		boss.try_fear_roar()
		boss.try_fire_rain()
		if dist < 5.0:
			boss.try_breath()
	_order_horde(hero)
	_shift_timer -= delta
	if _shift_timer <= 0.0:
		_shift_timer = 6.0
		var hc: HordeControl = _game.horde_control
		var gate := HordeControl.nearest_gate(hero.global_position)
		if gate != hc.chosen_gate:
			hc.shift_gates(gate)
	if _hordes_shot_taken != _game.round_number and _game.round_time > 10.0:
		_hordes_shot_taken = _game.round_number
		take_screenshot("round%d_fight" % _game.round_number)
	if _fight_shot_taken != _game.round_number and hero.can_be_executed() and dist < 5.0:
		_fight_shot_taken = _game.round_number
		take_screenshot("round%d_execute" % _game.round_number)


## Hunt duel bot: lava ahead of him, cleave when close, beam at mid range,
## slam when he is exhausted / down or carries marks, dash out of his heavy strike.
var _duel_lava_timer := 0.0


func _play_duel(boss: Boss, hero: Hero, delta: float) -> void:
	var to_hero := _flat(hero.global_position - boss.global_position)
	var dist := boss.edge_distance_to(hero)
	if hero.is_winding_up():
		if not _dodge_roll_done:
			_dodge_roll_done = true
			if _rng.randf() < 0.35:
				_game.horde_control.give_order("imp")
			elif _rng.randf() < 0.7:
				var side: Vector2 = to_hero.orthogonal().normalized() * (1.0 if _rng.randf() < 0.5 else -1.0)
				boss.aim_point = boss.global_position + (side - to_hero.normalized()) * Arena.PX
				boss.try_dash()
				boss.aim_point = hero.global_position
	else:
		_dodge_roll_done = false
	boss.ai_move_input = to_hero.normalized() if dist > 2.0 else Vector2.ZERO
	_duel_lava_timer -= delta
	if _duel_lava_timer <= 0.0 and dist < 9.0:
		_duel_lava_timer = 4.0
		boss.aim_point = hero.global_position + hero.velocity * 0.6
		boss.try_lava()
		boss.aim_point = hero.global_position
	if (hero.is_exhausted() or hero.is_staggered() or hero.mark_count() >= 4.0) and dist < 6.0:
		boss.try_ground_slam()
	elif dist < 3.2 and boss.can_slam() and _rng.randf() < delta * 5.0:
		boss.try_slam()
	elif dist < 7.5 and _rng.randf() < delta * 0.9:
		boss.use_slot(_rng.randi() % 3)
	if _hordes_shot_taken != _game.round_number and _game.round_time > 8.0:
		_hordes_shot_taken = _game.round_number
		take_screenshot("round%d_duel" % _game.round_number)
	if _fight_shot_taken != _game.round_number and (boss.is_beaming() or hero.is_exhausted()):
		_fight_shot_taken = _game.round_number
		take_screenshot("round%d_hunt" % _game.round_number)


# ---------------------------------------------------------------- Screens

func _on_round_screen_visibility() -> void:
	if not _game.round_screen.visible:
		return
	var round_number: int = _game.round_number
	await get_tree().create_timer(1.6, true, false, true).timeout
	await take_screenshot("round%d_altar" % round_number)
	if Features.duel_test_mode:
		for id in BossAttacks.ORDER:
			if _game.boss.buy_attack(id):
				_game.boss.equip_attack(id, round_number % 3)
				print("[autotest] bought attack ", id, " -> slots ", _game.boss.attack_slots)
				break
		_game.round_screen.open_arsenal()
		await get_tree().create_timer(0.4, true, false, true).timeout
		await take_screenshot("round%d_arsenal" % round_number)
		_game.round_screen.close_arsenal()
	var rounds_wanted := int(_args.get("rounds", "999"))
	if round_number >= rounds_wanted:
		print("[autotest] PASSED: won %d rounds. Counters: %s" % [round_number, _game.hero_counters])
		get_tree().quit()
		return
	# Prefer the favored family, then rare cards, so the test covers synergies and spells.
	var choice: Dictionary = _game.round_screen.current_choices[0]
	for c in _game.round_screen.current_choices:
		if c.get("tag", "") == _args.get("favor", "-"):
			choice = c
			break
		if c["rarity"] != "common":
			choice = c
	# Spend blood in the shop: buy what we can afford.
	for i in _game.shop_items.size():
		_game.buy_shop_item(i)
	print("[autotest] picking upgrade ", choice["title"])
	_game.round_screen.choose(choice["id"])


func _on_game_over_visibility() -> void:
	if not _game.game_over_screen.visible:
		return
	await get_tree().create_timer(0.3, true, false, true).timeout
	await take_screenshot("game_over")
	print("[autotest] GAME OVER after round %d. Label: %s" % [_game.round_number, _game.game_over_screen.rounds_label.text])
	get_tree().quit()


## A vector in pixels -> meters.
func _flat(v: Vector2) -> Vector2:
	return v / Arena.PX


func take_screenshot(shot_name: String) -> void:
	if _shot_dir == "":
		return
	var path := ProjectSettings.globalize_path("res://%s/%s.png" % [_shot_dir, shot_name])
	# Wait until the current frame is drawn, so the picture is never empty.
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[autotest] screenshot ", path)


## Horde bot: walk the sideline towards the gate nearest the hero, and give
## an order when a type has several demons close to him.
var _order_timer := 0.0

func _order_horde(hero) -> void:
	var hc: HordeControl = _game.horde_control
	_order_timer -= get_process_delta_time()
	if _order_timer > 0.0:
		return
	_order_timer = 1.0
	var close := {}
	for node in get_tree().get_nodes_in_group("minions"):
		var m := node as Minion
		if not m.is_dead and _flat(hero.global_position - m.global_position).length() < 8.0:
			close[m.minion_type] = close.get(m.minion_type, 0) + 1
	for t in MinionData.ORDER:
		if close.get(t, 0) >= (1 if t == "brute" else 3) and hc.can_order(t):
			var n := hc.give_order(t)
			if n > 0:
				print("[autotest] order %s -> %d demons (mana left %d)" % [HordeControl.ORDERS[t]["name"], n, _game.boss.mana])
			return
