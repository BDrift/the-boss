class_name HeroCounters
## "THE HERO LEARNS" - the rules.
## The hero has a MEMORY of how you hurt him. After every round:
##   memory = memory * MEMORY_KEEP + (share of his damage from that source)
## So he remembers what you do MOST, and slowly FORGETS what you stop doing.
## Each source's memory gives a counter level (LEVEL_AT): spam imps round
## after round and his Holy Sword grows to level 3; switch to brutes and the
## sword fades while he starts learning the hammer. A MIXED army keeps every
## memory low, so he learns little.
## This file holds the rules and texts. The counters' effects are in hero.gd.

## Which counter the hero gets for each damage source.
const COUNTER_FOR_SOURCE := {
	"imp": "holy_sword",
	"minion": "antidote",
	"brute": "hammer",
	"gargoyle": "bow",
	"boss": "shield",
}

const INFO := {
	"holy_sword": {
		"name": "Holy Sword",
		"found": "he found a holy sword!",
		"effect": "Spin attack that hits everything around him.",
		"color": Color(1.0, 0.95, 0.5),
	},
	"antidote": {
		"name": "Antidote Amulet",
		"found": "he found an antidote amulet!",
		"effect": "Poison barely hurts him any more.",
		"color": Color(0.4, 1.0, 0.5),
	},
	"hammer": {
		"name": "Hammer",
		"found": "he found a hammer!",
		"effect": "Bonus damage against large enemies like brutes.",
		"color": Color(0.75, 0.75, 0.8),
	},
	"bow": {
		"name": "Bow",
		"found": "he found a bow!",
		"effect": "Shoots down flying enemies from a distance.",
		"color": Color(0.85, 0.6, 0.3),
	},
	"shield": {
		"name": "Shield",
		"found": "he found a shield!",
		"effect": "Blocks part of your slam damage and can parry (stuns you).",
		"color": Color(0.4, 0.6, 1.0),
	},
}

## How much of his memory stays from one round to the next (0.5 = half).
const MEMORY_KEEP := 0.5
## Memory needed for counter level 1, 2 and 3. One round where a source does
## 60 % of the damage = 0.6 memory = level 1. Only the same tactic for several
## rounds reaches level 3 (the most memory possible is 2.0).
const LEVEL_AT := [0.45, 0.95, 1.5]


## Updates the memory with this round's damage (source -> amount).
static func update_memory(memory: Dictionary, damage_totals: Dictionary) -> void:
	var total := 0.0
	for source in damage_totals:
		total += damage_totals[source]
	for source in COUNTER_FOR_SOURCE:
		var share: float = damage_totals.get(source, 0.0) / total if total > 0.0 else 0.0
		memory[source] = memory.get(source, 0.0) * MEMORY_KEEP + share


## Counter level for one memory value (0 = nothing learned).
static func level_for(memory_value: float) -> int:
	var level := 0
	for needed in LEVEL_AT:
		if memory_value >= needed:
			level += 1
	return level


## All counters the hero knows with this memory: counter name -> level.
static func counters_from_memory(memory: Dictionary) -> Dictionary:
	var counters := {}
	for source in memory:
		var level := level_for(memory[source])
		if level > 0:
			counters[COUNTER_FOR_SOURCE[source]] = level
	return counters


## 0..1: how close a memory value is to the top level (for bars).
static func memory_fill(memory_value: float) -> float:
	return clampf(memory_value / LEVEL_AT[LEVEL_AT.size() - 1], 0.0, 1.0)


## The source a counter is learned from ("holy_sword" -> "imp").
static func source_for(counter: String) -> String:
	for source in COUNTER_FOR_SOURCE:
		if COUNTER_FOR_SOURCE[source] == counter:
			return source
	return ""


## Short text used for the message on the round screen ("from your imps").
const SOURCE_PHRASE := {
	"imp": "your imps",
	"minion": "your minions' poison",
	"brute": "your brutes",
	"gargoyle": "your gargoyles",
	"boss": "your own attacks",
}


## Builds the big message shown between rounds, e.g.
## "The hero learned from your imps - he found a holy sword!"
static func learn_message(source: String, counter: String, new_level: int) -> String:
	var info: Dictionary = INFO[counter]
	if new_level <= 1:
		return "The hero learned from %s - %s" % [SOURCE_PHRASE[source], info["found"]]
	return "The hero learned from %s again - his %s is now level %d!" % [
		SOURCE_PHRASE[source], String(info["name"]).to_lower(), new_level]


## Message for a counter he forgot or that got weaker.
static func forget_message(counter: String, new_level: int) -> String:
	var source: String = source_for(counter)
	if new_level <= 0:
		return "He FORGOT his %s - you stopped relying on %s." % [String(INFO[counter]["name"]).to_lower(), SOURCE_PHRASE[source]]
	return "His %s got weaker (level %d) - he remembers %s less." % [
		String(INFO[counter]["name"]).to_lower(), new_level, SOURCE_PHRASE[source]]


## "Holy Sword II" style name.
static func level_name(counter: String, level: int) -> String:
	var roman := ["", "", " II", " III", " IV", " V", " VI", " VII", " VIII"]
	return String(INFO[counter]["name"]) + (roman[level] if level < roman.size() else " %d" % level)
