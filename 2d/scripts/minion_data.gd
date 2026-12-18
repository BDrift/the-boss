class_name MinionData
## The list of minions the boss can send: name, mana cost, how many appear
## per pack, and which scene to spawn. Packs are big on purpose: a round
## should throw 30-40 troops at the hero (Brotato-style hordes). The fighting stats (health, speed, damage) are set
## on each minion scene in scenes/minions/ (select the root node, look in the Inspector).

## The order here is the order of the keys and buttons: 1 = imp, 2 = minion, ...
## (only these four can be summoned by the boss; the newer demons only come in the horde,
## from the round in "unlock_round").
const ORDER: Array[String] = ["imp", "minion", "brute", "gargoyle"]

const INFO := {
	"imp": {
		"name": "Imp",
		"plural": "Imps",
		"cost": 12.0,
		"count": 6,
		"scene": "res://scenes/minions/imp.tscn",
		"color": Color(1.0, 0.45, 0.3),
		"text": "SWARM: small and cheap, comes 6 at a time. Hits harder the more imps are around it.",
	},
	"minion": {
		"name": "Minion",
		"plural": "Minions",
		"cost": 15.0,
		"count": 3,
		"scene": "res://scenes/minions/minion.tscn",
		"color": Color(0.55, 0.95, 0.35),
		"text": "GUARD: comes 3 at a time. Poison claws. Troops near a minion take 25% less damage.",
	},
	"brute": {
		"name": "Brute",
		"plural": "Brutes",
		"cost": 25.0,
		"count": 1,
		"scene": "res://scenes/minions/brute.tscn",
		"color": Color(1.0, 0.65, 0.2),
		"text": "BRUISER: huge, slow and tough. The hero must fight it. Its hits knock him away and stagger him.",
	},
	"gargoyle": {
		"name": "Gargoyle",
		"plural": "Gargoyles",
		"cost": 15.0,
		"count": 3,
		"scene": "res://scenes/minions/gargoyle.tscn",
		"color": Color(0.65, 0.6, 1.0),
		"text": "DIVER: flies, comes 3 at a time. Circles the hero and dives in for big hits. Hard to hit without a bow.",
	},
	"hellhound": {
		"name": "Hellhound",
		"plural": "Hellhounds",
		"cost": 15.0,
		"count": 4,
		"unlock_round": 3,
		"scene": "res://scenes/minions/hellhound.tscn",
		"color": Color(1.0, 0.55, 0.3),
		"text": "CHARGER: fast beasts in packs of 4. They run at the hero and charge into him for double damage.",
	},
	"spitter": {
		"name": "Fire Spitter",
		"plural": "Fire Spitters",
		"cost": 18.0,
		"count": 3,
		"unlock_round": 5,
		"scene": "res://scenes/minions/spitter.tscn",
		"color": Color(1.0, 0.75, 0.35),
		"text": "RANGED: keeps its distance and throws fireballs. The hero has to chase them down.",
	},
	"bloater": {
		"name": "Bloater",
		"plural": "Bloaters",
		"cost": 22.0,
		"count": 2,
		"unlock_round": 7,
		"scene": "res://scenes/minions/bloater.tscn",
		"color": Color(0.65, 1.0, 0.45),
		"text": "BOMBER: waddles up to the hero and explodes. It also explodes when he kills it.",
	},
	"shade": {
		"name": "Shade",
		"plural": "Shades",
		"cost": 18.0,
		"count": 3,
		"unlock_round": 9,
		"scene": "res://scenes/minions/shade.tscn",
		"color": Color(0.6, 0.45, 1.0),
		"text": "BLINK: vanishes and appears right next to the hero to strike from behind.",
	},
}

## Every demon in the game (the four you can summon, and the ones that only come in the horde).
static func all_types() -> Array:
	return INFO.keys()


## Which round a demon starts to show up in the horde (1 = from the start).
static func unlock_round(troop_type: String) -> int:
	return INFO[troop_type].get("unlock_round", 1)


## Human readable name for any damage source, including "boss".
static func display_name(source: String) -> String:
	if source == "boss":
		return "The Boss"
	if INFO.has(source):
		return INFO[source]["name"]
	return source.capitalize()
