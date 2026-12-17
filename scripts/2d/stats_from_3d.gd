class_name StatsFrom3D
## Makes the 2D units use the SAME balance numbers as the 3D units.
## The 2D boss, hero and troops read their Inspector values (health, speed,
## damage, ranges, cooldowns...) straight from the 3D scenes:
##   scenes/boss.tscn, scenes/hero.tscn, scenes/minions/*.tscn
## So when you tweak a number in a 3D scene, the 2D game changes too.
## Distances stay in meters; the 2D scripts multiply them by Arena2D.PX.

static var _cache: Dictionary = {}


## Copies every exported value that exists in both the 3D scene's root
## and "target" (a 2D unit) onto "target".
static func copy(scene_path: String, target: Object) -> void:
	var values := _values_of(scene_path)
	for prop in target.get_property_list():
		if not (prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		if not (prop["usage"] & PROPERTY_USAGE_EDITOR):
			continue
		var prop_name: String = prop["name"]
		if values.has(prop_name):
			target.set(prop_name, values[prop_name])


static func _values_of(scene_path: String) -> Dictionary:
	if _cache.has(scene_path):
		return _cache[scene_path]
	var values := {}
	var scene: PackedScene = load(scene_path)
	if scene:
		var node := scene.instantiate()
		for prop in node.get_property_list():
			if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and prop["usage"] & PROPERTY_USAGE_EDITOR:
				values[prop["name"]] = node.get(prop["name"])
		node.free()
	_cache[scene_path] = values
	return values
