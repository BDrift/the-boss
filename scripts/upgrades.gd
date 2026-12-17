class_name Upgrades
## The upgrades the boss can pick between rounds (one out of three random ones).
## To add a new upgrade: add an entry to ALL, then add a matching line in apply().

const ALL := [
	{"id": "boss_health", "title": "Thick Hide", "text": "Boss max health +20% (and heals that much)."},
	{"id": "slam_damage", "title": "Heavy Fists", "text": "Ground slam damage +25%."},
	{"id": "slam_radius", "title": "Earthquake", "text": "Ground slam area +20%."},
	{"id": "slam_speed", "title": "Fury", "text": "Ground slam cooldown -15%."},
	{"id": "boss_speed", "title": "Long Strides", "text": "Boss moves 15% faster."},
	{"id": "mana_regen", "title": "Dark Pact", "text": "Mana refills 25% faster."},
	{"id": "max_mana", "title": "War Chest", "text": "+25 mana to spend every round."},
	{"id": "minion_health", "title": "Unholy Vigor", "text": "All your troops get +20% health."},
	{"id": "minion_damage", "title": "Sharpened Claws", "text": "All your troops deal +20% damage."},
	{"id": "minion_cost", "title": "Cheap Labor", "text": "All troops cost 15% less mana."},
	{"id": "more_imps", "title": "Imp Nest", "text": "Each imp pack brings +1 imp."},
	{"id": "minion_poison", "title": "Potent Venom", "text": "Minion poison +40%."},
	{"id": "brute_health", "title": "Iron Hide", "text": "Brutes get +40% health."},
	{"id": "gargoyle_damage", "title": "Stone Talons", "text": "Gargoyles deal +40% damage."},
]


## Returns "count" different random upgrades.
static func random_choices(count: int) -> Array:
	var pool := ALL.duplicate()
	pool.shuffle()
	return pool.slice(0, count)


## Applies one upgrade (by id) to the boss.
static func apply(id: String, boss: Boss) -> void:
	match id:
		"boss_health":
			var extra := boss.max_health * 0.2
			boss.max_health += extra
			boss.heal(extra)
		"slam_damage":
			boss.slam_damage *= 1.25
		"slam_radius":
			boss.slam_radius *= 1.2
		"slam_speed":
			boss.slam_cooldown *= 0.85
		"boss_speed":
			boss.move_speed *= 1.15
		"mana_regen":
			boss.mana_regen *= 1.25
		"max_mana":
			boss.max_mana += 25.0
		"minion_health":
			boss.minion_health_mult *= 1.2
		"minion_damage":
			boss.minion_damage_mult *= 1.2
		"minion_cost":
			boss.minion_cost_mult *= 0.85
		"more_imps":
			boss.extra_imps += 1
		"minion_poison":
			boss.minion_poison_mult *= 1.4
		"brute_health":
			boss.brute_health_mult *= 1.4
		"gargoyle_damage":
			boss.gargoyle_damage_mult *= 1.4
		_:
			push_warning("Unknown upgrade: " + id)
