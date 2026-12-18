class_name TroopPortrait
extends SubViewportContainer
## A small live 3D picture of a figure for the menus (a "portrait").
## It shows the real model (models/trellis/<name>.tscn) slowly turning, lit
## from the front with a warm rim light, on a transparent background.
## Usage:  var p := TroopPortrait.new(); p.figure = "imp"; add_child(p)

## Which model to show: imp, minion, brute, gargoyle, hero or boss.
@export var figure: String = "imp"
## How fast it turns (radians per second). 0 = stands still facing you.
@export var turn_speed: float = 0.6
## Size of the picture in pixels.
@export var picture_size := Vector2i(180, 170)
## Background colour behind the figure (alpha 0 = see-through).
@export var background := Color(0, 0, 0, 0)

## How tall each figure is in meters (the same heights as in models/trellis/*.tscn),
## so the camera can frame it. Change these if you resize a model.
const HEIGHTS := {"imp": 1.2, "minion": 1.8, "brute": 2.85, "gargoyle": 1.6, "hero": 2.0, "boss": 4.5}

var _pivot: Node3D
var _camera: Camera3D


func _ready() -> void:
	# Keeps turning while the game is paused (the planning menu pauses it).
	process_mode = Node.PROCESS_MODE_ALWAYS
	stretch = true
	custom_minimum_size = picture_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport := SubViewport.new()
	viewport.size = picture_size
	viewport.own_world_3d = true
	viewport.transparent_bg = background.a < 1.0
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = background
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.45, 0.45)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	viewport.add_child(world_env)

	var key := DirectionalLight3D.new()
	key.light_energy = 1.3
	key.light_color = Color(1.0, 0.9, 0.8)
	key.rotation_degrees = Vector3(-30, 25, 0)
	viewport.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_energy = 2.2
	rim.light_color = Color(1.0, 0.35, 0.1)
	rim.rotation_degrees = Vector3(-10, 160, 0)
	viewport.add_child(rim)

	_pivot = Node3D.new()
	viewport.add_child(_pivot)
	var path := "res://models/trellis/%s.tscn" % figure
	var hover := 0.0
	if ResourceLoader.exists(path):
		var model: Node3D = load(path).instantiate()
		if "hover_height" in model:
			hover = model.hover_height
		# The portrait shows the figure itself, not its shadow blob.
		var blob := model.get_node_or_null("ShadowBlob")
		if blob:
			blob.queue_free()
		_pivot.add_child(model)

	_camera = Camera3D.new()
	_camera.fov = 30.0
	viewport.add_child(_camera)
	# Point the camera so the whole figure fits in the picture.
	var tall: float = HEIGHTS.get(figure, 1.8)
	var center := Vector3(0, hover + tall * 0.5, 0)
	var distance := tall * 0.52 / tan(deg_to_rad(_camera.fov * 0.5))
	_camera.position = center + Vector3(0, tall * 0.12, distance)
	_camera.look_at(center, Vector3.UP)


func _process(delta: float) -> void:
	if _pivot:
		_pivot.rotation.y += turn_speed * delta

