class_name ProgressionList
## ===================================================================
##  BETWEEN RUNS ("The Throne Room") - ALL IN THIS FILE.
## ===================================================================
## A run is RUN_ROUNDS rounds. When the run ends (the boss falls, or you
## beat the last hero) you earn GOLD. In the main menu, in the Throne Room,
## you spend gold on two kinds of things that stay forever:
##
##   PERKS    small, steady bonuses with a few levels (ALL below).
##   UNLOCKS  new OPTIONS for every later run: new cards, a new gate, a new
##            order. Bought once. (UNLOCKS below.)
##
## After your first won run the HERO'S OATH opens (OATHS below): optional
## harder runs for more gold. Each oath level adds its rule on top of the
## ones before it.

## How many rounds a run has. Beat the hero of the last round and you WIN.
const RUN_ROUNDS := 12
## Every this many rounds is an ELITE round: the hero brings ONE companion.
const ELITE_EVERY := 5

## Gold earned when the run ends: per round won, per counter the hero had
## to learn (you made him work for it!), and a bonus for winning the run.
const GOLD_PER_ROUND := 10
const GOLD_PER_HERO_COUNTER := 3
const GOLD_FOR_WIN := 60

## Each perk is one line { ... }:
##   "id"     A unique name (no spaces).
##   "horde_only"  true = it only works in the horde game; the Throne Room
##            marks it while the duel test is ON (data/duel_settings.tres).
##   "title"  Name shown in the Throne Room.
##   "text"   Description. {v} is replaced by "value".
##   "stat"   Which bonus it adds to. Same names as in upgrade_list.gd, plus:
##              upgrade_choices  extra upgrade cards to choose from
##              rerolls          free rerolls of the upgrade cards per run
##   "value"  How much each level adds.
##   "costs"  Gold needed for each level. [10, 25, 50] = 3 levels.
const ALL := [
	{"id": "hoard", "title": "Dragon's Hoard", "text": "+{v} mana every round.", "stat": "mana_budget", "value": 10, "costs": [15, 30, 50, 80]},
	{"id": "demon_hide", "title": "Demon Hide", "text": "Boss max health +{v}%.", "stat": "boss_health", "value": 8, "costs": [15, 30, 50, 80]},
	{"id": "brutal_strength", "title": "Brutal Strength", "text": "Ground slam damage +{v}%.", "stat": "slam_damage", "value": 8, "costs": [15, 30, 50, 80]},
	{"id": "dark_legion", "title": "Dark Legion", "text": "ALL troops get +{v}% health.", "stat": "troop_health", "value": 8, "costs": [20, 40, 70]},
	{"id": "imp_breeder", "horde_only": true, "title": "Imp Breeder", "text": "Each imp pack brings +{v} imps.", "stat": "imp_count", "value": 2, "costs": [40]},
	{"id": "brute_pact", "horde_only": true, "title": "Brute Pact", "text": "Brutes cost {v}% less mana.", "stat": "brute_cost", "value": 10, "costs": [25, 50]},
	{"id": "fire_born", "title": "Fire-Born", "text": "Start every run with the Fire Rain spell.", "stat": "spell_fire_rain", "value": 1, "costs": [60]},
	{"id": "dread_lord", "title": "Dread Lord", "text": "Start every run with the Fear Roar spell.", "stat": "spell_fear_roar", "value": 1, "costs": [60]},
	{"id": "fate_weaver", "title": "Fate Weaver", "text": "+{v} free reroll of the upgrade cards per run.", "stat": "rerolls", "value": 1, "costs": [20, 45, 80]},
	{"id": "wide_choice", "title": "Wide Choice", "text": "Choose between +{v} more upgrade card.", "stat": "upgrade_choices", "value": 1, "costs": [75]},
	{"id": "extra_wave", "horde_only": true, "title": "Horde Master", "text": "The horde pours in {v}% faster.", "stat": "spawn_rate", "value": 8, "costs": [40, 90]},
]

## Unlocks: bought once, they add a new option to every later run.
## The game asks Progress.is_unlocked("id") where the option lives:
##   forbidden_tomes  upgrades.gd (rule-breaker cards)
##   blood_evolution  upgrades.gd (evolution cards)
##   crown_of_ashes   upgrades.gd (legendary cards)
##   hell_portal      wave_manager.gd (a 5th gate in the middle)
##   war_drums        boss.gd (R: every demon charges at once)
const UNLOCKS := [
	{"id": "forbidden_tomes", "title": "Forbidden Tomes", "text": "RULE-BREAKER cards can appear. They change how a demon works once you own the right card tags.", "cost": 30, "color": Color(1.0, 0.3, 0.55)},
	{"id": "war_drums", "horde_only": true, "title": "War Drums", "text": "New order (R): EVERY demon on the field charges the hero at once. Long cooldown.", "cost": 35, "color": Color(1.0, 0.55, 0.2)},
	{"id": "blood_evolution", "title": "Blood Evolution", "text": "EVOLUTION cards can appear. Max out a demon's line of cards and it evolves.", "cost": 50, "color": Color(0.4, 1.0, 0.5)},
	{"id": "hell_portal", "horde_only": true, "title": "Hell Portal", "text": "A fifth spawn gate opens in the MIDDLE of the arena (Tab to choose it).", "cost": 55, "color": Color(1.0, 0.25, 0.1)},
	{"id": "crown_of_ashes", "title": "Crown of Ashes", "text": "LEGENDARY cards can appear from round 5.", "cost": 80, "color": Color(1.0, 0.8, 0.25)},
]

## The Hero's Oath: harder runs, opened by winning a run. Oath N uses the rules
## of oath 1..N together. Beat oath N to open oath N+1.
## Each rule has a "stat" the game reads with Progress.oath_value("stat"):
##   hero_health     +% hero health
##   hero_damage     +% hero damage
##   companion_power +% companion health, healing and arrow damage
##   boss_heal       +% to the boss's heal between rounds (negative = less)
##   hero_potions    extra potions the hero can drink per round
const OATHS := [
	{"title": "Oath of Steel", "text": "The hero has +20% health.", "stat": "hero_health", "value": 20},
	{"title": "Oath of the Blade", "text": "The hero deals +15% damage.", "stat": "hero_damage", "value": 15},
	{"title": "Oath of Fellowship", "text": "Companions are 50% stronger.", "stat": "companion_power", "value": 50},
	{"title": "Oath of Attrition", "text": "Your boss heals only half as much between rounds.", "stat": "boss_heal", "value": -50},
	{"title": "Oath of the Last Stand", "text": "The hero carries one extra potion.", "stat": "hero_potions", "value": 1},
]
## Extra gold per oath level (0.25 = +25 % per level).
const GOLD_PER_OATH := 0.25
