class_name Upgrades
## Picks random upgrades and applies them. The upgrades themselves (names,
## numbers, rarity) are in upgrade_list.gd. You normally only edit that file.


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
			total += UpgradeList.RARITY_WEIGHT[upgrade["rarity"]]
		var roll := randf() * total
		for upgrade in pool:
			roll -= UpgradeList.RARITY_WEIGHT[upgrade["rarity"]]
			if roll <= 0.0:
				choices.append(upgrade)
				pool.erase(upgrade)
				break
	return choices


static func is_available(upgrade: Dictionary, boss: Boss) -> bool:
	if boss.upgrade_level(upgrade["id"]) >= upgrade["max"]:
		return false
	if upgrade.has("requires") and boss.upgrade_level(upgrade["requires"]) == 0:
		return false
	return true


## Text for an upgrade card, with {v} filled in.
static func describe(upgrade: Dictionary) -> String:
	return String(upgrade["text"]).replace("{v}", str(upgrade["value"]))


## Applies one upgrade to the boss.
static func apply(upgrade_id: String, boss: Boss) -> void:
	for upgrade in UpgradeList.ALL:
		if upgrade["id"] == upgrade_id:
			boss.add_upgrade(upgrade)
			return
	push_warning("Unknown upgrade: " + upgrade_id)


static func find(upgrade_id: String) -> Dictionary:
	for upgrade in UpgradeList.ALL:
		if upgrade["id"] == upgrade_id:
			return upgrade
	return {}
