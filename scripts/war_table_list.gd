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
## THE DUEL (duel_test_mode ON): the War Table sells these instead.
## "attack" = a new boss attack for your 3 attack slots (keys 1 2 3, see
## boss_attacks.gd). 9 attacks, 3 slots: you choose your build.
## "upgrade_of" = only offered when you own that attack.
## "variant_of" = changes a base move (slash / break / dash); one per move.
const DUEL := [
	{"id": "wt_fire_breath", "title": "Fire Breath", "text": "NEW ATTACK: a cone of fire that burns around his shield.", "rarity": "rare", "stat": "attack_fire_breath", "value": 1, "price": 80, "max": 1, "attack": "fire_breath"},
	{"id": "wt_horn_charge", "title": "Horn Charge", "text": "NEW ATTACK: rush on your horns. A hit staggers him (OPEN).", "rarity": "rare", "stat": "attack_horn_charge", "value": 1, "price": 80, "max": 1, "attack": "horn_charge"},
	{"id": "wt_earthquake", "title": "Earthquake", "text": "NEW ATTACK: the floor erupts around you and knocks him DOWN.", "rarity": "rare", "stat": "attack_earthquake", "value": 1, "price": 95, "max": 1, "attack": "earthquake"},
	{"id": "wt_wing_gust", "title": "Wing Gust", "text": "NEW ATTACK: blow him away and cancel his attack.", "rarity": "rare", "stat": "attack_wing_gust", "value": 1, "price": 70, "max": 1, "attack": "wing_gust"},
	{"id": "wt_blood_whip", "title": "Blood Whip", "text": "NEW ATTACK: a long lash that pulls him to you and cancels his attack.", "rarity": "rare", "stat": "attack_blood_whip", "value": 1, "price": 75, "max": 1, "attack": "blood_whip"},
	{"id": "wt_shadow_step", "title": "Shadow Step", "text": "NEW ATTACK: teleport behind him and strike his back.", "rarity": "rare", "stat": "attack_shadow_step", "value": 1, "price": 85, "max": 1, "attack": "shadow_step"},
	{"id": "wt_demon_roar", "title": "Demon Roar", "text": "NEW ATTACK: all your demons storm him at once.", "rarity": "rare", "stat": "attack_demon_roar", "value": 1, "price": 70, "max": 1, "attack": "demon_roar"},
	{"id": "wt_hellfire_pillars", "title": "Hellfire Pillars", "text": "NEW ATTACK: pillars of fire erupt in a line where you aim.", "rarity": "rare", "stat": "attack_hellfire_pillars", "value": 1, "price": 85, "max": 1, "attack": "hellfire_pillars"},
	{"id": "wt_soul_chains", "title": "Soul Chains", "text": "NEW ATTACK: chain him - slowed and he can't block.", "rarity": "rare", "stat": "attack_soul_chains", "value": 1, "price": 80, "max": 1, "attack": "soul_chains"},
	# Upgrades: only offered once the attack is in one of your slots ("upgrade_of").
	{"id": "wt_up_fire_breath", "title": "Wall of Fire", "text": "UPGRADE: Fire Breath leaves the floor burning.", "rarity": "rare", "stat": "up_fire_breath", "value": 1, "price": 65, "max": 1, "upgrade_of": "fire_breath"},
	{"id": "wt_up_horn_charge", "title": "Trampling Horns", "text": "UPGRADE: Horn Charge goes further and knocks him DOWN.", "rarity": "rare", "stat": "up_horn_charge", "value": 1, "price": 70, "max": 1, "upgrade_of": "horn_charge"},
	{"id": "wt_up_earthquake", "title": "Aftershock", "text": "UPGRADE: Earthquake hits a second time, wider.", "rarity": "rare", "stat": "up_earthquake", "value": 1, "price": 70, "max": 1, "upgrade_of": "earthquake"},
	{"id": "wt_up_wing_gust", "title": "Hurricane", "text": "UPGRADE: Wing Gust blows harder and stuns him longer.", "rarity": "rare", "stat": "up_wing_gust", "value": 1, "price": 60, "max": 1, "upgrade_of": "wing_gust"},
	{"id": "wt_up_blood_whip", "title": "Barbed Whip", "text": "UPGRADE: Blood Whip makes him bleed.", "rarity": "rare", "stat": "up_blood_whip", "value": 1, "price": 60, "max": 1, "upgrade_of": "blood_whip"},
	{"id": "wt_up_shadow_step", "title": "Assassin's Mark", "text": "UPGRADE: Shadow Step hits much harder and staggers him.", "rarity": "rare", "stat": "up_shadow_step", "value": 1, "price": 70, "max": 1, "upgrade_of": "shadow_step"},
	{"id": "wt_up_demon_roar", "title": "Legion", "text": "UPGRADE: Demon Roar also summons 4 imps beside you.", "rarity": "rare", "stat": "up_demon_roar", "value": 1, "price": 60, "max": 1, "upgrade_of": "demon_roar"},
	{"id": "wt_up_hellfire_pillars", "title": "Inferno", "text": "UPGRADE: Hellfire Pillars - 5 pillars instead of 3.", "rarity": "rare", "stat": "up_hellfire_pillars", "value": 1, "price": 65, "max": 1, "upgrade_of": "hellfire_pillars"},
	{"id": "wt_up_soul_chains", "title": "Heavier Chains", "text": "UPGRADE: Soul Chains last much longer.", "rarity": "rare", "stat": "up_soul_chains", "value": 1, "price": 60, "max": 1, "upgrade_of": "soul_chains"},
	# Move variants: ONE per base move ("variant_of"). Pick one, the other is gone.
	{"id": "wt_burning_claws", "title": "Burning Claws", "text": "FAST SLASH VARIANT: the floor in front of you burns.", "rarity": "epic", "stat": "var_burning_claws", "value": 1, "price": 75, "max": 1, "variant_of": "slash"},
	{"id": "wt_vampire_claws", "title": "Vampire Claws", "text": "FAST SLASH VARIANT: heal from the damage you deal.", "rarity": "epic", "stat": "var_vampire_claws", "value": 1, "price": 75, "max": 1, "variant_of": "slash"},
	{"id": "wt_bone_breaker", "title": "Bone Breaker", "text": "HEAVY BREAK VARIANT: it knocks him DOWN.", "rarity": "epic", "stat": "var_bone_breaker", "value": 1, "price": 85, "max": 1, "variant_of": "break"},
	{"id": "wt_wide_break", "title": "Wide Break", "text": "HEAVY BREAK VARIANT: a much bigger circle.", "rarity": "epic", "stat": "var_wide_break", "value": 1, "price": 65, "max": 1, "variant_of": "break"},
	{"id": "wt_ember_dash", "title": "Ember Dash", "text": "DASH VARIANT: you leave fire where you start and land.", "rarity": "epic", "stat": "var_ember_dash", "value": 1, "price": 70, "max": 1, "variant_of": "dash"},
	{"id": "wt_riposte_dash", "title": "Riposte Dash", "text": "DASH VARIANT: a parry also hits him hard.", "rarity": "epic", "stat": "var_riposte_dash", "value": 1, "price": 70, "max": 1, "variant_of": "dash"},
	{"id": "wt_razor_claws", "title": "Razor Claws", "text": "Fast Slash deals +{v}% damage.", "rarity": "common", "stat": "claw_damage", "value": 15, "price": 30, "max": 5},
	{"id": "wt_crushing_weight", "title": "Crushing Weight", "text": "Heavy Break deals +{v}% damage.", "rarity": "common", "stat": "slam_damage", "value": 15, "price": 30, "max": 5},
	{"id": "wt_hellfire_core", "title": "Hellfire Core", "text": "Your bought attacks deal +{v}% damage.", "rarity": "common", "stat": "attack_power", "value": 20, "price": 35, "max": 4},
	{"id": "wt_quick_hooves", "title": "Quick Hooves", "text": "Dash / Parry recharges {v}% faster.", "rarity": "common", "stat": "dash_speed", "value": 20, "price": 30, "max": 3},
	{"id": "wt_war_rhythm", "title": "War Rhythm", "text": "Your bought attacks recharge {v}% faster.", "rarity": "rare", "stat": "attack_speed", "value": 15, "price": 45, "max": 3},
	{"id": "wt_dark_feast_duel", "title": "Dark Feast", "text": "Boss max health +{v}%.", "rarity": "common", "stat": "boss_health", "value": 8, "price": 30, "max": 5},
]


## The items for sale right now (the duel has its own list).
static func items() -> Array:
	return DUEL if DuelSettings.enabled() else ALL

## ------------------------------------------------------------------
## Extra "stat" names used here (the others are listed in upgrade_list.gd):
##   imp_weight / minion_weight / brute_weight / gargoyle_weight
##                    % more often this demon comes in the horde
##   spawn_rate       % faster stream of packs
##   elite_chance     extra % chance that a demon is an elite
##   attack_power     (duel) % more damage for the attacks you bought
##   attack_speed     (duel) % faster recharge for the attacks you bought
##   dash_speed       (duel) % faster recharge for Dash / Parry
## ------------------------------------------------------------------
