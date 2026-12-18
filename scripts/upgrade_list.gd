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
##   "tags"     (optional) Build tags: "swarm", "colossus", "sky", "plague", "fury".
##              Cards with the same tag form a SET: at 2, 4 and 6 cards you get a
##              set bonus (see SET_BONUSES below). Cards with tags you already
##              have show up more often, so builds take shape fast.
##
## Example: to make Thick Hide give +20% instead of +15%, change "value": 15 to "value": 20.

## How likely each rarity is: it grows with the round (like Brotato, but twice
## as fast, because a run is only 12 rounds). Numbers are percent.
##   [first round it can appear, chance in that round, + per round after, max]
const RARITY_CHANCE := {
	"rare": [2, 10.0, 10.0, 60.0],
	"epic": [3, 4.0, 4.0, 25.0],
	"legendary": [5, 1.5, 1.5, 10.0],
}
## Old weights, still used to pick inside one rarity if you want some cards rarer.
const RARITY_WEIGHT := {"common": 70, "rare": 24, "epic": 8, "legendary": 3, "rulebreaker": 5, "evolution": 5}
const RARITY_COLOR := {
	"common": Color(0.75, 0.72, 0.7),
	"rare": Color(0.35, 0.6, 1.0),
	"epic": Color(0.85, 0.4, 1.0),
	"legendary": Color(1.0, 0.3, 0.25),
	"rulebreaker": Color(1.0, 0.82, 0.3),
	"evolution": Color(1.0, 0.55, 0.15),
}
## Cards with a tag you already have are this much more likely (0.3 = +30 % per card).
const TAG_WEIGHT_PER_CARD := 0.3

## The build tags: name and colour on the cards.
const TAGS := {
	"swarm": {"name": "Swarm", "color": Color(0.95, 0.45, 0.3)},
	"colossus": {"name": "Colossus", "color": Color(0.85, 0.6, 0.35)},
	"sky": {"name": "Sky Terror", "color": Color(0.6, 0.7, 1.0)},
	"plague": {"name": "Plague", "color": Color(0.55, 0.95, 0.4)},
	"fury": {"name": "Fury", "color": Color(1.0, 0.3, 0.2)},
}

## SET BONUSES: when you own this many cards with the same tag, you get the bonus.
## (Every pick counts: the same card picked twice counts twice.)
const SET_BONUSES := {
	"swarm": [
		{"count": 2, "stat": "imp_count", "value": 1, "text": "Imp packs +1 imp"},
		{"count": 4, "stat": "imp_damage", "value": 25, "text": "Imps deal +25% damage"},
		{"count": 6, "stat": "imp_count,imp_weight", "value": 3, "text": "+3 imps per pack, imps come more often"},
	],
	"colossus": [
		{"count": 2, "stat": "brute_health", "value": 20, "text": "Brutes +20% health"},
		{"count": 4, "stat": "brute_damage", "value": 25, "text": "Brutes deal +25% damage"},
		{"count": 6, "stat": "brute_weight,brute_health", "value": 40, "text": "Brutes come 40% more often, +40% health"},
	],
	"sky": [
		{"count": 2, "stat": "gargoyle_damage", "value": 20, "text": "Gargoyles deal +20% damage"},
		{"count": 4, "stat": "gargoyle_health", "value": 30, "text": "Gargoyles +30% health"},
		{"count": 6, "stat": "gargoyle_count", "value": 2, "text": "Gargoyle packs +2 gargoyles"},
	],
	"plague": [
		{"count": 2, "stat": "minion_poison", "value": 25, "text": "Poison +25%"},
		{"count": 4, "stat": "minion_health", "value": 25, "text": "Minions +25% health"},
		{"count": 6, "stat": "minion_poison,minion_count", "value": 2, "text": "Minion packs +2 minions, poison +2%"},
	],
	"fury": [
		{"count": 2, "stat": "rage_gain", "value": 10, "text": "Rage fills 10% faster"},
		{"count": 4, "stat": "claw_damage,slam_damage", "value": 20, "text": "Claws and slam +20% damage"},
		{"count": 6, "stat": "boss_health,landing_damage", "value": 30, "text": "Boss +30% health, landing +30% damage"},
	],
}

const ALL := [
	# ---------------------------------------------------------------- Boss (common)
	{"id": "thick_hide", "title": "Thick Hide", "text": "Boss max health +{v}%.", "rarity": "common", "stat": "boss_health", "value": 15, "max": 5},
	{"id": "razor_claws", "title": "Razor Claws", "text": "Claw swipe damage +{v}%.", "rarity": "common", "stat": "claw_damage", "value": 15, "max": 5, "tags": ["fury"]},
	{"id": "frenzy", "title": "Frenzy", "text": "Claw swipes {v}% faster.", "rarity": "common", "stat": "claw_speed", "value": 10, "max": 4, "tags": ["fury"]},
	{"id": "heavy_fists", "title": "Heavy Fists", "text": "Ground slam damage +{v}%.", "rarity": "common", "stat": "slam_damage", "value": 15, "max": 5, "tags": ["fury"]},
	{"id": "earthquake", "title": "Earthquake", "text": "Ground slam area +{v}%.", "rarity": "common", "stat": "slam_radius", "value": 10, "max": 4, "tags": ["fury"]},
	{"id": "fury", "title": "Fury", "text": "Ground slam cooldown -{v}%.", "rarity": "common", "stat": "slam_cooldown", "value": 8, "max": 4, "tags": ["fury"]},
	{"id": "long_strides", "title": "Long Strides", "text": "Boss moves {v}% faster.", "rarity": "common", "stat": "boss_speed", "value": 10, "max": 3, "tags": ["fury"]},
	{"id": "crushing_landing", "title": "Crushing Landing", "text": "Landing slam damage +{v}%.", "rarity": "common", "stat": "landing_damage", "value": 30, "max": 3, "tags": ["fury"]},
	{"id": "seething_rage", "title": "Seething Rage", "text": "Your rage fills {v}% faster.", "rarity": "common", "stat": "rage_gain", "value": 15, "max": 4, "tags": ["fury"]},
	{"id": "regeneration", "title": "Regeneration", "text": "Heal {v}% more of your health between rounds.", "rarity": "common", "stat": "round_heal", "value": 10, "max": 3},
	# ---------------------------------------------------------------- Mana (common)
	{"id": "war_chest", "title": "War Chest", "text": "+{v} mana to spend every round.", "rarity": "common", "stat": "mana_budget", "value": 20, "max": 6},
	{"id": "dark_pact", "title": "Dark Pact", "text": "Mana refills {v}% faster in the boss fight.", "rarity": "common", "stat": "mana_regen", "value": 20, "max": 4},
	{"id": "cheap_labor", "title": "Cheap Labor", "text": "All troops cost {v}% less mana.", "rarity": "common", "stat": "troop_cost", "value": 8, "max": 4},
	# ---------------------------------------------------------------- Troops (common)
	{"id": "imp_nest", "title": "Imp Nest", "text": "Each imp pack brings +{v} imps.", "rarity": "common", "stat": "imp_count", "value": 2, "max": 3, "tags": ["swarm"]},
	{"id": "imp_claws", "title": "Imp Claws", "text": "Imps deal +{v}% damage.", "rarity": "common", "stat": "imp_damage", "value": 20, "max": 4, "tags": ["swarm"]},
	{"id": "imp_hide", "title": "Leathery Imps", "text": "Imps get +{v}% health.", "rarity": "common", "stat": "imp_health", "value": 25, "max": 4, "tags": ["swarm"]},
	{"id": "venom", "title": "Potent Venom", "text": "Minion poison +{v}%.", "rarity": "common", "stat": "minion_poison", "value": 25, "max": 4, "tags": ["plague"]},
	{"id": "minion_armor", "title": "Rusty Armor", "text": "Minions get +{v}% health.", "rarity": "common", "stat": "minion_health", "value": 20, "max": 4, "tags": ["plague"]},
	{"id": "minion_claws", "title": "Jagged Claws", "text": "Minions deal +{v}% damage.", "rarity": "common", "stat": "minion_damage", "value": 20, "max": 4, "tags": ["plague"]},
	{"id": "iron_hide", "title": "Iron Hide", "text": "Brutes get +{v}% health.", "rarity": "common", "stat": "brute_health", "value": 20, "max": 4, "tags": ["colossus"]},
	{"id": "brute_fists", "title": "Boulder Fists", "text": "Brutes deal +{v}% damage.", "rarity": "common", "stat": "brute_damage", "value": 20, "max": 4, "tags": ["colossus"]},
	{"id": "stone_talons", "title": "Stone Talons", "text": "Gargoyles deal +{v}% damage.", "rarity": "common", "stat": "gargoyle_damage", "value": 20, "max": 4, "tags": ["sky"]},
	{"id": "wing_membranes", "title": "Wing Membranes", "text": "Gargoyles come {v}% more often.", "rarity": "common", "stat": "gargoyle_weight", "value": 25, "max": 3, "tags": ["sky"]},
	{"id": "stone_skin", "title": "Stone Skin", "text": "Gargoyles get +{v}% health.", "rarity": "common", "stat": "gargoyle_health", "value": 25, "max": 4, "tags": ["sky"]},
	# ---------------------------------------------------------------- Rare
	{"id": "unholy_vigor", "title": "Unholy Vigor", "text": "ALL troops get +{v}% health.", "rarity": "rare", "stat": "troop_health", "value": 15, "max": 3, "tags": ["colossus"]},
	{"id": "bloodlust", "title": "Bloodlust", "text": "ALL troops deal +{v}% damage.", "rarity": "rare", "stat": "troop_damage", "value": 15, "max": 3, "tags": ["fury", "swarm"]},
	{"id": "war_drums", "title": "War Drums", "text": "ALL troops move {v}% faster.", "rarity": "rare", "stat": "troop_speed", "value": 15, "max": 2, "tags": ["swarm"]},
	{"id": "extra_wave", "title": "Endless Hordes", "text": "The horde pours in {v}% faster.", "rarity": "rare", "stat": "spawn_rate", "value": 15, "max": 2},
	{"id": "imp_swarm", "title": "Imp Swarm", "text": "Each imp pack brings +{v} imps.", "rarity": "rare", "stat": "imp_count", "value": 4, "max": 1, "tags": ["swarm"]},
	{"id": "brute_lord", "title": "Brute Lord", "text": "Brutes cost {v}% less mana.", "rarity": "rare", "stat": "brute_cost", "value": 25, "max": 1, "tags": ["colossus"]},
	{"id": "vampiric_slam", "title": "Vampiric Slam", "text": "Your slam heals you for {v}% of its damage (claws: half that).", "rarity": "rare", "stat": "slam_lifesteal", "value": 25, "max": 2, "tags": ["fury"]},
	{"id": "exploding_imps", "title": "Exploding Imps", "text": "Imps explode when they die ({v} damage).", "rarity": "rare", "stat": "imp_explode", "value": 15, "max": 2, "tags": ["swarm"]},
	{"id": "crippling_blows", "title": "Crippling Blows", "text": "Brute hits slow the hero by {v}% for 2 seconds.", "rarity": "rare", "stat": "brute_slow", "value": 40, "max": 1, "tags": ["colossus"]},
	{"id": "soul_harvest", "title": "Soul Harvest", "text": "+{v} mana every time one of your troops dies.", "rarity": "rare", "stat": "mana_per_death", "value": 3, "max": 2, "tags": ["plague"]},
	{"id": "fire_rain", "title": "Spell: Fire Rain", "text": "Press Q: fire rains down where you aim.", "rarity": "rare", "stat": "spell_fire_rain", "value": 1, "max": 1, "tags": ["fury"]},
	{"id": "fear_roar", "title": "Spell: Fear Roar", "text": "Press E: the hero flees in terror for a moment.", "rarity": "rare", "stat": "spell_fear_roar", "value": 1, "max": 1, "tags": ["fury"]},
	# ---------------------------------------------------------------- Epic
	{"id": "inferno", "title": "Inferno", "text": "Fire Rain deals +{v}% damage.", "rarity": "epic", "stat": "fire_rain_power", "value": 50, "max": 2, "requires": "fire_rain", "tags": ["fury"]},
	{"id": "terror", "title": "Terror", "text": "Fear Roar lasts +{v} second longer.", "rarity": "epic", "stat": "fear_duration", "value": 1, "max": 2, "requires": "fear_roar", "tags": ["fury"]},
	{"id": "second_wind", "title": "Second Wind", "text": "Once per round, heal {v}% when you drop below 25% health.", "rarity": "epic", "stat": "second_wind", "value": 40, "max": 1, "tags": ["fury"]},
	{"id": "talon_flock", "title": "Talon Flock", "text": "Each gargoyle pack brings +{v} gargoyle.", "rarity": "epic", "stat": "gargoyle_count", "value": 1, "max": 2, "tags": ["sky"]},
	{"id": "demon_lord", "title": "Demon Lord", "text": "Boss max health, claw and slam damage +{v}%.", "rarity": "epic", "stat": "boss_health,slam_damage,claw_damage", "value": 25, "max": 1, "tags": ["fury"]},
	# ---------------------------------------------------------------- Legendary (red, from round 5)
	{"id": "hellgate", "title": "Hellgate", "text": "The horde pours in {v}% faster and every demon has +{v}% health.", "rarity": "legendary", "stat": "spawn_rate,troop_health", "value": 30, "max": 1},
	{"id": "demon_emperor", "title": "Demon Emperor", "text": "Boss health, claw and slam damage +{v}%.", "rarity": "legendary", "stat": "boss_health,claw_damage,slam_damage", "value": 40, "max": 1, "tags": ["fury"]},
	{"id": "endless_rage", "title": "Endless Rage", "text": "Rage fills {v}% faster and the landing hits {v}% harder.", "rarity": "legendary", "stat": "rage_gain,landing_damage", "value": 40, "max": 1, "tags": ["fury"]},

	# ---------------------------------------------------------------- RULE-BREAKERS (gold)
	# Only show up when you own enough cards of TWO tags ("needs_tags").
	{"id": "rb_winged_imps", "title": "Winged Imps", "text": "Imps grow wings and FLY. The hero needs a bow to hit them well.", "rarity": "rulebreaker", "stat": "imp_wings", "value": 1, "max": 1, "needs_tags": {"swarm": 2, "sky": 2}},
	{"id": "rb_plague_swarm", "title": "Plague Swarm", "text": "Imp bites poison the hero ({v} damage per second).", "rarity": "rulebreaker", "stat": "imp_poison", "value": 4, "max": 1, "needs_tags": {"swarm": 2, "plague": 2}},
	{"id": "rb_living_bombs", "title": "Living Bombs", "text": "Brutes explode when they die ({v} damage near the hero).", "rarity": "rulebreaker", "stat": "brute_explode", "value": 60, "max": 1, "needs_tags": {"colossus": 2, "fury": 2}},
	{"id": "rb_hellfire_dive", "title": "Hellfire Dive", "text": "Gargoyle dives set the hero on fire ({v} damage per second).", "rarity": "rulebreaker", "stat": "gargoyle_poison", "value": 8, "max": 1, "needs_tags": {"sky": 2, "fury": 2}},
	{"id": "rb_rotting_giants", "title": "Rotting Giants", "text": "Brute hits poison the hero ({v} damage per second).", "rarity": "rulebreaker", "stat": "brute_poison", "value": 10, "max": 1, "needs_tags": {"colossus": 2, "plague": 2}},

	# ---------------------------------------------------------------- EVOLUTIONS (orange)
	# Show up when a card is at its MAX level ("needs_max") and you own "requires".
	{"id": "evo_fire_imp", "title": "Evolve: Fire Imps", "text": "Imps become Fire Imps: +{v}% damage and bigger explosions.", "rarity": "evolution", "stat": "imp_evolved,imp_damage,imp_explode", "value": 40, "max": 1, "needs_max": "imp_claws", "requires": "exploding_imps", "evolves": "imp"},
	{"id": "evo_plague_lord", "title": "Evolve: Plague Lords", "text": "Minions become Plague Lords: +{v}% poison and health.", "rarity": "evolution", "stat": "minion_evolved,minion_poison,minion_health", "value": 50, "max": 1, "needs_max": "minion_claws", "requires": "venom", "evolves": "minion"},
	{"id": "evo_juggernaut", "title": "Evolve: Juggernauts", "text": "Brutes become Juggernauts: +{v}% health and damage.", "rarity": "evolution", "stat": "brute_evolved,brute_health,brute_damage", "value": 50, "max": 1, "needs_max": "brute_fists", "requires": "iron_hide", "evolves": "brute"},
	{"id": "evo_night_terror", "title": "Evolve: Night Terrors", "text": "Gargoyles become Night Terrors: +{v}% damage and health.", "rarity": "evolution", "stat": "gargoyle_evolved,gargoyle_damage,gargoyle_health", "value": 50, "max": 1, "needs_max": "stone_talons", "requires": "stone_skin", "evolves": "gargoyle"},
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
##   <troop>_wings    1 = that demon type flies (rule-breaker)
##   <troop>_poison   poison damage per second on that demon's hits
##   <troop>_explode  damage when that demon dies (explosion near the hero)
##   <troop>_evolved  1 = that demon type has evolved (bigger, glowing)
## Several stats at once: write them with a comma, e.g. "boss_health,slam_damage".
## ------------------------------------------------------------------
