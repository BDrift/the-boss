extends Node
## AUTOMATIC TEST - not part of the game.
## Only runs when the game is started with extra command line arguments, e.g.
##   godot --path . -- --autotest --rounds=6 --shots=test_output --speed=2
## A simple "bot" plays: it buys an army, waits until the rage is full, jumps in,
## fights with the boss, picks upgrades, takes screenshots and prints a log.
## Pressing F5 in Godot never starts this.
##
## Options:
##   --rounds=N     stop after N rounds have been won
##   --passive      the boss does nothing after jumping in (to test game over)
##   --speed=X      run the game X times faster
##   --shots=DIR    folder (inside the project) for screenshots
##   --quit_after=S quit after S seconds
##   --give=a,b     start with these upgrades (ids from upgrade_list.gd)
##   --start_round=N  start the run at round N (e.g. 5 = an elite round, 12 = the Champion)
##   --unlock_all   act as if every Throne Room unlock is bought
##   --oath=N       play with Hero's Oath N
##   --hero_type=T  duel: always this hero type (knight, archer, priest)
##   --attacks=a,b  duel: start with these boss attacks in the slots (boss_attacks.gd)
##   --war_items=a,b  duel: start with these War Table items (ids from war_table_list.gd DUEL)

var _args := {}
var _shot_dir := ""
var _time := 0.0
var _game: Node
var _summon_timer := 0.0
var _hordes_shot_taken := -1
var _fight_shot_taken := -1
var _planned_round := -1
var _hordes_round := -1
var _hordes_start := 0.0
var _jump_round := -1
var _last_log := 0
## Screenshots of the boss's attacks, taken once per run just after they land.
var _claw_shot_taken := false
var _slam_shot_taken := false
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
	if _args.has("hero_type"):
		_game.forced_hero_type = _args["hero_type"]
	if _args.has("attacks"):
		for attack in String(_args["attacks"]).split(","):
			_game.boss.attack_slots.append(attack)
	if _args.has("war_items"):
		for id in String(_args["war_items"]).split(","):
			for item in WarTableList.DUEL:
				if item["id"] == id:
					_game.boss.add_upgrade(item)
	if _args.has("give"):
		for id in String(_args["give"]).split(","):
			Upgrades.apply(id, _game.boss)
	if _args.has("autotest"):
		_game.boss.controlled_by_ai = true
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
	var plan = _game.planning_screen
	# Buy War Table items until about 20% of the mana is left for the boss fight.
	var keep: float = _game.boss.max_mana * 0.2
	for i in plan.offers.size():
		if _game.boss.mana - plan.price_of(plan.offers[i]) >= keep:
			plan.buy(i)
	print("[autotest] bought: ", plan.bought_this_round)
	# Let the menu animations finish before the screenshot.
	await get_tree().create_timer(0.9, true, false, true).timeout
	await take_screenshot("round%d_planning" % _game.round_number)
	plan.confirm()


# ---------------------------------------------------------------- Hordes

func _watch_hordes() -> void:
	if _hordes_round != _game.round_number:
		_hordes_round = _game.round_number
		_hordes_start = _time
		_last_log = 0
	var hero: Hero = _game.hero
	if not is_instance_valid(hero) or hero.is_dead:
		return
	# Balance log every 10 seconds of horde.
	var wm_log: WaveManager = _game.wave_manager
	if int(wm_log.time_running / 10.0) > _last_log:
		_last_log = int(wm_log.time_running / 10.0)
		print("[autotest]   %ds: hero %d / %d (%s), demons alive %d (brutes %d), rage %d, pooled %d, fps %d, cpu process %.1f ms, physics %.1f ms, draw calls %d" % [
			int(wm_log.time_running), hero.health, hero.max_health, hero.state,
			Minion.all_alive(get_tree()).size(), _game.wave_manager._brutes_alive(), _game.boss.rage, DemonPool.waiting_count(),
			Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	# Play the normal form like a player would: gather demons, walk them to
	# the hero, stand still so they attack, roar, shove, stay away when he hunts.
	var boss: Boss = _game.boss
	var to_hero := hero.global_position - boss.global_position
	to_hero.y = 0.0
	var dist := to_hero.length()
	var dir := Vector2(to_hero.x, to_hero.z).normalized()
	if hero.state == "hunting":
		# He is coming: run away from him (through the horde).
		boss.ai_move_input = -dir
	elif dist > 8.0:
		boss.ai_move_input = dir
	elif dist < 4.0:
		boss.ai_move_input = -dir
	else:
		boss.ai_move_input = Vector2.ZERO
	if dist < 9.0 and Minion.near(get_tree(), boss.global_position, boss.command_radius).size() >= 8:
		boss.try_command_roar()
	if dist < boss.shove_range + 1.5:
		boss.aim_point = hero.global_position
		boss.try_shove()
	if _rng.randf() < 0.004:
		boss.try_sacrifice()
	if wm_log.time_running > 20.0:
		boss.try_war_drums()
	if _rng.randf() < 0.002:
		wm_log.cycle_gate()
	# Screenshot when the horde has reached the hero (8+ troops close to him).
	if _hordes_shot_taken != _game.round_number:
		var close := 0
		for minion in get_tree().get_nodes_in_group("minions"):
			if minion.global_position.distance_to(hero.global_position) < 6.0:
				close += 1
		if close >= 8:
			_hordes_shot_taken = _game.round_number
			await get_tree().create_timer(1.0).timeout
			take_screenshot("round%d_hordes" % _game.round_number)
	# Jump in as soon as the rage meter is full (a screenshot of the
	# "RAGE FULL" moment first).
	if _game.boss.is_rage_full() and _jump_round != _game.round_number:
		_jump_round = _game.round_number
		var wm: WaveManager = _game.wave_manager
		print("[autotest] rage full after %.1f s. Hero health %d / %d. %d packs, %d demons" % [
			wm.time_running, hero.health, hero.max_health, wm.packs_sent, wm.troops_sent])
		await take_screenshot("round%d_rage_full" % _game.round_number)
		_game.transform_boss()


# ---------------------------------------------------------------- Boss fight

## Very simple boss bot: walk towards the hero, claw and slam when he is in range,
## summon troops with leftover mana.
func _play_boss(delta: float) -> void:
	var boss: Boss = _game.boss
	var hero: Hero = _game.hero
	if boss.is_dead or not boss.in_arena or hero == null or not is_instance_valid(hero) or hero.is_dead:
		boss.ai_move_input = Vector2.ZERO
		return
	boss.aim_point = hero.global_position
	var to_hero := hero.global_position - boss.global_position
	var dist := Vector2(to_hero.x, to_hero.z).length()
	if DuelSettings.enabled():
		_play_duel(delta, boss, hero, dist, to_hero)
		return
	boss.ai_move_input = Vector2(to_hero.x, to_hero.z).normalized() if dist > boss.claw_range - 0.8 else Vector2.ZERO
	# The slam (big, slow) when it is ready, otherwise the fast claws.
	if dist < boss.slam_reach + boss.get_slam_radius() * 0.8 and boss.can_slam():
		boss.try_slam()
		if not _slam_shot_taken:
			_slam_shot_taken = true
			_shot_later("boss_slam", boss.slam_windup + 0.08)
	elif dist < boss.claw_range and boss.can_claw():
		boss.try_claw()
		if not _claw_shot_taken and boss.claw_side_used() < 0.0:
			_claw_shot_taken = true
			_shot_later("boss_claw", boss.claw_windup + 0.05)
	if dist < 8.0:
		boss.try_fear_roar()
		boss.try_fire_rain()
	_summon_timer -= delta
	if _summon_timer <= 0.0:
		_summon_timer = 1.5
		boss.try_summon(MinionData.ORDER[_rng.randi_range(0, 3)])
	if _fight_shot_taken != _game.round_number and hero.health < hero.max_health * 0.25:
		_fight_shot_taken = _game.round_number
		take_screenshot("round%d_boss" % _game.round_number)


## Duel test bot: step out of his red warnings (dash when it is close), dash
## through holy rings, break sigils, punish when he is OPEN (with the bought
## attacks too), lure him into a brute, and repeat moves so he adapts.
var _duel_plan: Array[String] = ["slash", "slash", "slash", "break", "slash", "break", "break", "break", "slash", "dash", "dash", "dash", "slash"]
var _duel_step: int = 0
var _duel_log: int = 0
var _adapt_shot: bool = false
var _brute_shot: bool = false
var _punish_shot: bool = false
var _enraged_shot: bool = false
var _sigil_shot: bool = false
var _seen_punish: float = -10.0
var _attack_shots: Dictionary = {}
var _boss_attack_shots: Dictionary = {}
func _play_duel(_delta: float, boss: Boss, hero: Hero, dist: float, to_hero: Vector3) -> void:
	var duel := DuelSettings.current()
	var type := hero.hero_type
	if int(_game.wave_manager.time_running / 10.0) > _duel_log:
		_duel_log = int(_game.wave_manager.time_running / 10.0)
		print("[autotest]   duel %ds: %s hero %d / %d (phase %d, state '%s', stance '%s', open %s, reads '%s'), boss %d / %d, demons %d (brutes %d), last moves %s, slots %s, fps %d" % [
			int(_game.wave_manager.time_running), type, hero.health, hero.max_health, hero.duel_phase, hero.state, hero.stance,
			hero.is_open(), hero.read_dodge, boss.health, boss.max_health, Minion.all_alive(get_tree()).size(),
			_game.wave_manager._brutes_alive(), boss.action_history, boss.attack_slots, Engine.get_frames_per_second()])
	if hero.stance != "" and not _adapt_shot:
		_adapt_shot = true
		print("[autotest] hero adapted: ", hero.stance)
	if hero.last_brute_open_time > 0.0 and not _brute_shot:
		_brute_shot = true
		print("[autotest] a brute opened the hero up")
	if hero.last_punish_time > _seen_punish:
		_seen_punish = hero.last_punish_time
		if not _punish_shot:
			_punish_shot = true
			print("[autotest] punish hit")
			take_screenshot("%s_punish" % type)
	if hero.duel_phase >= 3 and not _enraged_shot:
		_enraged_shot = true
		print("[autotest] hero ENRAGED")
		_shot_later("%s_enraged" % type, 0.15)
	# A screenshot of every attack the first time he uses it.
	var kind := hero._windup_kind
	if hero._windup_left > 0.0 and not _attack_shots.has(kind) and kind not in ["counter", "riposte", "overhead", "strike", "lunge"]:
		_attack_shots[kind] = true
		print("[autotest] hero attack: ", kind)
		var delay := {"holy_ring": hero._windup_left + 0.35, "arrow_rain": hero._windup_left * 0.6, "light_rain": hero._windup_left * 0.6,
			"heal_sigil": hero._windup_left + 0.4, "shield_throw": hero._windup_left + 0.35}.get(kind, minf(0.3, hero._windup_left * 0.6)) as float
		_shot_later("%s_attack_%s" % [type, kind], delay)

	var flat := Vector2(to_hero.x, to_hero.z)
	# 0) A holy ring is coming: dash THROUGH it just before it reaches you.
	for ring in get_tree().get_nodes_in_group("holy_ring"):
		var d := Vector2(boss.global_position.x - ring.global_position.x, boss.global_position.z - ring.global_position.z).length()
		if d > ring.radius and d - ring.radius < 1.0 + duel.ring_speed * 0.05 and boss.can_use_move("dash"):
			boss.ai_move_input = flat.normalized()
			boss.try_dash_parry()
			return
	# 1) He winds up an attack: get out of the red area.
	var zones := HeroMoves.danger_zones(hero)
	if hero._windup_left > 0.0 or hero._leap_left > 0.0 or hero._dash_left > 0.0:
		var threat: Array = []
		var best := 999.0
		for zone in zones:
			var c: Vector3 = zone[0]
			var gap := Vector2(boss.global_position.x - c.x, boss.global_position.z - c.z).length() - float(zone[1]) - boss.body_radius
			if gap < 0.8 and gap < best:
				best = gap
				threat = zone
		if threat.size() > 0:
			var c: Vector3 = threat[0]
			var out := Vector2(boss.global_position.x - c.x, boss.global_position.z - c.z).normalized()
			boss.ai_move_input = (out + Vector2(-out.y, out.x) * 0.5).normalized()
			if (hero._windup_left < 0.3 or hero._dash_left > 0.0) and boss.can_use_move("dash"):
				boss.try_dash_parry()
		else:
			boss.ai_move_input = Vector2.ZERO
			# Far from danger: interrupt him with the wing gust if we have it.
			for interrupt in ["wing_gust", "blood_whip"]:
				if dist < duel.wing_gust_range and boss.attack_slots.has(interrupt) and _rng.randf() < 0.05:
					_use_attack(boss, interrupt)
		return
	# 2) A healing sigil: break it.
	var sigil := get_tree().get_first_node_in_group("hero_sigil") as Unit
	if sigil and not sigil.is_dead and not hero.is_open():
		if not _sigil_shot:
			_sigil_shot = true
			take_screenshot("%s_sigil" % type)
		var to_sigil := sigil.global_position - boss.global_position
		boss.aim_point = sigil.global_position
		var sd := Vector2(to_sigil.x, to_sigil.z).length()
		boss.ai_move_input = Vector2(to_sigil.x, to_sigil.z).normalized() if sd > duel.slash_range - 0.8 else Vector2.ZERO
		if sd < duel.slash_range and boss.can_use_move("slash"):
			boss.try_fast_slash()
		return
	# 3) He is OPEN: go in and hit (bought attacks first).
	if hero.is_open():
		boss.ai_move_input = flat.normalized() if dist > duel.slash_range - 0.8 else Vector2.ZERO
		for attack in boss.attack_slots:
			var reach := {"fire_breath": duel.fire_breath_range - 1.0, "horn_charge": duel.horn_charge_distance - 1.0,
				"earthquake": duel.earthquake_radius - 0.5, "wing_gust": 0.0, "blood_whip": 0.0,
				"shadow_step": duel.shadow_step_range, "demon_roar": 20.0, "hellfire_pillars": 7.0,
				"soul_chains": duel.chains_range - 1.0}.get(attack, 5.0) as float
			if dist < reach and boss.can_use_attack(attack):
				_use_attack(boss, attack)
				return
		var move: String = _duel_plan[_duel_step % _duel_plan.size()]
		if move == "dash":
			# Never dash at an open hero: hit him.
			move = "slash"
			_duel_step += 1
		var reach2 := duel.slash_range if move == "slash" else duel.break_radius * 1.4
		if dist <= reach2 and boss.can_use_move(move):
			match move:
				"slash": boss.try_fast_slash()
				"break": boss.try_heavy_break()
				"dash": boss.try_dash_parry()
			_duel_step += 1
		return
	# 4) He is walking: close in on archers, otherwise keep some distance and
	#    stand behind a brute so he walks into it. Sometimes poke (he blocks).
	var brute: Minion = null
	for m in Minion.all_alive(get_tree()):
		if m.is_large:
			brute = m
	var goal := hero.global_position - to_hero.normalized() * (2.5 if type == "archer" else 5.5)
	if brute and type != "archer":
		var behind := brute.global_position - hero.global_position
		behind.y = 0.0
		goal = brute.global_position + behind.normalized() * 3.0
	var to_goal := goal - boss.global_position
	boss.ai_move_input = Vector2(to_goal.x, to_goal.z).normalized() if to_goal.length() > 0.8 else Vector2.ZERO
	if dist < duel.fire_breath_range - 1.0 and boss.attack_slots.has("fire_breath") and boss.can_use_attack("fire_breath"):
		_use_attack(boss, "fire_breath")
		return
	var plan_move: String = _duel_plan[_duel_step % _duel_plan.size()]
	if plan_move == "dash" and boss.can_use_move("dash") and _rng.randf() < 0.02:
		boss.try_dash_parry()
		_duel_step += 1
	elif dist < duel.slash_range and boss.can_use_move("slash") and _rng.randf() < 0.05:
		boss.try_fast_slash()


func _use_attack(boss: Boss, attack: String) -> void:
	if not boss.can_use_attack(attack):
		return
	BossAttacks.use(boss, attack)
	if not _boss_attack_shots.has(attack):
		_boss_attack_shots[attack] = true
		print("[autotest] boss attack: ", attack)
		var delay := {"fire_breath": 0.7, "horn_charge": 0.45, "earthquake": 0.68, "wing_gust": 0.3, "blood_whip": 0.25,
			"shadow_step": 0.2, "demon_roar": 0.3, "hellfire_pillars": 0.62, "soul_chains": 0.3}.get(attack, 0.4) as float
		_shot_later("boss_%s" % attack, delay)


# ---------------------------------------------------------------- Screens

func _on_round_screen_visibility() -> void:
	if not _game.round_screen.visible:
		return
	var round_number: int = _game.round_number
	await get_tree().create_timer(1.0, true, false, true).timeout
	await take_screenshot("round%d_learned" % round_number)
	var rounds_wanted := int(_args.get("rounds", "999"))
	if round_number >= rounds_wanted:
		print("[autotest] PASSED: won %d rounds. Counters: %s" % [round_number, _game.hero_counters])
		get_tree().quit()
		return
	# Prefer spells and rare upgrades so the test covers them.
	var choice: Dictionary = _game.round_screen.current_choices[0]
	for c in _game.round_screen.current_choices:
		if c["rarity"] != "common":
			choice = c
	print("[autotest] picking upgrade ", choice["title"])
	_game.round_screen.choose(choice["id"])


func _on_game_over_visibility() -> void:
	if not _game.game_over_screen.visible:
		return
	await get_tree().create_timer(0.3, true, false, true).timeout
	await take_screenshot("game_over")
	print("[autotest] GAME OVER after round %d. Label: %s" % [_game.round_number, _game.game_over_screen.rounds_label.text])
	get_tree().quit()


## Takes a screenshot after "seconds" of game time.
func _shot_later(shot_name: String, seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
	take_screenshot(shot_name)


func take_screenshot(shot_name: String) -> void:
	if _shot_dir == "":
		return
	var path := ProjectSettings.globalize_path("res://%s/%s.png" % [_shot_dir, shot_name])
	# Wait until the current frame is drawn, so the picture is never empty.
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[autotest] screenshot ", path)
