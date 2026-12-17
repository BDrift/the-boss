extends Node3D
## MODEL PREVIEW - a small tool scene, not part of the game.
## Open scenes/debug/model_preview.tscn and press F6 to see all models side
## by side with the game's lighting. Handy when you import your own models.
## (With "-- --shot=path.png" on the command line it saves a screenshot and quits.)

const MODELS := [
	"res://models/trellis/hero.tscn",
	"res://models/trellis/imp.tscn",
	"res://models/trellis/minion.tscn",
	"res://models/trellis/brute.tscn",
	"res://models/trellis/gargoyle.tscn",
	"res://models/trellis/boss.tscn",
]


func _ready() -> void:
	var shot := ""
	var only := -1
	var yaw := 0.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
		if arg.begins_with("--only="):
			only = int(arg.trim_prefix("--only="))
		if arg.begins_with("--yaw="):
			yaw = float(arg.trim_prefix("--yaw="))
	var x := -7.5
	var spacing := [2.0, 1.8, 2.3, 3.2, 3.0, 4.0]
	for i in MODELS.size():
		if only >= 0 and i != only:
			continue
		var model: Node3D = load(MODELS[i]).instantiate()
		add_child(model)
		model.position = Vector3(x if only < 0 else 0.0, 0, 0)
		model.rotation_degrees.y = yaw
		x += spacing[i]
	if only >= 0:
		var heights: Array[float] = [2.2, 1.6, 2.0, 3.4, 3.2, 4.8]
		var height: float = heights[only]
		$Camera3D.position = Vector3(0, height * 0.9, height * 1.5)
		$Camera3D.look_at(Vector3(0, height * 0.45, 0))
	if shot != "":
		await get_tree().create_timer(0.6).timeout
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()
