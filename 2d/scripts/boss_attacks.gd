class_name BossAttacks
## YOUR ATTACK ARSENAL (hunt duel, Features.duel_test_mode).
##
## Left click (3-hit combo), right click (Ground Slam) and Space (dash) are always yours.
## Q, E and R are 3 FREE SLOTS: you pick which attacks go there. Buy new attacks
## with blood at The Altar (WAR ARSENAL button) and swap them between rounds.
## The attacks themselves are in boss.gd (look for "try_" + the id).
## The hero remembers what you use (hero_adapt.gd), so a fixed build gets read.

## The order they are shown in.
const ORDER := ["beam", "lava", "spikes", "fire_thrust", "horn_charge", "earthquake", "wing_beat"]
## What you own and wear at the start of a run.
const START := ["beam", "lava", "spikes"]
const KEYS := ["Q", "E", "R"]

const INFO := {
	"beam": {"name": "Fire Beam", "cost": 0, "color": Color(1.0, 0.45, 0.15),
		"text": "A long beam you steer with the mouse. You turn slowly while it burns. Marks him."},
	"lava": {"name": "Lava Pool", "cost": 0, "color": Color(0.95, 0.35, 0.05),
		"text": "A pool at the mouse (max 3). Never kills: closes his escape lanes and drains his stamina."},
	"spikes": {"name": "Bone Spikes", "cost": 0, "color": Color(0.9, 0.85, 0.7),
		"text": "A line of spikes toward the mouse. A hit PINS him for a moment."},
	"fire_thrust": {"name": "Fire Thrust", "cost": 20, "color": Color(1.0, 0.6, 0.2),
		"text": "A short, fast cone of fire in front of you. A hit burns 2 marks onto him."},
	"horn_charge": {"name": "Horn Charge", "cost": 25, "color": Color(0.85, 0.3, 0.3),
		"text": "Lower your horns and charge 8 m in a straight line. Gores him; into a wall = knocked down."},
	"earthquake": {"name": "Earthquake", "cost": 30, "color": Color(0.8, 0.6, 0.35),
		"text": "A ring of broken ground around you. Safe close to you, deadly further out. Knocks him down."},
	"wing_beat": {"name": "Wing Beat", "cost": 25, "color": Color(0.7, 0.6, 1.0),
		"text": "A huge gust that throws him away. Into a wall or into lava = knocked down."},
}


static func name_of(id: String) -> String:
	return INFO[id]["name"] if INFO.has(id) else "-"


static func color_of(id: String) -> Color:
	return INFO[id]["color"] if INFO.has(id) else Color.WHITE
