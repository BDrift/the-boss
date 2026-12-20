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
##   "rarity"   "common", "rare", "epic" or "pact" (rarer = shows up less often).
##   "tag"      The card's family (swarm, poison, brute, flyer, beast, fire, horde, boss, mana, spell).
##              Every card you pick counts towards its family. 3 and 5 cards of the
##              same family unlock a SYNERGY (see synergy_list.gd, SynergyList.TIERS).
##   "stat"     Which bonus it adds to (see the list at the bottom of this file).
##   "value"    How much it adds EVERY time you pick it.
##              Percent bonuses ADD UP: picking +15% twice gives +30% (not 32.25%).
##   "values"   (optional) One value per stat, when "stat" names several stats.
##              Negative numbers are drawbacks (pacts use them).
##   "max"      How many times you can pick it in one game.
##   "requires" (optional) The id of an upgrade you must already have.
##   "counts"   (optional) How many cards of its family it counts as (pacts count as 2).
##   "unlock_round" (optional) Only offered from this round on (for the newer demons).
##   "duel_text" (optional) Card text used in the hunt duel (Features.duel_test_mode), where
##              the attacks are Combo/Slam/Q-E-R instead of Reap.
##
## PACTS are big "choose your style" cards with a drawback. You can only ever
## have ONE pact per run, so picking one decides your build.
##
## Example: to make Thick Hide give +20% instead of +15%, change "value": 15 to "value": 20.

## How likely each rarity is (bigger number = more often).
const RARITY_WEIGHT := {"common": 70, "rare": 24, "epic": 8, "pact": 7}
const RARITY_COLOR := {
	"common": Color(0.75, 0.72, 0.7),
	"rare": Color(0.35, 0.6, 1.0),
	"epic": Color(0.85, 0.4, 1.0),
	"pact": Color(1.0, 0.3, 0.2),
}

## HUNT DUEL (Features.duel_test_mode): these cards do nothing in the duel (only imps,
## no mana, no horde, Q/E/R are your War Arsenal), so The Altar, the shop and chests
## never offer them there. The horde game still offers all of them.
const DUEL_OFF_TAGS := ["mana", "spell", "brute", "flyer", "beast", "fire"]
const DUEL_OFF_IDS := ["earthquake", "fury", "vampiric_slam", "executioner", "imp_nest", "imp_swarm",
	"venom", "minion_armor", "minion_claws", "extra_wave"]

const ALL := [
	# ---------------------------------------------------------------- Boss (common)
	{"id": "thick_hide", "title": "Thick Hide", "text": "Boss max health +{v}%.", "rarity": "common", "tag": "boss", "stat": "boss_health", "value": 10, "max": 5},
	{"id": "heavy_fists", "title": "Heavy Fists", "text": "Reap damage +{v}%.", "duel_text": "All your attacks deal +{v}% damage.", "rarity": "common", "tag": "boss", "stat": "slam_damage", "value": 10, "max": 5},
	{"id": "earthquake", "title": "Earthquake", "text": "Reap area +{v}%.", "rarity": "common", "tag": "boss", "stat": "slam_radius", "value": 10, "max": 4},
	{"id": "fury", "title": "Fury", "text": "Reap cooldown -{v}%.", "rarity": "common", "tag": "boss", "stat": "slam_cooldown", "value": 8, "max": 4},
	{"id": "long_strides", "title": "Long Strides", "text": "Boss moves {v}% faster.", "rarity": "common", "tag": "boss", "stat": "boss_speed", "value": 10, "max": 3},
	{"id": "crushing_landing", "title": "Crushing Landing", "text": "Landing damage +{v}%.", "rarity": "common", "tag": "boss", "stat": "landing_damage", "value": 30, "max": 3},
	{"id": "regeneration", "title": "Regeneration", "text": "Heal {v}% more of your health between rounds.", "rarity": "common", "tag": "boss", "stat": "round_heal", "value": 10, "max": 3},
	# ---------------------------------------------------------------- Mana (common)
	{"id": "war_chest", "title": "War Chest", "text": "+{v} mana for the boss fight, and the horde comes 5% faster.", "rarity": "common", "tag": "mana", "stat": "mana_budget", "value": 20, "max": 6},
	{"id": "dark_pact", "title": "Dark Tithe", "text": "Mana refills {v}% faster in the boss fight.", "rarity": "common", "tag": "mana", "stat": "mana_regen", "value": 20, "max": 4},
	{"id": "cheap_labor", "title": "Cheap Labor", "text": "Summons cost {v}% less mana, and the horde comes {v}% faster.", "rarity": "common", "tag": "mana", "stat": "troop_cost", "value": 8, "max": 4},
	# ---------------------------------------------------------------- Troops (common)
	{"id": "imp_nest", "title": "Imp Nest", "text": "Each imp pack brings +{v} imps.", "rarity": "common", "tag": "swarm", "stat": "imp_count", "value": 2, "max": 3},
	{"id": "imp_claws", "title": "Imp Claws", "text": "Imps deal +{v}% damage.", "rarity": "common", "tag": "swarm", "stat": "imp_damage", "value": 15, "max": 4},
	{"id": "imp_hide", "title": "Leathery Imps", "text": "Imps get +{v}% health.", "rarity": "common", "tag": "swarm", "stat": "imp_health", "value": 20, "max": 4},
	{"id": "venom", "title": "Potent Venom", "text": "Minion poison +{v}%.", "rarity": "common", "tag": "poison", "stat": "minion_poison", "value": 25, "max": 4},
	{"id": "minion_armor", "title": "Rusty Armor", "text": "Minions get +{v}% health.", "rarity": "common", "tag": "poison", "stat": "minion_health", "value": 20, "max": 4},
	{"id": "minion_claws", "title": "Jagged Claws", "text": "Minions deal +{v}% damage.", "rarity": "common", "tag": "poison", "stat": "minion_damage", "value": 20, "max": 4},
	{"id": "iron_hide", "title": "Iron Hide", "text": "Brutes get +{v}% health.", "rarity": "common", "tag": "brute", "stat": "brute_health", "value": 20, "max": 4},
	{"id": "brute_fists", "title": "Boulder Fists", "text": "Brutes deal +{v}% damage.", "rarity": "common", "tag": "brute", "stat": "brute_damage", "value": 20, "max": 4},
	{"id": "stone_talons", "title": "Stone Talons", "text": "Gargoyles deal +{v}% damage.", "rarity": "common", "tag": "flyer", "stat": "gargoyle_damage", "value": 20, "max": 4},
	{"id": "stone_skin", "title": "Stone Skin", "text": "Gargoyles get +{v}% health.", "rarity": "common", "tag": "flyer", "stat": "gargoyle_health", "value": 25, "max": 4},
	# ---------------------------------------------------------------- Rare
	{"id": "unholy_vigor", "title": "Unholy Vigor", "text": "ALL troops get +{v}% health.", "rarity": "rare", "tag": "horde", "stat": "troop_health", "value": 10, "max": 3},
	{"id": "bloodlust", "title": "Bloodlust", "text": "ALL troops deal +{v}% damage.", "rarity": "rare", "tag": "horde", "stat": "troop_damage", "value": 10, "max": 3},
	{"id": "war_drums", "title": "War Drums", "text": "ALL troops move {v}% faster.", "rarity": "rare", "tag": "horde", "stat": "troop_speed", "value": 15, "max": 2},
	{"id": "extra_wave", "title": "Endless Hordes", "text": "The horde comes {v}% faster.", "rarity": "rare", "tag": "horde", "stat": "horde_rate", "value": 20, "max": 2},
	{"id": "imp_swarm", "title": "Imp Swarm", "text": "Each imp pack brings +{v} imps.", "rarity": "rare", "tag": "swarm", "stat": "imp_count", "value": 4, "max": 1},
	{"id": "toxic_bite", "title": "Toxic Bite", "text": "Imps poison the hero too ({v} damage per second).", "rarity": "rare", "tag": "poison", "stat": "imp_poison", "value": 3, "max": 2},
	{"id": "brute_lord", "title": "Brute Lord", "text": "Brutes come {v}% more often in the horde and cost {v}% less to summon.", "rarity": "rare", "tag": "brute", "stat": "brute_cost", "value": 25, "max": 1},
	{"id": "sky_terror", "title": "Sky Terror", "text": "Gargoyle dives slow the hero by {v}% for 1.5 seconds.", "rarity": "rare", "tag": "flyer", "stat": "dive_slow", "value": 35, "max": 1},
	{"id": "vampiric_slam", "title": "Vampiric Reap", "text": "Your Reap heals you for {v}% of its damage.", "rarity": "rare", "tag": "boss", "stat": "slam_lifesteal", "value": 25, "max": 2},
	{"id": "executioner", "title": "Executioner", "text": "Reap and landing deal +{v}% damage to a hero below half health.", "rarity": "rare", "tag": "boss", "stat": "execute_bonus", "value": 40, "max": 2},
	{"id": "exploding_imps", "title": "Exploding Imps", "text": "Imps explode when they die ({v} damage).", "rarity": "rare", "tag": "swarm", "stat": "imp_explode", "value": 15, "max": 2},
	{"id": "crippling_blows", "title": "Crippling Blows", "text": "Brute hits slow the hero by {v}% for 2 seconds.", "rarity": "rare", "tag": "brute", "stat": "brute_slow", "value": 40, "max": 1},
	{"id": "soul_harvest", "title": "Soul Harvest", "text": "+{v} mana every time one of your troops dies.", "rarity": "rare", "tag": "mana", "stat": "mana_per_death", "value": 3, "max": 2},
	{"id": "fire_rain", "title": "Spell: Fire Rain", "text": "Press Q: fire rains down where you aim.", "rarity": "rare", "tag": "spell", "stat": "spell_fire_rain", "value": 1, "max": 1},
	{"id": "fear_roar", "title": "Spell: Fear Roar", "text": "Press E: the hero flees in terror for a moment.", "rarity": "rare", "tag": "spell", "stat": "spell_fear_roar", "value": 1, "max": 1},
	# ---------------------------------------------------------------- New demons (only offered once the demon has shown up)
	{"id": "hound_pack", "title": "Hound Pack", "text": "Each hellhound pack brings +{v} hounds.", "rarity": "common", "tag": "beast", "stat": "hellhound_count", "value": 2, "max": 3, "unlock_round": 3},
	{"id": "rabid_bite", "title": "Rabid Bite", "text": "Hellhounds and shades deal +{v}% damage.", "rarity": "common", "tag": "beast", "stat": "hellhound_damage,shade_damage", "value": 25, "max": 4, "unlock_round": 3},
	{"id": "shadow_step", "title": "Shadow Step", "text": "Shades blink {v}% more often, and hounds charge {v}% more often.", "rarity": "rare", "tag": "beast", "stat": "blink_haste,charge_haste", "value": 20, "max": 2, "unlock_round": 3},
	{"id": "hot_coals", "title": "Hot Coals", "text": "Fire Spitters and Bloaters deal +{v}% damage.", "rarity": "common", "tag": "fire", "stat": "spitter_damage,explode_power", "value": 25, "max": 4, "unlock_round": 5},
	{"id": "rapid_fire", "title": "Rapid Fire", "text": "Fire Spitters throw {v}% faster.", "rarity": "common", "tag": "fire", "stat": "shoot_haste", "value": 15, "max": 3, "unlock_round": 5},
	{"id": "gas_bags", "title": "Gas Bags", "text": "Bloaters get +{v}% health, and +1 bloater per pack.", "rarity": "rare", "tag": "fire", "stat": "bloater_health,bloater_count", "values": [40, 1], "value": 40, "max": 1, "unlock_round": 7},
	# ---------------------------------------------------------------- Epic
	{"id": "inferno", "title": "Inferno", "text": "Fire Rain deals +{v}% damage.", "rarity": "epic", "tag": "spell", "stat": "fire_rain_power", "value": 50, "max": 2, "requires": "fire_rain"},
	{"id": "terror", "title": "Terror", "text": "Fear Roar lasts +{v} second longer.", "rarity": "epic", "tag": "spell", "stat": "fear_duration", "value": 1, "max": 2, "requires": "fear_roar"},
	{"id": "second_wind", "title": "Second Wind", "text": "Once per round, heal {v}% when you drop below 25% health.", "rarity": "epic", "tag": "boss", "stat": "second_wind", "value": 40, "max": 1},
	{"id": "demon_lord", "title": "Demon Lord", "text": "Boss max health +{v}% and Reap damage +{v}%.", "duel_text": "Boss max health +{v}% and all your attacks deal +{v}% damage.", "rarity": "epic", "tag": "boss", "stat": "boss_health,slam_damage", "value": 15, "max": 1},
	# ---------------------------------------------------------------- Pacts (only ONE per run, each counts as 2 cards of its family)
	{"id": "pact_imp_king", "title": "Pact: Imp King", "text": "The horde is mostly imps, and imps deal +40% damage.\nAll other demons come much less often.", "duel_text": "Imps deal +40% damage.", "rarity": "pact", "tag": "swarm", "counts": 2, "max": 1,
		"stat": "imp_cost,imp_damage,minion_cost,brute_cost,gargoyle_cost", "values": [50, 40, -50, -50, -50]},
	{"id": "pact_plague_lord", "title": "Pact: Plague Lord", "text": "ALL troops poison the hero (4 per second).\nYour Reap deals 30% LESS damage.", "duel_text": "Imps poison the hero (4 per second).\nYour attacks deal 30% LESS damage.", "rarity": "pact", "tag": "poison", "counts": 2, "max": 1,
		"stat": "troop_poison,slam_damage", "values": [4, -30]},
	{"id": "pact_tyrant", "title": "Pact: Tyrant", "text": "Boss health +30% and Reap damage +30%.\nThe horde comes 30% SLOWER.", "duel_text": "Boss health +30% and all your attacks deal +30% damage.", "rarity": "pact", "tag": "boss", "counts": 2, "max": 1,
		"stat": "boss_health,slam_damage,horde_rate", "values": [30, 30, -30]},
	{"id": "pact_titan_keeper", "title": "Pact: Titan Keeper", "text": "Brutes come in pairs, have +25% health and come more often.\nImps and minions come much less often.", "rarity": "pact", "tag": "brute", "counts": 2, "max": 1,
		"stat": "brute_count,brute_health,brute_cost,imp_cost,minion_cost", "values": [1, 25, 50, -50, -50]},
	{"id": "pact_sky_lord", "title": "Pact: Lord of the Sky", "text": "Every gargoyle pack brings +2 gargoyles.\nBoss max health 20% LOWER.", "rarity": "pact", "tag": "flyer", "counts": 2, "max": 1,
		"stat": "gargoyle_count,boss_health", "values": [2, -20]},
]

## ------------------------------------------------------------------
## THE "stat" NAMES (what each one does). Percent = adds up.
##   boss_health      % more boss max health
##   boss_armor       % less damage taken by the boss
##   slam_damage      % more ground slam damage
##   slam_radius      % bigger ground slam area
##   slam_cooldown    % shorter ground slam cooldown
##   slam_aftershock  a second slam ring hits after the slam, with this % of the damage
##   execute_bonus    % more slam/landing damage to a hero below half health
##   boss_speed       % faster boss movement
##   landing_damage   % more landing slam damage
##   round_heal       % of max health healed extra between rounds
##   mana_budget      flat extra mana for the boss fight (and +1 % horde speed per 4 mana)
##   horde_rate       % faster horde (negative = slower)
##   horde_duration   extra seconds of horde before the boss jumps in
##   mana_budget_pct  % more (or less, if negative) mana every round
##   mana_regen       % faster mana refill in the boss fight
##   troop_cost       % cheaper summons, and % faster horde
##   <troop>_cost     % cheaper summons for one demon, and it comes that much more often in the horde (negative = less)
##   <troop>_count    extra units per pack (imp_count, brute_count, ...)
##   <troop>_health   % more health for one troop type
##   <troop>_damage   % more damage for one troop type
##   troop_health / troop_damage / troop_speed   % for ALL troops
##   minion_poison    % stronger minion poison
##   imp_poison       imps poison the hero (damage per second)
##   troop_poison     ALL troops poison the hero (damage per second)
##   poison_stacks    poison can stack this many extra times
##   poisoned_vuln    % more damage to a poisoned hero (from everything)
##   imp_rebirth      % chance that a dying imp rises again (once)
##   swarm_cap        % higher maximum swarm bonus for imps
##   brute_armor      % less damage taken by brutes
##   stagger_vuln     % more damage to a staggered hero (from everything)
##   dive_haste       % shorter time between gargoyle dives
##   dive_slow        % slow on the hero when a gargoyle dives on him
##   dive_stun        seconds a gargoyle dive staggers the hero
##   rally_bonus      % stronger rally when the boss lands

##   slam_lifesteal   % of slam damage healed
##   imp_explode      damage when an imp dies (explosion)
##   brute_slow       % slow on the hero when a brute hits him
##   mana_per_death   mana gained when one of your troops dies
##   spell_fire_rain / spell_fear_roar   1 = spell unlocked
##   spell_cooldown   % shorter spell cooldowns
##   fire_rain_power  % more fire rain damage
##   fire_rain_radius % bigger fire rain
##   fear_duration    extra seconds of fear
##   fear_damage      damage dealt by Fear Roar
##   second_wind      % healed once per round below 25% health
##   charge_haste     % more often hellhound charges
##   blink_haste      % more often shade blinks
##   shoot_haste      % faster fire spitter throws
##   explode_power    % more bloater explosion damage
##   fire_burn        fireballs and explosions burn the hero (damage per second)
##   death_burst      every demon bursts into flames when it dies (damage)
##   beast_stun       seconds a hound charge or shade blink staggers the hero
## Several stats at once: write them with a comma, e.g. "boss_health,slam_damage".
## ------------------------------------------------------------------
