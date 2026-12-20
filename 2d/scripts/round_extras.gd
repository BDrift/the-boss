class_name RoundExtras
## Things between rounds, all numbers in ONE place:
##  - BLOOD: the boss's money in a run. Every demon that dies gives blood.
##  - THE CHEST: after every round, a free chest with ONE card.
##  - THE BLOOD SHOP: buy extra cards with blood. Rerolling costs more each time.
##  - EVENTS: sometimes something strange happens in the next round (Blood Moon...).
##  - COMPANIONS: champion rounds bring the hero a companion (companion.gd).

# ---------------------------------------------------------------- Blood
const BLOOD_PER_DEATH := 0.6
const BLOOD_PER_BIG_DEATH := 2.0
## Blood for every hero you beat (Dec 20: 10 -> 6, the build grew too fast).
const BLOOD_PER_ROUND := 6
## Blood when a Reap / hit breaks one of the hero's scar lines (75 / 50 / 25 %). Was 8.
const BLOOD_PER_SCAR := 4

# ---------------------------------------------------------------- Chest
## The chest gives ONE free card (Kasper: never a pile of free cards, above all early on).
## Lucky Chest (perk) makes that card a rare more often: +LUCK_RARE_CHANCE per level.
const CHEST_CARDS := 1
## The chest only comes after every CHEST_EVERY-th round (2 = after rounds 2, 4, 6...).
const CHEST_EVERY := 2
const LUCK_RARE_CHANCE := 0.25

# ---------------------------------------------------------------- Shop
const SHOP_SIZE := 3
## Dec 20: prices up (was 25 / 45 / 70 / 90) so blood buys about one card every other round.
const SHOP_PRICE := {"common": 35, "rare": 60, "epic": 85, "pact": 110}
## The first reroll costs this, every next one costs REROLL_STEP more (back to start each round).
const REROLL_BASE := 5
const REROLL_STEP := 5

# ---------------------------------------------------------------- Companions
## Champion rounds that bring a companion. The kind is random.
const COMPANION_ROUNDS := [4, 8]

# ---------------------------------------------------------------- Events
## Chance of an event before a round (never in round 1 or the final round).
const EVENT_CHANCE := 0.35
## "stats" are boss stats that only count for that round (same names as upgrade_list.gd).
## "hero_health" makes the hero tougher (0.25 = +25 %). "blood" is given right away.
const EVENTS := [
	{"id": "blood_moon", "title": "BLOOD MOON", "color": Color(1, 0.2, 0.15),
		"text": "The moon bleeds. Demons deal +30% damage and you get double blood.",
		"stats": {"troop_damage": 30, "blood_gain": 100}},
	{"id": "hell_surge", "title": "HELL SURGE", "color": Color(1, 0.5, 0.1),
		"text": "The gates of hell burst open. The horde comes 50% faster.",
		"stats": {"horde_rate": 50}},
	{"id": "eclipse", "title": "ECLIPSE", "color": Color(0.6, 0.4, 1.0),
		"text": "Darkness falls. Demons move 25% faster.",
		"stats": {"troop_speed": 25}},
	{"id": "holy_day", "title": "HOLY DAY", "color": Color(1, 0.95, 0.6),
		"text": "The church bells ring. The hero has +25% health this round.",
		"stats": {}, "hero_health": 0.25},
	{"id": "golden_rain", "title": "GOLDEN RAIN", "color": Color(1, 0.85, 0.3),
		"text": "Coins and bones rain from the sky: +40 blood right now.",
		"stats": {}, "blood": 40},
	{"id": "war_council", "title": "WAR COUNCIL", "color": Color(0.9, 0.6, 0.4),
		"text": "Your demons listen closely. Orders cost 50% less mana this round.",
		"stats": {"order_cost": 50}},
]


static func pick_event(round_number: int) -> Dictionary:
	if round_number <= 1 or round_number >= ChampionList.FINAL_ROUND or randf() > EVENT_CHANCE:
		return {}
	return EVENTS[randi() % EVENTS.size()]


## How many cards the chest after "round_number" gives: CHEST_CARDS every CHEST_EVERY rounds.
static func chest_size(round_number: int, _luck: float) -> int:
	return CHEST_CARDS if round_number % CHEST_EVERY == 0 else 0


## The next round after "round_number" that gives a chest.
static func next_chest_round(round_number: int) -> int:
	return round_number - round_number % CHEST_EVERY + CHEST_EVERY


## Random free cards for the chest: commons and rares only (no epics or pacts).
static func chest_cards(count: int, boss: Boss) -> Array:
	var cards: Array = []
	var tries := 0
	# Lucky Chest: a chance that this chest only accepts a rare card.
	var want_rare := randf() < LUCK_RARE_CHANCE * boss.bonus("chest_luck")
	while cards.size() < count and tries < 40:
		tries += 1
		var pick: Array = Upgrades.random_choices(1, boss)
		if pick.is_empty():
			break
		var card: Dictionary = pick[0]
		if want_rare and tries < 30 and card["rarity"] != "rare":
			continue
		if card["rarity"] in ["common", "rare"]:
			cards.append(card)
			Upgrades.apply(card["id"], boss)
	return cards


static func price(card: Dictionary) -> int:
	return SHOP_PRICE.get(card["rarity"], 30)


static func reroll_price(rerolls_done: int) -> int:
	return REROLL_BASE + REROLL_STEP * rerolls_done
