class_name HeroAdapt
## DUEL TEST: HOW THE HERO ADAPTS during the fight (see Features.duel_test_mode).
##
## Every attack you land is counted by type. Use the SAME type 3 times in a row
## (ADAPT_AFTER) and the hero adapts to it: he changes his TIMING and SPACING.
## He never becomes immune - a different attack, or a feint, still works.
## He remembers at most 3 adaptations (MAX_SLOTS); a 4th pushes the oldest out.
## They stay for the rest of the run (the hero remembers), F5 clears them.
##
## The actual behaviour changes are in hero.gd (look for has_adapted()).

const ADAPT_AFTER := 3
const MAX_SLOTS := 3

## Your attack types: "reap" (left click), "heavy" (Heavy Break, right click),
## "dash" (Demon Dash that hits him), "imps" (Imp Rush hits).
const INFO := {
	"reap": {
		"name": "Riposte Rhythm",
		"short": "R",
		"from": "your fast Reaps",
		"effect": "Raises his guard sooner against Reaps, keeps a step away, and answers the 2nd Reap in a row with a quick riposte.",
		"color": Color(0.55, 0.75, 1.0),
	},
	"heavy": {
		"name": "Read the Wind-up",
		"short": "W",
		"from": "your Heavy Breaks",
		"effect": "Often sidesteps a Heavy Break wind-up and lunges back. Feint with a Reap first.",
		"color": Color(1.0, 0.8, 0.35),
	},
	"dash": {
		"name": "Broken Cadence",
		"short": "C",
		"from": "your dash strikes",
		"effect": "Varies the timing of his heavy strike and swings it wider. Wait for the swing, then go.",
		"color": Color(0.85, 0.5, 1.0),
	},
	"imps": {
		"name": "Swatter",
		"short": "S",
		"from": "your Imp Rushes",
		"effect": "Imps interrupt him less often, and he sweeps them away faster. Time the Rush for his wind-up.",
		"color": Color(1.0, 0.5, 0.35),
	},
}


static func display_name(id: String) -> String:
	return INFO[id]["name"] if INFO.has(id) else id.capitalize()


static func color(id: String) -> Color:
	return INFO[id]["color"] if INFO.has(id) else Color.WHITE
