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
	match _game.phase:
		_game.Phase.HORDES:
			_watch_hordes()
		_game.Phase.BOSS:
			if not _args.has("passive"):
				_play_boss(delta)


# ---------------------------------------------------------------- Planning

func _on_planning_visibility() -> void:
	if not _game.planning_screen.visible or _planned_round == _game.round_number:
		return
	_planned_round = _game.round_number
	await get_tree().create_timer(0.3, true, false, true).timeout
	await take_screenshot("round%d_planning" % _game.round_number)
	_game.planning_screen.confirm()


# ---------------------------------------------------------------- Hordes

func _watch_hordes() -> void:
	var hero = _game.hero
	if not is_instance_valid(hero) or hero.is_dead:
		return
	_order_horde(hero)
	# Screenshot when the horde has reached the hero (8+ troops close to him).
	if _hordes_shot_taken != _game.round_number:
		var close := 0
		for minion in get_tree().get_nodes_in_group("minions"):
			if _flat(hero.global_position - minion.global_position).length() < 6.0:
				close += 1
		if close >= 8:
			_hordes_shot_taken = _game.round_number
			await get_tree().create_timer(1.0).timeout
			take_screenshot("round%d_hordes" % _game.round_number)
	# The game jumps in by itself when the horde time is up. Jump in early if the hero is almost dead.

	if hero.health < hero.max_health * 0.15:
		print("[autotest] jumping in early (hero almost dead). Hero health %d / %d" % [hero.health, hero.max_health])
		_game.jump_in(hero.global_position + Vector2(0, 2.5 * Arena.PX))


# ---------------------------------------------------------------- Boss fight

## Very simple boss bot: walk towards the hero, slam when he is in range,
## summon troops with leftover mana.
func _play_boss(delta: float) -> void:
	var boss = _game.boss
	var hero = _game.hero
	if boss.is_dead or not boss.in_arena or hero == null or not is_instance_valid(hero) or hero.is_dead:
		boss.ai_move_input = Vector2.ZERO
		return
	boss.aim_point = hero.global_position
	var to_hero := _flat(hero.global_position - boss.global_position)
	var dist := to_hero.length()
	boss.ai_move_input = to_hero.normalized() if dist > boss.slam_reach + 1.0 else Vector2.ZERO
	if dist < boss.slam_reach + boss.get_slam_radius():
		boss.try_slam()
	if dist < 8.0:
		boss.try_fear_roar()
		boss.try_fire_rain()
		boss.try_breath()
	if dist > 4.0 and dist < 7.0:
		boss.try_dash()
	_summon_timer -= delta
	if _summon_timer <= 0.0:
		_summon_timer = 1.5
		boss.try_summon(MinionData.ORDER[_rng.randi_range(0, 3)])
	if _fight_shot_taken != _game.round_number and hero.health < hero.max_health * 0.25:
		_fight_shot_taken = _game.round_number
		take_screenshot("round%d_boss" % _game.round_number)


# ---------------------------------------------------------------- Screens

func _on_round_screen_visibility() -> void:
	if not _game.round_screen.visible:
		return
	var round_number: int = _game.round_number
	await get_tree().create_timer(0.3, true, false, true).timeout
	await take_screenshot("round%d_learned" % round_number)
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
	var best_gate := 0
	var best := INF
	for i in Arena.GATES.size():
		var d: float = hero.global_position.distance_to(Arena.to_px(Arena.GATES[i]))
		if d < best:
			best = d
			best_gate = i
	var to_gate: Vector2 = Arena.to_px(Arena.GATES[best_gate]) - _game.boss.global_position
	hc.ai_move_input = to_gate.normalized() if to_gate.length() > 2.0 * Arena.PX else Vector2.ZERO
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
