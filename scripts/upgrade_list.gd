class_name UpgradeList
## ===================================================================
##  ALL UPGRADES ARE IN THIS FILE.  Change numbers, add or remove lines.
## ===================================================================
##
## Between rounds you get 3 random upgrades and pick one.
## Each upgrade is one line { ... } with these fields:
##
##   "id"       A unique name (no spaces). Never use the same id twice.
##   "title"    Name shown on the card.
##   "text"     Description on the card. {v} is replaced by "value".
##   "rarity"   "common", "rare" or "epic" (rarer = shows up less often).
##   "stat"     Which bonus it adds to (see the list at the bottom of this file).
##   "value"    How much it adds EVERY time you pick it.
##              Percent bonuses ADD UP: picking +15% twice gives +30% (not 32.25%).
##   "max"      How many times you can pick it in one game.
##   "requires" (optional) The id of an upgrade you must already have.
##
## Example: to make Thick Hide give +20% instead of +15%, change "value": 15 to "value": 20.

## How likely each rarity is (bigger number = more often).
const RARITY_WEIGHT := {"common": 70, "rare": 24, "epic": 8}
const RARITY_COLOR := {
	"common": Color(0.75, 0.72, 0.7),
	"rare": Color(0.35, 0.6, 1.0),
	"epic": Color(0.85, 0.4, 1.0),
}

const ALL := [
	# ---------------------------------------------------------------- Boss (common)
	{"id": "thick_hide", "title": "Thick Hide", "text": "Boss max health +{v}%.", "rarity": "common", "stat": "boss_health", "value": 15, "max": 5},
	{"id": "razor_claws", "title": "Razor Claws", "text": "Claw swipe damage +{v}%.", "rarity": "common", "stat": "claw_damage", "value": 15, "max": 5},
	{"id": "frenzy", "title": "Frenzy", "text": "Claw swipes {v}% faster.", "rarity": "common", "stat": "claw_speed", "value": 10, "max": 4},
	{"id": "heavy_fists", "title": "Heavy Fists", "text": "Ground slam damage +{v}%.", "rarity": "common", "stat": "slam_damage", "value": 15, "max": 5},
	{"id": "earthquake", "title": "Earthquake", "text": "Ground slam area +{v}%.", "rarity": "common", "stat": "slam_radius", "value": 10, "max": 4},
	{"id": "fury", "title": "Fury", "text": "Ground slam cooldown -{v}%.", "rarity": "common", "stat": "slam_cooldown", "value": 8, "max": 4},
	{"id": "long_strides", "title": "Long Strides", "text": "Boss moves {v}% faster.", "rarity": "common", "stat": "boss_speed", "value": 10, "max": 3},
	{"id": "crushing_landing", "title": "Crushing Landing", "text": "Landing slam damage +{v}%.", "rarity": "common", "stat": "landing_damage", "value": 30, "max": 3},
	{"id": "seething_rage", "title": "Seething Rage", "text": "Your rage fills {v}% faster.", "rarity": "common", "stat": "rage_gain", "value": 15, "max": 4},
	{"id": "regeneration", "title": "Regeneration", "text": "Heal {v}% more of your health between rounds.", "rarity": "common", "stat": "round_heal", "value": 10, "max": 3},
	# ---------------------------------------------------------------- Mana (common)
	{"id": "war_chest", "title": "War Chest", "text": "+{v} mana to spend every round.", "rarity": "common", "stat": "mana_budget", "value": 20, "max": 6},
	{"id": "dark_pact", "title": "Dark Pact", "text": "Mana refills {v}% faster in the boss fight.", "rarity": "common", "stat": "mana_regen", "value": 20, "max": 4},
	{"id": "cheap_labor", "title": "Cheap Labor", "text": "All troops cost {v}% less mana.", "rarity": "common", "stat": "troop_cost", "value": 8, "max": 4},
	# ---------------------------------------------------------------- Troops (common)
	{"id": "imp_nest", "title": "Imp Nest", "text": "Each imp pack brings +{v} imps.", "rarity": "common", "stat": "imp_count", "value": 2, "max": 3},
	{"id": "imp_claws", "title": "Imp Claws", "text": "Imps deal +{v}% damage.", "rarity": "common", "stat": "imp_damage", "value": 20, "max": 4},
	{"id": "imp_hide", "title": "Leathery Imps", "text": "Imps get +{v}% health.", "rarity": "common", "stat": "imp_health", "value": 25, "max": 4},
	{"id": "venom", "title": "Potent Venom", "text": "Minion poison +{v}%.", "rarity": "common", "stat": "minion_poison", "value": 25, "max": 4},
	{"id": "minion_armor", "title": "Rusty Armor", "text": "Minions get +{v}% health.", "rarity": "common", "stat": "minion_health", "value": 20, "max": 4},
	{"id": "minion_claws", "title": "Jagged Claws", "text": "Minions deal +{v}% damage.", "rarity": "common", "stat": "minion_damage", "value": 20, "max": 4},
	{"id": "iron_hide", "title": "Iron Hide", "text": "Brutes get +{v}% health.", "rarity": "common", "stat": "brute_health", "value": 20, "max": 4},
	{"id": "brute_fists", "title": "Boulder Fists", "text": "Brutes deal +{v}% damage.", "rarity": "common", "stat": "brute_damage", "value": 20, "max": 4},
	{"id": "stone_talons", "title": "Stone Talons", "text": "Gargoyles deal +{v}% damage.", "rarity": "common", "stat": "gargoyle_damage", "value": 20, "max": 4},
	{"id": "stone_skin", "title": "Stone Skin", "text": "Gargoyles get +{v}% health.", "rarity": "common", "stat": "gargoyle_health", "value": 25, "max": 4},
	# ---------------------------------------------------------------- Rare
	{"id": "unholy_vigor", "title": "Unholy Vigor", "text": "ALL troops get +{v}% health.", "rarity": "rare", "stat": "troop_health", "value": 15, "max": 3},
	{"id": "bloodlust", "title": "Bloodlust", "text": "ALL troops deal +{v}% damage.", "rarity": "rare", "stat": "troop_damage", "value": 15, "max": 3},
	{"id": "war_drums", "title": "War Drums", "text": "ALL troops move {v}% faster.", "rarity": "rare", "stat": "troop_speed", "value": 15, "max": 2},
	{"id": "extra_wave", "title": "Endless Hordes", "text": "The horde pours in {v}% faster.", "rarity": "rare", "stat": "spawn_rate", "value": 15, "max": 2},
	{"id": "imp_swarm", "title": "Imp Swarm", "text": "Each imp pack brings +{v} imps.", "rarity": "rare", "stat": "imp_count", "value": 4, "max": 1},
	{"id": "brute_lord", "title": "Brute Lord", "text": "Brutes cost {v}% less mana.", "rarity": "rare", "stat": "brute_cost", "value": 25, "max": 1},
	{"id": "vampiric_slam", "title": "Vampiric Slam", "text": "Your slam heals you for {v}% of its damage (claws: half that).", "rarity": "rare", "stat": "slam_lifesteal", "value": 25, "max": 2},
	{"id": "exploding_imps", "title": "Exploding Imps", "text": "Imps explode when they die ({v} damage).", "rarity": "rare", "stat": "imp_explode", "value": 15, "max": 2},
	{"id": "crippling_blows", "title": "Crippling Blows", "text": "Brute hits slow the hero by {v}% for 2 seconds.", "rarity": "rare", "stat": "brute_slow", "value": 40, "max": 1},
	{"id": "soul_harvest", "title": "Soul Harvest", "text": "+{v} mana every time one of your troops dies.", "rarity": "rare", "stat": "mana_per_death", "value": 3, "max": 2},
	{"id": "fire_rain", "title": "Spell: Fire Rain", "text": "Press Q: fire rains down where you aim.", "rarity": "rare", "stat": "spell_fire_rain", "value": 1, "max": 1},
	{"id": "fear_roar", "title": "Spell: Fear Roar", "text": "Press E: the hero flees in terror for a moment.", "rarity": "rare", "stat": "spell_fear_roar", "value": 1, "max": 1},
	# ---------------------------------------------------------------- Epic
	{"id": "inferno", "title": "Inferno", "text": "Fire Rain deals +{v}% damage.", "rarity": "epic", "stat": "fire_rain_power", "value": 50, "max": 2, "requires": "fire_rain"},
	{"id": "terror", "title": "Terror", "text": "Fear Roar lasts +{v} second longer.", "rarity": "epic", "stat": "fear_duration", "value": 1, "max": 2, "requires": "fear_roar"},
	{"id": "second_wind", "title": "Second Wind", "text": "Once per round, heal {v}% when you drop below 25% health.", "rarity": "epic", "stat": "second_wind", "value": 40, "max": 1},
	{"id": "demon_lord", "title": "Demon Lord", "text": "Boss max health, claw and slam damage +{v}%.", "rarity": "epic", "stat": "boss_health,slam_damage,claw_damage", "value": 25, "max": 1},
]

## ------------------------------------------------------------------
## THE "stat" NAMES (what each one does). Percent = adds up.
##   boss_health      % more boss max health
##   claw_damage      % more claw swipe damage (left click)
##   claw_speed       % shorter claw swipe cooldown
##   slam_damage      % more ground slam damage
##   slam_radius      % bigger ground slam area
##   slam_cooldown    % shorter ground slam cooldown
##   boss_speed       % faster boss movement
##   landing_damage   % more landing slam damage
##   round_heal       % of max health healed extra between rounds
##   mana_budget      flat extra mana every round
##   mana_regen       % faster mana refill in the boss fight
##   troop_cost       % cheaper troops (all)
##   <troop>_cost     % cheaper for one troop type (imp/minion/brute/gargoyle)
##   <troop>_count    extra units per pack (imp_count)
##   <troop>_health   % more health for one troop type
##   <troop>_damage   % more damage for one troop type
##   troop_health / troop_damage / troop_speed   % for ALL troops
##   minion_poison    % stronger minion poison
##   spawn_rate       % faster stream of demons in the horde
##   <troop>_weight   % more often this demon comes in the horde
##   elite_chance     extra % chance that a demon is an elite
##   rage_gain        % faster rage meter
##   slam_lifesteal   % of slam damage healed
##   imp_explode      damage when an imp dies (explosion)
##   brute_slow       % slow on the hero when a brute hits him
##   mana_per_death   mana gained when one of your troops dies
##   spell_fire_rain / spell_fear_roar   1 = spell unlocked
##   fire_rain_power  % more fire rain damage
##   fear_duration    extra seconds of fear
##   second_wind      % healed once per round below 25% health
## Several stats at once: write them with a comma, e.g. "boss_health,slam_damage".
## ------------------------------------------------------------------
