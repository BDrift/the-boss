class_name MinionData
## The list of demons in the horde: name, mana cost (for summoning them yourself
## in the boss fight), how many appear per pack, how often they show up in the
## horde ("weight": bigger = more often), and which scene to spawn. Packs are big on purpose: a round
## should throw 30-40 troops at the hero (Brotato-style hordes). The fighting stats (health, speed, damage) are set
## on each minion scene in scenes/minions/ (select the root node, look in the Inspector).

## The order here is the order of the keys and buttons: 1 = imp, 2 = minion, ...
const ORDER: Array[String] = ["imp", "minion", "brute", "gargoyle"]

const INFO := {
	"imp": {
		"name": "Imp",
		"plural": "Imps",
		"cost": 12.0,
		"count": 6,
		"scene": "res://scenes/minions/imp.tscn",
		"weight": 50,
		"color": Color(1.0, 0.45, 0.3),
		"text": "SWARM: small and cheap, comes 6 at a time. Hits harder the more imps are around it.",
	},
	"minion": {
		"name": "Minion",
		"plural": "Minions",
		"cost": 15.0,
		"count": 3,
		"scene": "res://scenes/minions/minion.tscn",
		"weight": 25,
		"color": Color(0.55, 0.95, 0.35),
		"text": "GUARD: comes 3 at a time. Poison claws. Troops near a minion take 25% less damage.",
	},
	"brute": {
		"name": "Brute",
		"plural": "Brutes",
		"cost": 25.0,
		"count": 1,
		"scene": "res://scenes/minions/brute.tscn",
		"weight": 10,
		"color": Color(1.0, 0.65, 0.2),
		"text": "BRUISER: huge, slow and tough. The hero must fight it. Its hits knock him away and stagger him.",
	},
	"gargoyle": {
		"name": "Gargoyle",
		"plural": "Gargoyles",
		"cost": 15.0,
		"count": 3,
		"scene": "res://scenes/minions/gargoyle.tscn",
		"weight": 15,
		"color": Color(0.65, 0.6, 1.0),
		"text": "DIVER: flies, comes 3 at a time. Circles the hero and dives in for big hits. Hard to hit without a bow.",
	},
}


## Human readable name for any damage source, including "boss".
static func display_name(source: String) -> String:
	if source == "boss":
		return "The Boss"
	if INFO.has(source):
		return INFO[source]["name"]
	return source.capitalize()
