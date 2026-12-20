class_name Upgrades
## Picks random upgrade cards and applies them. The upgrades themselves (names,
## numbers, rarity, tags, set bonuses) are in upgrade_list.gd. You normally
## only edit that file.
##
## How the cards are picked (like Brotato's shop):
##  - Rarity grows with the round: rare from round 2, epic from round 3,
##    legendary from round 5 (UpgradeList.RARITY_CHANCE).
##  - Cards with a tag you already own come more often (builds take shape).
##  - Locked cards stay for the next round.
##  - Rule-breakers and evolutions only appear when you meet their needs, and
##    then they are almost always offered.
##  - Rounds 1-2 always offer at least one rare card (a generous start).


## Percent chance of each rarity in this round.
static func rarity_chances(round_number: int) -> Dictionary:
	var chances := {}
	for rarity in UpgradeList.RARITY_CHANCE:
		var row: Array = UpgradeList.RARITY_CHANCE[rarity]
		if round_number < row[0]:
			chances[rarity] = 0.0
		else:
			chances[rarity] = minf(row[1] + row[2] * (round_number - row[0]), row[3])
	return chances


## Returns up to "count" different upgrade cards. "locked" = ids kept from last round.
static func random_choices(count: int, boss: Boss, round_number: int = 1, locked: Array = []) -> Array:
	var choices: Array = []
	for id in locked:
		var card := find(id)
		if not card.is_empty() and is_available(card, boss) and choices.size() < count:
			choices.append(card)
	# A rule-breaker or evolution you qualify for takes one slot (70 % chance).
	var specials := UpgradeList.ALL.filter(func(u): return _is_special(u) and is_available(u, boss) and not choices.has(u))
	if not specials.is_empty() and choices.size() < count and randf() < 0.7:
		choices.append(specials.pick_random())
	var chances := rarity_chances(round_number)
	var guarantee_rare := round_number <= 2
	while choices.size() < count:
		var rarity := _roll_rarity(chances)
		if guarantee_rare and rarity == "common" and not choices.any(func(u): return u["rarity"] != "common"):
			rarity = "rare"
		var card := _pick_card(rarity, boss, choices)
		if card.is_empty():
			break
		choices.append(card)
	return choices


static func _roll_rarity(chances: Dictionary) -> String:
	var roll := randf() * 100.0
	for rarity in ["legendary", "epic", "rare"]:
		roll -= chances.get(rarity, 0.0)
		if roll <= 0.0:
			return rarity
	return "common"


## Picks one card of this rarity (or a more common one if none is left).
## Cards that share tags with what you own get a higher weight.
static func _pick_card(rarity: String, boss: Boss, taken: Array) -> Dictionary:
	var order := ["legendary", "epic", "rare", "common"]
	var start := order.find(rarity)
	var owned := tag_counts(boss)
	for i in range(start, order.size()):
		var pool: Array = []
		var weights: Array = []
		for card in UpgradeList.ALL:
			if card["rarity"] != order[i] or taken.has(card) or not is_available(card, boss):
				continue
			var w := 1.0
			for tag in card.get("tags", []):
				w += UpgradeList.TAG_WEIGHT_PER_CARD * owned.get(tag, 0)
			pool.append(card)
			weights.append(w)
		if pool.is_empty():
			continue
		var total := 0.0
		for w in weights:
			total += w
		var roll := randf() * total
		for k in pool.size():
			roll -= weights[k]
			if roll <= 0.0:
				return pool[k]
		return pool.back()
	return {}


static func _is_special(card: Dictionary) -> bool:
	return card["rarity"] == "rulebreaker" or card["rarity"] == "evolution"


static func is_available(upgrade: Dictionary, boss: Boss) -> bool:
	if boss.upgrade_level(upgrade["id"]) >= upgrade["max"]:
		return false
	if DuelSettings.enabled() and not works_in_duel(upgrade):
		return false
	if upgrade.has("requires") and boss.upgrade_level(upgrade["requires"]) == 0:
		return false
	# Some kinds of cards must be unlocked in the Throne Room first
	# (progression_list.gd UNLOCKS).
	if upgrade.has("needs_tags") and not Progress.is_unlocked("forbidden_tomes"):
		return false
	if upgrade.has("needs_max") and not Progress.is_unlocked("blood_evolution"):
		return false
	if upgrade["rarity"] == "legendary" and not Progress.is_unlocked("crown_of_ashes"):
		return false
	# Rule-breakers: enough cards of both tags.
	if upgrade.has("needs_tags"):
		var owned := tag_counts(boss)
		for tag in upgrade["needs_tags"]:
			if owned.get(tag, 0) < upgrade["needs_tags"][tag]:
				return false
	# Evolutions: another card must be at its max level.
	if upgrade.has("needs_max"):
		var needed := find(upgrade["needs_max"])
		if needed.is_empty() or boss.upgrade_level(needed["id"]) < needed["max"]:
			return false
	return true


## How many cards of each tag the boss owns (every pick counts).
static func tag_counts(boss: Boss) -> Dictionary:
	var counts := {}
	for card in UpgradeList.ALL:
		var level := boss.upgrade_level(card["id"])
		if level == 0:
			continue
		for tag in card.get("tags", []):
			counts[tag] = counts.get(tag, 0) + level
	return counts


## Text for an upgrade card, with {v} filled in.
static func describe(upgrade: Dictionary) -> String:
	return String(upgrade["text"]).replace("{v}", str(upgrade["value"]))


## "Before -> after" line for the card, e.g. "Imp damage  +20% -> +40%".
static func describe_change(upgrade: Dictionary, boss: Boss) -> String:
	var stat := String(upgrade["stat"]).split(",")[0].strip_edges()
	var label: String = STAT_LABELS.get(stat, "")
	if label == "":
		return ""
	var before := boss.bonus(stat)
	var after := before + float(upgrade["value"])
	var unit := "" if stat.ends_with("_count") or stat == "mana_budget" or stat == "mana_per_death" else "%"
	return "%s  +%d%s  ->  +%d%s" % [label, roundi(before), unit, roundi(after), unit]


## Short names for the "before -> after" line (stats not listed get no line).
const STAT_LABELS := {
	"claw_damage": "Claw damage", "claw_speed": "Claw speed", "slam_damage": "Slam damage",
	"slam_radius": "Slam area", "slam_cooldown": "Slam cooldown", "boss_speed": "Boss speed",
	"landing_damage": "Landing damage", "rage_gain": "Rage speed", "round_heal": "Healing",
	"mana_budget": "Mana per round", "mana_regen": "Mana refill", "troop_cost": "Cheaper troops",
	"imp_count": "Imps per pack", "imp_damage": "Imp damage", "imp_health": "Imp health",
	"minion_poison": "Poison", "minion_health": "Minion health", "minion_damage": "Minion damage",
	"brute_health": "Brute health", "brute_damage": "Brute damage", "gargoyle_damage": "Gargoyle damage",
	"gargoyle_health": "Gargoyle health", "gargoyle_weight": "Gargoyles", "gargoyle_count": "Gargoyles per pack",
	"troop_health": "All demons' health", "troop_damage": "All demons' damage", "troop_speed": "All demons' speed",
	"spawn_rate": "Horde speed", "boss_health": "Boss health", "mana_per_death": "Mana per dead demon",
}


## Applies one upgrade to the boss. Returns the texts of any SET BONUSES that
## this card unlocked (so the screen can show them).
static func apply(upgrade_id: String, boss: Boss) -> Array[String]:
	var unlocked: Array[String] = []
	var card := find(upgrade_id)
	if card.is_empty():
		push_warning("Unknown upgrade: " + upgrade_id)
		return unlocked
	var before := tag_counts(boss)
	boss.add_upgrade(card)
	var after := tag_counts(boss)
	for tag in card.get("tags", []):
		for bonus in UpgradeList.SET_BONUSES.get(tag, []):
			if before.get(tag, 0) < bonus["count"] and after.get(tag, 0) >= bonus["count"]:
				boss.add_upgrade({"id": "set_%s_%d" % [tag, bonus["count"]], "stat": bonus["stat"], "value": bonus["value"]})
				unlocked.append("%s %d: %s" % [UpgradeList.TAGS[tag]["name"], bonus["count"], bonus["text"]])
	return unlocked


## The next set bonus for each tag you own, e.g. "Swarm 3/4: Imps deal +25% damage".
static func set_progress(boss: Boss) -> Array[String]:
	var lines: Array[String] = []
	var owned := tag_counts(boss)
	for tag in UpgradeList.TAGS:
		var have: int = owned.get(tag, 0)
		if have == 0:
			continue
		var next_text := "complete!"
		var next_count := have
		for bonus in UpgradeList.SET_BONUSES.get(tag, []):
			if have < bonus["count"]:
				next_text = bonus["text"]
				next_count = bonus["count"]
				break
		lines.append("%s %d/%d: %s" % [UpgradeList.TAGS[tag]["name"], have, next_count, next_text])
	return lines


static func find(upgrade_id: String) -> Dictionary:
	for upgrade in UpgradeList.ALL:
		if upgrade["id"] == upgrade_id:
			return upgrade
	return {}


## Stats that do nothing in the duel (data/duel_settings.tres): only imps and
## one brute come, there is no rage, no landing, no summoning, and the duel
## moves have their own cooldowns. Cards with ONLY such stats are not offered.
const DUEL_DEAD_STATS := ["minion_", "gargoyle_", "rage_gain", "landing_damage", "spawn_rate",
	"troop_cost", "brute_cost", "_weight", "imp_count", "slam_radius", "slam_cooldown", "claw_speed", "slam_lifesteal"]


static func works_in_duel(upgrade: Dictionary) -> bool:
	for stat in String(upgrade.get("stat", "")).split(","):
		var dead := false
		for marker in DUEL_DEAD_STATS:
			if stat.begins_with(marker) or stat.ends_with(marker):
				dead = true
				break
		if not dead:
			return true
	return false
