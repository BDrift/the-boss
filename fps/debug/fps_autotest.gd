extends Node
## Optional self-test for the dungeon shooter. Only runs when started with:
##   Godot_v4.8-stable_win64_console.exe --path . res://fps/fps_main.tscn -- --fps-autotest
## It walks through the level, wakes the demons, shoots, calls the boss, dies
## and restarts, saving screenshots to test_output/fps_*.png.

var game: FpsGame
var _log: Array = []


func _ready() -> void:
	game = get_parent() as FpsGame
	_run.call_deferred()


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test_output"))
	img.save_png("res://test_output/fps_%s.png" % file)
	print("[AUTOTEST] shot ", file)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _aim_at(p: Vector3) -> void:
	var pl := game.player
	var d := p - pl.head.global_position
	pl.rotation.y = atan2(-d.x, -d.z)
	pl.set("_pitch", atan2(d.y, Vector2(d.x, d.z).length()))


func _fire() -> void:
	game.player.set("_fire_cd", 0.0)
	game.player.try_fire()


func _run() -> void:
	var pl := game.player
	await _wait(2.0)
	await _shot("01_start")
	# Corridor towards the torch hall.
	pl.global_position = FpsLevel.cell_center(Vector2i(10, 32))
	pl.rotation.y = -PI * 0.5
	await _wait(1.0)
	await _shot("02_corridor")
	# Torch hall: aim at a demon and shoot.
	pl.global_position = game.level.room_point("torch_hall", 0.1, 0.5)
	await _wait(0.5)
	var target: FpsDemon = null
	for d in game.demons.get_children():
		if d is FpsDemon and d.kind == "minion" and d.global_position.distance_to(pl.global_position) < 30:
			target = d
	if target:
		_aim_at(target.global_position + Vector3.UP * 1.2)
	await _wait(0.2)
	_fire()
	await _wait(0.03)
	await _shot("03_muzzle_flash")
	await _wait(1.0)
	if target and is_instance_valid(target):
		_aim_at(target.global_position + Vector3.UP * 1.2)
		_fire()
	await _wait(0.6)
	await _shot("04_after_shots")
	print("[AUTOTEST] states: ", _states())
	# Let demons chase for a few seconds (god mode).
	pl.max_health = 100000
	pl.health = 100000
	game.make_noise(pl.global_position, 200.0)
	await _wait(4.0)
	print("[AUTOTEST] after noise: ", _states())
	var near := _nearest()
	if near:
		_aim_at(near.global_position + Vector3.UP * 1.0)
	await _wait(0.1)
	await _shot("05_chased")
	print("[AUTOTEST] fps: ", Engine.get_frames_per_second())
	# Reload test
	pl.mag = 1
	pl.start_reload()
	await _wait(0.8)
	await _shot("06_reload")
	await _wait(2.5)
	print("[AUTOTEST] mag after reload: ", pl.mag, " reserve ", pl.reserve)
	# Boss wave in the ritual chamber.
	game.set("_queue", ["boss"])
	game.set("_intermission_left", -1.0)
	for d in game.demons.get_children():
		d.queue_free()
	game.wave = 6
	pl.global_position = game.level.room_point("ritual", 0.5, 0.6)
	pl.rotation.y = 0.0
	pl.set("_pitch", 0.2)
	await _wait(3.5)
	await _shot("07_boss")
	for i in 4:
		var b := _nearest()
		if b:
			_aim_at(b.global_position + Vector3.UP * 2.5)
		_fire()
		await _wait(0.05)
		if i == 0:
			await _shot("08_boss_flash")
		await _wait(0.6)
	print("[AUTOTEST] boss hp: ", _nearest().hp if _nearest() else -1.0)
	print("[AUTOTEST] fps: ", Engine.get_frames_per_second())
	# Kill a demon for the ragdoll
	var rd: FpsDemon = game._spawn("minion", pl.global_position - pl.global_basis.z * 4.0, false)
	await _wait(0.3)
	rd.take_hit(140.0, rd.global_position + Vector3.UP * 1.2, -pl.global_basis.z, 9, false)
	var b2 := _nearest()
	if b2:
		b2.take_hit(99999.0, b2.global_position + Vector3.UP * 2.0, -pl.global_basis.z, 9, false)
	await _wait(1.2)
	for c in get_tree().get_nodes_in_group("fps_corpse"):
		print("[AUTOTEST] corpse ", c.global_position, " children ", c.get_children().map(func(n): return n.name), " player ", pl.global_position)
	await _shot("09_ragdoll")
	pl.max_health = 100
	pl.take_damage(100001, pl.global_position + Vector3.FORWARD)
	await _wait(2.5)
	await _shot("10_game_over")
	print("[AUTOTEST] done")
	get_tree().quit()


func _nearest() -> FpsDemon:
	var best: FpsDemon = null
	var bd := INF
	for d in game.demons.get_children():
		if d is FpsDemon and d.state != FpsDemon.State.DEAD and not d.is_queued_for_deletion():
			var dist: float = d.global_position.distance_to(game.player.global_position)
			if dist < bd:
				bd = dist
				best = d
	return best


func _states() -> String:
	var s := ""
	for d in game.demons.get_children():
		if d is FpsDemon:
			s += "%s:%s(%.0f) " % [d.kind, FpsDemon.State.keys()[d.state], d.hp]
	return s
