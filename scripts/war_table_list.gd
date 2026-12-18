class_name WarTableList
## ===================================================================
##  THE WAR TABLE (the shop before every round) - ALL ITEMS ARE HERE.
## ===================================================================
## You don't choose how many demons come: the horde never stops. Instead you
## spend mana here to SHAPE the horde: more of one demon type, a faster
## stream, more elites, stronger demons. Bought items last the whole run.
## Unspent mana is kept for the boss fight (summoning with keys 1-4).
##
## Each item is one line { ... }:
##   "id"      A unique name (no spaces). Never use the same id twice.
##   "title"   Name shown on the card.
##   "text"    Description. {v} is replaced by "value".
##   "rarity"  "common", "rare" or "epic" (rarer = offered less often).
##   "stat"    Which bonus it adds to (same names as in upgrade_list.gd, plus
##             <type>_weight, spawn_rate and elite_chance, see the bottom).
##   "value"   How much it adds every time you buy it.
##   "price"   Mana it costs the first time. Every time you buy it again it
##             costs PRICE_GROWTH more (0.3 = +30 %).
##   "max"     How many times you can buy it in one run.
##   "figure"  (optional) Which model the card shows (imp, minion, brute,
##             gargoyle, boss). Default: boss.

## How much more an item costs every time you have bought it (0.3 = +30 %).
const PRICE_GROWTH := 0.3
## Every round prices go up a little (0.05 = +5 % per round after the first).
const PRICE_PER_ROUND := 0.05
## Cards on the table, and what a reroll costs (it gets dearer each time).
const OFFERS := 4
const REROLL_PRICE := 6
const REROLL_PRICE_STEP := 4

const ALL := [
	# ---------------------------------------------------------------- The mix (which demons come)
	{"id": "wt_imp_den", "title": "Imp Den", "text": "Imps come {v}% more often.", "rarity": "common", "stat": "imp_weight", "value": 50, "price": 18, "max": 5, "figure": "imp"},
	{"id": "wt_barracks", "title": "Barracks", "text": "Minions come {v}% more often.", "rarity": "common", "stat": "minion_weight", "value": 50, "price": 18, "max": 5, "figure": "minion"},
	{"id": "wt_brute_pit", "title": "Brute Pit", "text": "Brutes come {v}% more often (they stay rare).", "rarity": "common", "stat": "brute_weight", "value": 30, "price": 22, "max": 3, "figure": "brute"},
	{"id": "wt_roost", "title": "Gargoyle Roost", "text": "Gargoyles come {v}% more often.", "rarity": "common", "stat": "gargoyle_weight", "value": 50, "price": 18, "max": 5, "figure": "gargoyle"},
	# ---------------------------------------------------------------- The stream
	{"id": "wt_blood_drums", "title": "Blood Drums", "text": "The horde pours in {v}% faster.", "rarity": "rare", "stat": "spawn_rate", "value": 12, "price": 35, "max": 4},
	{"id": "wt_elite_banner", "title": "Elite Banner", "text": "+{v}% chance that a demon is a golden ELITE.", "rarity": "rare", "stat": "elite_chance", "value": 4, "price": 40, "max": 4},
	{"id": "wt_imp_brood", "title": "Imp Brood", "text": "Each imp pack brings +{v} imps.", "rarity": "rare", "stat": "imp_count", "value": 2, "price": 30, "max": 3, "figure": "imp"},
	{"id": "wt_gargoyle_flock", "title": "Gargoyle Flock", "text": "Each gargoyle pack brings +{v} gargoyle.", "rarity": "rare", "stat": "gargoyle_count", "value": 1, "price": 30, "max": 2, "figure": "gargoyle"},
	# ---------------------------------------------------------------- Stronger demons
	{"id": "wt_whetstones", "title": "Whetstones", "text": "ALL demons deal +{v}% damage.", "rarity": "common", "stat": "troop_damage", "value": 8, "price": 26, "max": 6},
	{"id": "wt_thick_skins", "title": "Thick Skins", "text": "ALL demons get +{v}% health.", "rarity": "common", "stat": "troop_health", "value": 10, "price": 26, "max": 6},
	{"id": "wt_venom_vats", "title": "Venom Vats", "text": "Minion poison +{v}%.", "rarity": "common", "stat": "minion_poison", "value": 20, "price": 16, "max": 5, "figure": "minion"},
	{"id": "wt_iron_collars", "title": "Iron Collars", "text": "Brutes get +{v}% health.", "rarity": "common", "stat": "brute_health", "value": 20, "price": 16, "max": 5, "figure": "brute"},
	{"id": "wt_stone_talons", "title": "Stone Talons", "text": "Gargoyles deal +{v}% damage.", "rarity": "common", "stat": "gargoyle_damage", "value": 20, "price": 16, "max": 5, "figure": "gargoyle"},
	{"id": "wt_imp_fangs", "title": "Imp Fangs", "text": "Imps deal +{v}% damage.", "rarity": "common", "stat": "imp_damage", "value": 15, "price": 16, "max": 5, "figure": "imp"},
	{"id": "wt_war_paint", "title": "War Paint", "text": "ALL demons move {v}% faster.", "rarity": "rare", "stat": "troop_speed", "value": 10, "price": 30, "max": 3},
	# ---------------------------------------------------------------- The boss
	{"id": "wt_rage_brand", "title": "Rage Brand", "text": "Your rage fills {v}% faster.", "rarity": "rare", "stat": "rage_gain", "value": 12, "price": 30, "max": 3},
	{"id": "wt_dark_feast", "title": "Dark Feast", "text": "Boss max health +{v}%.", "rarity": "common", "stat": "boss_health", "value": 6, "price": 24, "max": 5},
	{"id": "wt_soul_jar", "title": "Soul Jar", "text": "+{v} mana every time a demon dies.", "rarity": "epic", "stat": "mana_per_death", "value": 1, "price": 60, "max": 2},
]

## ------------------------------------------------------------------
## Extra "stat" names used here (the others are listed in upgrade_list.gd):
##   imp_weight / minion_weight / brute_weight / gargoyle_weight
##                    % more often this demon comes in the horde
##   spawn_rate       % faster stream of packs
##   elite_chance     extra % chance that a demon is an elite
## ------------------------------------------------------------------
