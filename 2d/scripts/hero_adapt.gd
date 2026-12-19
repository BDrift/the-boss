class_name HeroAdapt
## DUEL TEST: HOW THE HERO ADAPTS during the fight (see Features.duel_test_mode).
##
## Every attack you start is counted by type. Use the SAME one 3 times in a row
## (ADAPT_AFTER) and the hero adapts to it: he rolls away from it the moment you
## start it (no reaction delay, 95 % instead of 55 %) and changes his spacing.
## He never becomes immune: when he is out of stamina or cornered he can't roll.
## He remembers at most 3 adaptations (MAX_SLOTS); a 4th pushes the oldest out.
## They stay for the rest of the run (the hero remembers), F5 clears them.
##
## The actual behaviour changes are in hero.gd (look for has_adapted()).

const ADAPT_AFTER := 3
const MAX_SLOTS := 3

## Your attack types: "cleave" (left click 1-2), "smash" (left click 3rd hit),
## "slam" (right click), "beam" (Q), "spikes" (R), "dash" (Space), "imps" (Imp Rush). He counts the attacks you START, hit or miss.
const INFO := {
	"cleave": {
		"name": "Out of Reach",
		"short": "C",
		"from": "your Cleaves",
		"effect": "Keeps further away and rolls the moment you start a Cleave. Cut him off first.",
		"color": Color(1.0, 0.6, 0.4),
	},
	"smash": {
		"name": "Combo Reader",
		"short": "X",
		"from": "your Smash finishers",
		"effect": "Rolls out the moment the third hit of your combo starts. Stop at two hits.",
		"color": Color(1.0, 0.55, 0.9),
	},
	"spikes": {
		"name": "Light Feet",
		"short": "P",
		"from": "your Bone Spikes",
		"effect": "Rolls sideways off the spike line at once. Fire it where he will roll to.",
		"color": Color(0.9, 0.85, 0.7),
	},
	"slam": {
		"name": "Ground Sense",
		"short": "S",
		"from": "your Ground Slams",
		"effect": "Rolls out of the circle as soon as it appears. Slam where he has to roll TO.",
		"color": Color(1.0, 0.8, 0.35),
	},
	"beam": {
		"name": "Fire Dancer",
		"short": "B",
		"from": "your Fire Beams",
		"effect": "Circles faster and rolls through the beam at once. Pin him with lava first.",
		"color": Color(1.0, 0.45, 0.15),
	},
	"dash": {
		"name": "Bullfighter",
		"short": "D",
		"from": "your Dashes",
		"effect": "Rolls aside the instant you dash.",
		"color": Color(0.85, 0.5, 1.0),
	},
	"imps": {
		"name": "Swatter",
		"short": "I",
		"from": "your Imp Rushes",
		"effect": "Imps interrupt him less often. Time the Rush for his wind-up.",
		"color": Color(1.0, 0.5, 0.35),
	},
}


static func display_name(id: String) -> String:
	return INFO[id]["name"] if INFO.has(id) else id.capitalize()


static func color(id: String) -> Color:
	return INFO[id]["color"] if INFO.has(id) else Color.WHITE
