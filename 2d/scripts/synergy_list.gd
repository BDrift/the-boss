class_name SynergyList
## ===================================================================
##  SYNERGIES - ALL IN THIS FILE.
## ===================================================================
## Every upgrade card has a family ("tag" in upgrade_list.gd). When you have
## picked 4 cards of the same family you unlock its first synergy, and at 7
## cards its second one (TIERS). A synergy is a big bonus that changes how that build
## plays, so it pays to stick to a style (like Brotato's item sets).
##
## Each family has:
##   "name"   Shown on the cards and the round screen.
##   "color"  Colour of the family on the cards.
##   4 / 7    The synergy unlocked at 4 and at 7 cards (the keys match TIERS):
##              "title", "text", and "stats" (stat -> value, same stat names
##              as in upgrade_list.gd). Optional "duel_text": the wording in the hunt duel.

## Cards of one family needed for its two synergies (Dec 20: was 3 and 5, the build grew too fast).
const TIERS := [4, 7]

const ALL := {
	"swarm": {
		"name": "Swarm", "color": Color(1.0, 0.45, 0.3),
		4: {"title": "Brood", "text": "Dying imps have a 30% chance to rise again.", "stats": {"imp_rebirth": 30}},
		7: {"title": "Endless Brood", "text": "+3 imps per pack, and the imp swarm bonus can go twice as high.", "duel_text": "The imp swarm bonus can go twice as high. (The duel brings no extra imps.)", "stats": {"imp_count": 3, "swarm_cap": 100}},
	},
	"poison": {
		"name": "Poison", "color": Color(0.55, 0.95, 0.35),
		4: {"title": "Plague", "text": "Poison stacks: up to 3 doses on the hero at once.", "stats": {"poison_stacks": 2}},
		7: {"title": "Pestilence", "text": "A poisoned hero takes 25% more damage from everything.", "stats": {"poisoned_vuln": 25}},
	},
	"brute": {
		"name": "Brute", "color": Color(1.0, 0.65, 0.2),
		4: {"title": "Stampede", "text": "Brutes take 30% less damage.", "stats": {"brute_armor": 30}},
		7: {"title": "Wrecking Crew", "text": "A staggered hero takes 50% more damage from everything.", "stats": {"stagger_vuln": 50}},
	},
	"flyer": {
		"name": "Flyer", "color": Color(0.65, 0.6, 1.0),
		4: {"title": "Murder of Gargoyles", "text": "Gargoyles dive 35% more often.", "stats": {"dive_haste": 35}},
		7: {"title": "Petrifying Dive", "text": "Every dive staggers the hero for 0.6 seconds.", "stats": {"dive_stun": 0.6}},
	},
	"beast": {
		"name": "Beast", "color": Color(1.0, 0.55, 0.3),
		4: {"title": "Pack Hunters", "text": "Hounds charge and shades blink 40% more often.", "stats": {"charge_haste": 40, "blink_haste": 40}},
		7: {"title": "Night Terror", "text": "Every hound charge and shade blink staggers the hero for 0.4 seconds.", "stats": {"beast_stun": 0.4}},
	},
	"fire": {
		"name": "Fire", "color": Color(1.0, 0.7, 0.3),
		4: {"title": "Burning", "text": "Fireballs and explosions set the hero on fire (6 damage per second).", "stats": {"fire_burn": 6}},
		7: {"title": "Inferno Horde", "text": "EVERY demon bursts into flames when it dies (12 damage).", "stats": {"death_burst": 12}},
	},
	"horde": {
		"name": "Horde", "color": Color(0.95, 0.85, 0.4),
		4: {"title": "Warband", "text": "The rally when you land is twice as strong.", "stats": {"rally_bonus": 100}},
		7: {"title": "Legion", "text": "The horde comes 20% faster, and ALL demons +15% health.", "duel_text": "ALL demons +15% health.", "stats": {"horde_rate": 20, "troop_health": 15}},
	},
	"boss": {
		"name": "Boss", "color": Color(1.0, 0.35, 0.25),
		4: {"title": "Iron Will", "text": "The boss takes 15% less damage.", "stats": {"boss_armor": 15}},
		7: {"title": "Aftershock", "text": "Every Reap hits a second time, with 50% damage.", "duel_text": "Your Ground Slam is followed by a wider second ring with 50% damage.", "stats": {"slam_aftershock": 50}},
	},
	"mana": {
		"name": "Mana", "color": Color(0.4, 0.65, 1.0),
		4: {"title": "Tithe", "text": "+25% mana in the boss fight, and it refills 30% faster.", "stats": {"mana_budget_pct": 25, "mana_regen": 30}},
		7: {"title": "Blood Money", "text": "Troops cost 15% less, and +2 mana when a troop dies.", "stats": {"troop_cost": 15, "mana_per_death": 2}},
	},
	"spell": {
		"name": "Spell", "color": Color(0.85, 0.45, 1.0),
		4: {"title": "Archmage", "text": "Spell cooldowns 30% shorter.", "stats": {"spell_cooldown": 30}},
		7: {"title": "Cataclysm", "text": "Fear Roar deals 80 damage, Fire Rain is 40% bigger.", "stats": {"fear_damage": 80, "fire_rain_radius": 40}},
	},
}


## The next tier (3 or 5) a family with "count" cards is working towards, or -1.
static func next_tier(count: int) -> int:
	for tier in TIERS:
		if count < tier:
			return tier
	return -1


static func family_name(tag: String) -> String:
	return ALL[tag]["name"] if ALL.has(tag) else tag.capitalize()


static func family_color(tag: String) -> Color:
	return ALL[tag]["color"] if ALL.has(tag) else Color.WHITE
