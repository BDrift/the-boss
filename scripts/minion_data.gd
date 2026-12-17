class_name MinionData
## The list of minions the boss can send: name, mana cost, how many appear,
## and which scene to spawn. The fighting stats (health, speed, damage) are set
## on each minion scene in scenes/minions/ (select the root node, look in the Inspector).

## The order here is the order of the keys and buttons: 1 = imp, 2 = minion, ...
const ORDER: Array[String] = ["imp", "minion", "brute", "gargoyle"]

const INFO := {
	"imp": {
		"name": "Imp",
		"plural": "Imps",
		"cost": 15.0,
		"count": 3,
		"scene": "res://scenes/minions/imp.tscn",
		"color": Color(1.0, 0.45, 0.3),
		"text": "Small and cheap. Comes in groups of 3.",
	},
	"minion": {
		"name": "Minion",
		"plural": "Minions",
		"cost": 20.0,
		"count": 1,
		"scene": "res://scenes/minions/minion.tscn",
		"color": Color(0.55, 0.95, 0.35),
		"text": "Medium. Poison claws hurt over time.",
	},
	"brute": {
		"name": "Brute",
		"plural": "Brutes",
		"cost": 50.0,
		"count": 1,
		"scene": "res://scenes/minions/brute.tscn",
		"color": Color(1.0, 0.65, 0.2),
		"text": "Huge, slow and tough. The hero must fight it.",
	},
	"gargoyle": {
		"name": "Gargoyle",
		"plural": "Gargoyles",
		"cost": 20.0,
		"count": 1,
		"scene": "res://scenes/minions/gargoyle.tscn",
		"color": Color(0.65, 0.6, 1.0),
		"text": "Fast and flying. Hard to hit without a bow.",
	},
}


## Human readable name for any damage source, including "boss".
static func display_name(source: String) -> String:
	if source == "boss":
		return "The Boss"
	if INFO.has(source):
		return INFO[source]["name"]
	return source.capitalize()
