class_name ProgressionList
## ===================================================================
##  PERMANENT UNLOCKS ("The Dark Altar") - ALL IN THIS FILE.
## ===================================================================
## After every game over you earn SOULS. In the main menu you spend souls on
## perks that stay forever and make every new run a bit stronger.
##
## Each perk is one line { ... }:
##   "id"     A unique name (no spaces).
##   "title"  Name shown in the altar.
##   "text"   Description. {v} is replaced by "value".
##   "stat"   Which bonus it adds to. Same names as in upgrade_list.gd, plus:
##              upgrade_choices  extra upgrade cards to choose from
##              rerolls          times per run you can reroll the upgrade cards
##   "value"  How much each level adds.
##   "costs"  Souls needed for each level. [10, 25, 50] = 3 levels.

## Souls earned at game over: per round survived, plus a bonus for each
## counter the hero had learned (you made him work for it!).
const SOULS_PER_ROUND := 10
const SOULS_PER_HERO_COUNTER := 3
## Bonus souls for winning a run (beating the Chosen One in the last round).
const SOULS_FOR_VICTORY := 60

## HUNT DUEL (Features.duel_test_mode): these perks only work in the horde game (no mana,
## no orders, no horde, no Fire Rain / Fear Roar). The Dark Altar shows them greyed out under
## "Horde mode only" in the duel and you can't buy them there; levels you own are kept.
const DUEL_OFF := ["hoard", "imp_breeder", "brute_pact", "extra_wave", "war_drums",
	"hound_master", "fire_pit", "rot_vats", "shadow_door", "fire_born", "dread_lord"]

const ALL := [
	{"id": "hoard", "title": "Dragon's Hoard", "text": "+{v} mana for the boss fight.", "stat": "mana_budget", "value": 10, "costs": [15, 30, 50, 80]},
	{"id": "demon_hide", "title": "Demon Hide", "text": "Boss max health +{v}%.", "stat": "boss_health", "value": 8, "costs": [15, 30, 50, 80]},
	{"id": "brutal_strength", "title": "Brutal Strength", "text": "Reap damage +{v}%.", "duel_text": "All your attacks deal +{v}% damage.", "stat": "slam_damage", "value": 8, "costs": [15, 30, 50, 80]},
	{"id": "dark_legion", "title": "Dark Legion", "text": "ALL troops get +{v}% health.", "stat": "troop_health", "value": 8, "costs": [20, 40, 70]},
	{"id": "imp_breeder", "title": "Imp Breeder", "text": "Each imp pack brings +{v} imps.", "stat": "imp_count", "value": 2, "costs": [40]},
	{"id": "brute_pact", "title": "Brute Pact", "text": "Brutes cost {v}% less mana.", "stat": "brute_cost", "value": 10, "costs": [25, 50]},
	{"id": "fire_born", "title": "Fire-Born", "text": "Start every run with the Fire Rain spell (Q).", "stat": "spell_fire_rain", "value": 1, "costs": [60]},
	{"id": "dread_lord", "title": "Dread Lord", "text": "Start every run with the Fear Roar spell (E).", "stat": "spell_fear_roar", "value": 1, "costs": [60]},
	{"id": "fate_weaver", "title": "Fate Weaver", "text": "+{v} reroll of the upgrade cards per run.", "stat": "rerolls", "value": 1, "costs": [20, 45, 80]},
	{"id": "wide_choice", "title": "Wide Choice", "text": "Choose between +{v} more upgrade card.", "stat": "upgrade_choices", "value": 1, "costs": [75]},
	{"id": "extra_wave", "title": "Horde Master", "text": "The horde comes {v}% faster.", "stat": "horde_rate", "value": 10, "costs": [40, 90]},
	# --- New demons earlier, blood, orders and chests ---
	{"id": "hound_master", "title": "Hound Master", "text": "Hellhounds join your horde from round 1.", "stat": "unlock_hellhound", "value": 1, "costs": [50]},
	{"id": "fire_pit", "title": "Fire Pit", "text": "Fire Spitters join your horde from round 2.", "stat": "unlock_spitter", "value": 1, "costs": [70]},
	{"id": "rot_vats", "title": "Rot Vats", "text": "Bloaters join your horde from round 3.", "stat": "unlock_bloater", "value": 1, "costs": [90]},
	{"id": "shadow_door", "title": "Shadow Door", "text": "Shades join your horde from round 4.", "stat": "unlock_shade", "value": 1, "costs": [110]},
	{"id": "blood_tithe", "title": "Blood Tithe", "text": "+{v}% blood from dying demons.", "stat": "blood_gain", "value": 20, "costs": [20, 45, 80]},
	{"id": "war_drums", "title": "War Drums", "text": "Orders cost {v}% less mana.", "stat": "order_cost", "value": 10, "costs": [25, 55]},
	{"id": "lucky_chest", "title": "Lucky Chest", "text": "The free chest card is a rare card more often.", "stat": "chest_luck", "value": 1, "costs": [35, 70]},
]
