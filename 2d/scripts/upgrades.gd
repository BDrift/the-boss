class_name Upgrades
## Picks random upgrades and applies them. The upgrades themselves (names,
## numbers, rarity) are in upgrade_list.gd, the synergies in synergy_list.gd.
## You normally only edit those two files.


## Returns up to "count" different random upgrades the boss is allowed to take.
## Rarer upgrades show up less often (see UpgradeList.RARITY_WEIGHT).
static func random_choices(count: int, boss: Boss) -> Array:
	var pool: Array = []
	for upgrade in UpgradeList.ALL:
		if is_available(upgrade, boss):
			pool.append(upgrade)
	var choices: Array = []
	while choices.size() < count and not pool.is_empty():
		var total := 0.0
		for upgrade in pool:
			total += _weight(upgrade, boss)
		var roll := randf() * total
		for upgrade in pool:
			roll -= _weight(upgrade, boss)
			if roll <= 0.0:
				choices.append(upgrade)
				pool.erase(upgrade)
				break
	return choices


## Cards of a family you already collect show up a bit more often, so a build can come together.
static func _weight(upgrade: Dictionary, boss: Boss) -> float:
	var weight: float = UpgradeList.RARITY_WEIGHT[upgrade["rarity"]]
	return weight * (1.0 + 0.15 * mini(boss.tag_count(upgrade.get("tag", "")), 4))


static func is_available(upgrade: Dictionary, boss: Boss) -> bool:
	if boss.upgrade_level(upgrade["id"]) >= upgrade["max"]:
		return false
	if Features.duel_test_mode and not works_in_duel(upgrade):
		return false
	if upgrade.has("requires") and boss.upgrade_level(upgrade["requires"]) == 0:
		return false
	# Only one pact per run.
	if upgrade.get("unlock_round", 1) > boss.current_round + 1:
		return false
	if upgrade["rarity"] == "pact" and boss.has_pact():
		return false
	return true


## False for cards that do nothing in the hunt duel (see UpgradeList.DUEL_OFF_TAGS / DUEL_OFF_IDS).
static func works_in_duel(upgrade: Dictionary) -> bool:
	return not UpgradeList.DUEL_OFF_TAGS.has(upgrade.get("tag", "")) and not UpgradeList.DUEL_OFF_IDS.has(upgrade["id"])


## Text for an upgrade card, with {v} filled in (the duel wording in the hunt duel).
static func describe(upgrade: Dictionary) -> String:
	var text := String(upgrade.get("duel_text", upgrade["text"])) if Features.duel_test_mode else String(upgrade["text"])
	return text.replace("{v}", str(upgrade.get("value", "")))


## Applies one upgrade to the boss. Returns the synergies it unlocked
## (a list of {"tag", "tier", "title", "text"}), usually empty.
static func apply(upgrade_id: String, boss: Boss) -> Array:
	var upgrade := find(upgrade_id)
	if upgrade.is_empty():
		push_warning("Unknown upgrade: " + upgrade_id)
		return []
	boss.add_upgrade(upgrade)
	var tag: String = upgrade.get("tag", "")
	if tag == "" or not SynergyList.ALL.has(tag):
		return []
	var before := boss.tag_count(tag)
	boss.tag_counts[tag] = before + int(upgrade.get("counts", 1))
	var unlocked: Array = []
	for tier in SynergyList.TIERS:
		if before < tier and boss.tag_count(tag) >= tier:
			var synergy: Dictionary = SynergyList.ALL[tag][tier]
			boss.add_stats(synergy["stats"])
			var text: String = synergy.get("duel_text", synergy["text"]) if Features.duel_test_mode else synergy["text"]
			boss.synergies.append({"tag": tag, "tier": tier, "title": synergy["title"], "text": text})
			unlocked.append(boss.synergies.back())
	return unlocked


static func find(upgrade_id: String) -> Dictionary:
	for upgrade in UpgradeList.ALL:
		if upgrade["id"] == upgrade_id:
			return upgrade
	return {}
