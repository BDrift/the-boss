class_name ChampionList
## ===================================================================
##  CHAMPIONS AND THE GOAL OF A RUN - ALL IN THIS FILE.
## ===================================================================
## A run is FINAL_ROUND rounds long. Beat the hero of the last round and you WIN.
## Some rounds bring a CHAMPION: a hero with a special trait (bigger, with a
## golden name). The last hero is the Chosen One, with two traits.
##
## Each trait: "name", "text" (shown in the planning menu) and the numbers
## hero.gd uses ("health", "damage", "speed", "attack_speed", "dodge",
## "cleave", "regen", "unstoppable"). Leave a number out to keep it normal.

const FINAL_ROUND := 12

## Round -> how many traits the hero gets (the champions).
const CHAMPION_ROUNDS := {4: 1, 8: 1, 12: 2}

## Extra health for the hero of the final round (on top of the traits).
const FINAL_HERO_HEALTH := 0.0

const TRAITS := {
	"juggernaut": {"name": "Juggernaut", "text": "+30% health. Can't be staggered or pushed away.", "health": 0.3, "unstoppable": true},
	"blademaster": {"name": "Blademaster", "text": "Moves 30% faster, attacks 30% faster, dodges more.", "speed": 0.3, "attack_speed": 0.3, "dodge": 0.2},
	"paladin": {"name": "Paladin", "text": "Heals 0.25% of his health every second.", "regen": 0.0025},
	"warlord": {"name": "Warlord", "text": "+25% damage and a much wider sword swing.", "damage": 0.25, "cleave": 0.5},
}

## Hero titles shown in the HUD and the planning menu.
static func hero_title(round_number: int, traits: Array) -> String:
	if round_number >= FINAL_ROUND:
		return "THE CHOSEN ONE"
	if traits.size() > 0:
		return "CHAMPION: " + String(TRAITS[traits[0]]["name"]).to_upper()
	return "Hero"


## Picks the traits for a round (different ones than the earlier champions where possible).
static func pick_traits(round_number: int, used: Array) -> Array:
	var count: int = CHAMPION_ROUNDS.get(round_number, 0)
	var pool: Array = TRAITS.keys().filter(func(t): return not used.has(t))
	if pool.size() < count:
		pool = TRAITS.keys()
	pool.shuffle()
	return pool.slice(0, count)


## ------------------------------------------------------------------
## HERO CLASSES. Round 1 is always a Knight; after that every hero is a random class.
##   "health"     extra health (0.1 = +10 %)
##   "speed"      extra move speed
##   "innate"     counters he is born with (they don't take one of his 3 slots)
##   the special attacks are in hero.gd (look for hero_class)
const CLASSES := {
	"knight": {"name": "Knight", "text": "Sword and armor. LUNGE: dashes through the horde, cutting everything in his way."},
	"ranger": {"name": "Ranger", "text": "Born with a bow: shoots flyers and anything else at range. Fast, but less health.", "health": -0.15, "speed": 0.15, "innate": {"bow": 1}},
	"cleric": {"name": "Cleric", "text": "HOLY NOVA: every few seconds a burst of light heals him and blasts the demons around him away."},
	"berserker": {"name": "Berserker", "text": "+10% health. Below half health he goes BERSERK: +50% damage and much faster swings.", "health": 0.1},
}


static func pick_class(round_number: int) -> String:
	if round_number <= 1:
		return "knight"
	var keys := CLASSES.keys()
	return keys[randi() % keys.size()]
