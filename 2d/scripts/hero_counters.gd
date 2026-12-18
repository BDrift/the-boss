class_name HeroCounters
## "THE HERO LEARNS" - the rules.
## After every round, the hero gets a counter against whatever damaged him most.
## This file only holds the data (which counter beats which damage source,
## names and messages). The counters' actual effects are in hero.gd.
##
## Counters stack: once learned, they stay for the rest of the game.
## Learning the same counter again makes it one level stronger.

## The hero carries at most this many counters. Learning a new one makes him
## DROP the oldest, so switching tactics pays off and he never "runs out".
const MAX_CARRIED := 3
## A counter never goes above this level (learning it again then makes him a Veteran).
const MAX_LEVEL := 3
## He only learns a counter when one source did at least this share of the damage.
## Spread your damage out and he just gets a bit tougher instead (Veteran, see hero.gd).
const LEARN_SHARE := 0.25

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


## "Holy Sword II" style name.
static func level_name(counter: String, level: int) -> String:
	var roman := ["", "", " II", " III", " IV", " V", " VI", " VII", " VIII"]
	return String(INFO[counter]["name"]) + (roman[level] if level < roman.size() else " %d" % level)
