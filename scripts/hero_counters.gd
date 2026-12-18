class_name HeroCounters
## "THE HERO REMEMBERS" - the rules.
## The hero has a MEMORY of how you hurt him. After every round:
##   memory = memory * MEMORY_KEEP + (share of his damage from that source)
## So he remembers what you do MOST, and slowly FORGETS what you stop doing.
##
## What he remembers becomes a HABIT: he changes how he FIGHTS. A habit is
## never a plain resistance. Every habit also opens a CHANCE for you
## (see "chance" below), so a clever player can turn it against him.
## He keeps at most MAX_HABITS habits at once (the ones he remembers best),
## so you can always read what he will do.
## Habit levels 1-3 come from how strong the memory is (LEVEL_AT).
## The habits' actual behaviour is in hero.gd (look for has_counter).

## Which habit the hero learns from each damage source.
const COUNTER_FOR_SOURCE := {
	"imp": "whirlwind",
	"minion": "guard_breaker",
	"brute": "brute_wary",
	"gargoyle": "eyes_up",
	"boss": "boss_hunter",
}

const INFO := {
	"whirlwind": {
		"name": "Whirlwind",
		"found": "he learned the WHIRLWIND!",
		"effect": "When demons crowd him he spins and hits everything around him.",
		"chance": "After every spin he is EXHAUSTED for a moment: strike then!",
		"color": Color(1.0, 0.95, 0.5),
	},
	"guard_breaker": {
		"name": "Guard Breaker",
		"found": "he learned to break your guards!",
		"effect": "He goes for your minions first.",
		"chance": "Minions draw him in: let brutes and gargoyles hit him while he is busy.",
		"color": Color(0.4, 1.0, 0.5),
	},
	"brute_wary": {
		"name": "Brute Wary",
		"found": "he became wary of brutes!",
		"effect": "He backs away from brutes and sidesteps their charges.",
		"chance": "Brutes can HERD him: walk them behind him to push him into your swarm.",
		"color": Color(0.75, 0.75, 0.8),
	},
	"eyes_up": {
		"name": "Eyes Up",
		"found": "he learned to watch the sky!",
		"effect": "He shoots gargoyles with his bow.",
		"chance": "While he aims up he is LOOKING UP: demons on the ground hit him harder.",
		"color": Color(0.85, 0.6, 0.3),
	},
	"boss_hunter": {
		"name": "Boss Hunter",
		"found": "he swore to HUNT you!",
		"effect": "He comes for you from further away, and every time you roar.",
		"chance": "While he HUNTS you he ignores your demons: lead him through the horde!",
		"color": Color(1.0, 0.45, 0.35),
	},
}

## Short text used for the message on the round screen ("from your imps").
const SOURCE_PHRASE := {
	"imp": "your imps",
	"minion": "your minions",
	"brute": "your brutes",
	"gargoyle": "your gargoyles",
	"boss": "your own attacks",
}

## How much of his memory stays from one round to the next (0.5 = half).
const MEMORY_KEEP := 0.5
## Memory needed for habit level 1, 2 and 3. One round where a source does
## 60 % of the damage = 0.6 memory = level 1. Only the same tactic for several
## rounds reaches level 3 (the most memory possible is 2.0).
const LEVEL_AT := [0.45, 0.95, 1.5]
## He keeps only this many habits at once (the ones he remembers best).
const MAX_HABITS := 2


## Updates the memory with this round's damage (source -> amount).
static func update_memory(memory: Dictionary, damage_totals: Dictionary) -> void:
	var total := 0.0
	for source in damage_totals:
		total += damage_totals[source]
	for source in COUNTER_FOR_SOURCE:
		var share: float = damage_totals.get(source, 0.0) / total if total > 0.0 else 0.0
		memory[source] = memory.get(source, 0.0) * MEMORY_KEEP + share


## Habit level for one memory value (0 = nothing learned).
static func level_for(memory_value: float) -> int:
	var level := 0
	for needed in LEVEL_AT:
		if memory_value >= needed:
			level += 1
	return level


## The habits the hero has with this memory: habit name -> level.
## Only the MAX_HABITS he remembers best.
static func counters_from_memory(memory: Dictionary) -> Dictionary:
	var sources := memory.keys().filter(func(s): return level_for(memory[s]) > 0)
	sources.sort_custom(func(a, b): return memory[a] > memory[b])
	var counters := {}
	for i in mini(sources.size(), MAX_HABITS):
		counters[COUNTER_FOR_SOURCE[sources[i]]] = level_for(memory[sources[i]])
	return counters


## 0..1: how close a memory value is to the top level (for bars).
static func memory_fill(memory_value: float) -> float:
	return clampf(memory_value / LEVEL_AT[LEVEL_AT.size() - 1], 0.0, 1.0)


## The source a habit is learned from ("whirlwind" -> "imp").
static func source_for(counter: String) -> String:
	for source in COUNTER_FOR_SOURCE:
		if COUNTER_FOR_SOURCE[source] == counter:
			return source
	return ""


## Builds the message shown between rounds, e.g.
## "He remembers your imps - he learned the WHIRLWIND!"
static func learn_message(source: String, counter: String, new_level: int) -> String:
	var info: Dictionary = INFO[counter]
	if new_level <= 1:
		return "He remembers %s - %s" % [SOURCE_PHRASE[source], info["found"]]
	return "He remembers %s even better - %s is now level %d!" % [
		SOURCE_PHRASE[source], info["name"], new_level]


## Message for a habit he dropped or that got weaker.
static func forget_message(counter: String, new_level: int) -> String:
	var source: String = source_for(counter)
	if new_level <= 0:
		return "He FORGOT %s - you stopped relying on %s." % [INFO[counter]["name"], SOURCE_PHRASE[source]]
	return "His %s got weaker (level %d) - he remembers %s less." % [
		INFO[counter]["name"], new_level, SOURCE_PHRASE[source]]


## "Whirlwind II" style name.
static func level_name(counter: String, level: int) -> String:
	var roman := ["", "", " II", " III", " IV", " V", " VI", " VII", " VIII"]
	return String(INFO[counter]["name"]) + (roman[level] if level < roman.size() else " %d" % level)
