extends Node2D
## The props of the arena (pillars, torches, throne, skeletons...), as pictures rendered from
## the 3D props. They stand in the same places as in the 3D arena (scenes/arena.tscn in the 3D
## project). Pictures and places come from res://sprites/props/props.json, made by the Blender
## script tools/sprites/render_sprites.py. Purely visual: units walk through them, like in 3D.
##
## This node sits inside "Units" and has Y Sort on, so figures walk in front of and behind props.

const LAYOUT := "res://sprites/props/props.json"


func _ready() -> void:
	y_sort_enabled = true
	var text := FileAccess.get_file_as_string(LAYOUT)
	var data = JSON.parse_string(text) if text != "" else null
	if not data is Dictionary:
		return
	var scale_factor := Arena.PX / float(data.get("ppm", 80))
	var sprites: Dictionary = data["sprites"]
	for place in data["layout"]:
		var file := String(place["sprite"])
		var texture := load("res://sprites/props/" + file) as Texture2D
		if texture == null or not sprites.has(file):
			continue
		var anchor: Array = sprites[file]["anchor"]
		var sprite := Sprite2D.new()
		sprite.name = String(place["name"])
		sprite.texture = texture
		sprite.centered = false
		sprite.offset = -Vector2(anchor[0], anchor[1])
		sprite.scale = Vector2.ONE * scale_factor
		sprite.position = Vector2(place["position"][0], place["position"][1]) * Arena.PX
		add_child(sprite)
