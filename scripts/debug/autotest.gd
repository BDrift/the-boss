extends Node
## AUTOMATIC TEST - not part of the game.
## Only runs when the game is started with extra command line arguments, e.g.
##   godot --path . -- --autotest --rounds=6 --shots=test_output --speed=3
## A simple "bot" plays the boss (moves, slams, summons minions), picks upgrades,
## takes screenshots and prints a log, so the game can be checked without a
## person playing. Pressing F5 in Godot never starts this.
##
## Options:
##   --rounds=N     stop after N rounds have been won
##   --passive      the bot does nothing (to test the game over screen)
##   --favor=TYPE   summon mostly this minion type (skeleton/spider/golem/bat/none)
##   --speed=X      run the game X times faster
##   --shots=DIR    folder (inside the project) for screenshots
##   --quit_after=S quit after S seconds

var _args := {}
var _shot_dir := ""
var _time := 0.0
var _game: Node
var _summon_timer := 0.0
var _round_shot_taken := -1
var _fight_shot_taken := -1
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
	Engine.time_scale = float(_args.get("speed", "1"))
	_game = get_parent()
	print("[autotest] started with ", _args)
	if _args.has("autotest") and not _args.has("passive"):
		_game.boss.controlled_by_ai = true
	_game.round_screen.visibility_changed.connect(_on_round_screen_visibility)
	_game.game_over_screen.visibility_changed.connect(_on_game_over_visibility)


func _process(delta: float) -> void:
	_time += delta
	if _args.has("quit_after") and _time >= float(_args["quit_after"]):
		take_screenshot("final")
		get_tree().quit()
		return
	if _args.has("autotest") and not _args.has("passive") and not get_tree().paused:
		_play_boss(delta)


## Very simple boss bot: walk towards the hero, slam when he is in range,
## summon minions whenever there is mana.
func _play_boss(delta: float) -> void:
	var boss: Boss = _game.boss
	var hero: Hero = _game.hero
	if boss.is_dead or hero == null or not is_instance_valid(hero) or hero.is_dead:
		boss.ai_move_input = Vector2.ZERO
		return
	boss.aim_point = hero.global_position
	var to_hero := hero.global_position - boss.global_position
	var dist := Vector2(to_hero.x, to_hero.z).length()
	if dist > boss.slam_reach + 1.0:
		boss.ai_move_input = Vector2(to_hero.x, to_hero.z).normalized()
	else:
		boss.ai_move_input = Vector2.ZERO
	if dist < boss.slam_reach + boss.slam_radius:
		boss.try_slam()

	_summon_timer -= delta
	if _summon_timer <= 0.0:
		_summon_timer = 1.0
		var favor: String = _args.get("favor", "")
		var type: String
		if favor == "none":
			return
		if favor != "" and _rng.randf() < 0.75:
			type = favor
		else:
			type = MinionData.ORDER[_rng.randi_range(0, 3)]
		boss.try_summon(type)

	# A screenshot in the middle of each fight.
	if _fight_shot_taken != _game.round_number and hero.health < hero.max_health * 0.5:
		_fight_shot_taken = _game.round_number
		take_screenshot("round%d_fight" % _game.round_number)


func _on_round_screen_visibility() -> void:
	if not _game.round_screen.visible:
		return
	var round_number: int = _game.round_number
	await get_tree().create_timer(0.3, true, false, true).timeout
	take_screenshot("round%d_learned" % round_number)
	var rounds_wanted := int(_args.get("rounds", "999"))
	if round_number >= rounds_wanted:
		print("[autotest] PASSED: won %d rounds. Counters: %s" % [round_number, _game.hero_counters])
		get_tree().quit()
		return
	var choice: Dictionary = _game.round_screen.current_choices[0]
	print("[autotest] picking upgrade ", choice["title"])
	_game.round_screen.choose(choice["id"])


func _on_game_over_visibility() -> void:
	if not _game.game_over_screen.visible:
		return
	await get_tree().create_timer(0.3, true, false, true).timeout
	take_screenshot("game_over")
	print("[autotest] GAME OVER after round %d. Label: %s" % [_game.round_number, _game.game_over_screen.rounds_label.text])
	get_tree().quit()


func take_screenshot(shot_name: String) -> void:
	if _shot_dir == "":
		return
	var path := ProjectSettings.globalize_path("res://%s/%s.png" % [_shot_dir, shot_name])
	get_viewport().get_texture().get_image().save_png(path)
	print("[autotest] screenshot ", path)
