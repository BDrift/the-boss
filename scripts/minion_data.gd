class_name MinionData
## The list of minions the boss can summon: name, mana cost, how many appear,
## and which scene to spawn. The fighting stats (health, speed, damage) are set
## on each minion scene in scenes/minions/ (select the root node, look in the Inspector).

## The order here is the order of the keys: 1 = skeleton, 2 = spider, ...
const ORDER: Array[String] = ["skeleton", "spider", "golem", "bat"]

const INFO := {
	"skeleton": {
		"name": "Skeleton",
		"cost": 15.0,
		"count": 3,
		"scene": "res://scenes/minions/skeleton.tscn",
		"color": Color(0.92, 0.9, 0.8),
	},
	"spider": {
		"name": "Spider",
		"cost": 20.0,
		"count": 1,
		"scene": "res://scenes/minions/spider.tscn",
		"color": Color(0.45, 0.85, 0.2),
	},
	"golem": {
		"name": "Golem",
		"cost": 50.0,
		"count": 1,
		"scene": "res://scenes/minions/golem.tscn",
		"color": Color(0.6, 0.5, 0.4),
	},
	"bat": {
		"name": "Bat",
		"cost": 15.0,
		"count": 1,
		"scene": "res://scenes/minions/bat.tscn",
		"color": Color(0.6, 0.3, 0.85),
	},
}


## Human readable name for any damage source, including "boss".
static func display_name(source: String) -> String:
	if source == "boss":
		return "The Boss"
	if INFO.has(source):
		return INFO[source]["name"]
	return source.capitalize()
