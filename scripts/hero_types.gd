class_name HeroTypes
## THE HERO TYPES in the duel: Knight, Archer and Priest. Each type has its
## own attack patterns (hero_moves.gd), its own colour and a prop.
## All numbers for the attacks are in data/duel_settings.tres.
##
## PHASES: every hero starts with his "phase1" attacks. Below 66 % health he
## also uses his "phase2" attacks, and below 33 % he is ENRAGED (faster
## combos, but longer openings afterwards). See duel_settings.gd.
##
## NEW MODELS: put an animated model called archer.glb or priest.glb (made
## the same way as hero.glb: height 1, anims idle/walk/attack) in
## assets/trellis/animated/ and that hero type uses it automatically.
## Until then every type uses hero.glb with its own colour glow and prop.

const ORDER := ["knight", "archer", "priest"]

const INFO := {
	"knight": {
		"title": "The Knight",
		"color": Color(0.55, 0.75, 1.0),
		"text": "Sword and shield. He comes at you with heavy blows.",
		"hint": "Get BEHIND him while he swings. His Shield Throw leaves him without a shield.",
		"model": "knight",
		"health": 1.0,
		"phase1": ["sweep", "leap", "spin_pattern"],
		"phase2": ["chain_strike", "shield_charge", "shield_throw"],
		"keep_distance": 0.0,
	},
	"archer": {
		"title": "The Archer",
		"color": Color(0.55, 1.0, 0.55),
		"text": "Bow and arrows. He keeps his distance and shoots lines.",
		"hint": "Close in on him. Step out of the red lines, then punish.",
		"model": "archer",
		"health": 0.85,
		"phase1": ["piercing_shot", "arrow_rain", "sweep"],
		"phase2": ["triple_shot", "disengage"],
		"keep_distance": -1.0,  # = archer_keep_distance in duel_settings
	},
	"priest": {
		"title": "The Priest",
		"color": Color(1.0, 0.85, 0.4),
		"text": "Holy magic. Rings of light and a sigil that heals him.",
		"hint": "DASH THROUGH his Holy Ring. Break his Healing Sigil fast!",
		"model": "priest",
		"health": 0.95,
		"phase1": ["holy_ring", "light_rain", "sweep"],
		"phase2": ["heal_sigil", "spin_pattern"],
		"keep_distance": -2.0,  # = priest_keep_distance in duel_settings
	},
}

## Shown above his head when he uses an attack the first time in a fight.
const ATTACK_NAMES := {
	"sweep": "SWEEP", "leap": "LEAP", "spin_pattern": "SPIN",
	"chain_strike": "CHAIN STRIKE", "shield_charge": "SHIELD CHARGE", "shield_throw": "SHIELD THROW",
	"piercing_shot": "PIERCING SHOT", "triple_shot": "TRIPLE SHOT", "disengage": "DISENGAGE",
	"arrow_rain": "ARROW RAIN", "light_rain": "LIGHT RAIN", "holy_ring": "HOLY RING - DASH THROUGH!",
	"heal_sigil": "HEALING SIGIL - BREAK IT!",
}

## Where an attack makes sense: [min, max] distance to you (edge to edge).
const ATTACK_RANGE := {
	"sweep": [0.0, 3.6], "spin_pattern": [0.0, 2.4], "leap": [3.0, 10.0],
	"chain_strike": [0.0, 3.0], "shield_charge": [3.5, 11.0], "shield_throw": [3.0, 10.5],
	"piercing_shot": [3.0, 16.0], "triple_shot": [3.0, 16.0], "disengage": [0.0, 3.2],
	"arrow_rain": [0.0, 15.0], "light_rain": [0.0, 15.0], "holy_ring": [0.0, 8.5],
	"heal_sigil": [0.0, 99.0],
}


## The hero type for a round ("rotate" in duel_settings = take turns).
static func for_round(round_number: int) -> String:
	var setting: String = DuelSettings.current().hero_type
	if setting != "rotate" and INFO.has(setting):
		return setting
	return ORDER[(round_number - 1) % ORDER.size()]


## How far away this type likes to fight (0 = right in your face).
static func keep_distance(type: String) -> float:
	var value: float = INFO[type]["keep_distance"]
	if value == -1.0:
		return DuelSettings.current().archer_keep_distance
	if value == -2.0:
		return DuelSettings.current().priest_keep_distance
	return value


## The model for a type: models/trellis/<type>.tscn or
## assets/trellis/animated/<type>.glb if you made one, else null (= hero.glb).
static func custom_model(type: String) -> Node3D:
	var model_name: String = INFO[type]["model"]
	var scene_path := "res://models/trellis/%s.tscn" % model_name
	if ResourceLoader.exists(scene_path):
		return (load(scene_path) as PackedScene).instantiate()
	var glb_path := "res://assets/trellis/animated/%s.glb" % model_name
	if ResourceLoader.exists(glb_path):
		# Same setup as the hero: the hero model scene with its mesh swapped.
		var wrapper := (load("res://models/trellis/hero.tscn") as PackedScene).instantiate() as Node3D
		var old_mesh := wrapper.get_node("Body/Mesh") as Node3D
		var new_mesh := (load(glb_path) as PackedScene).instantiate() as Node3D
		new_mesh.transform = old_mesh.transform
		new_mesh.name = "Mesh"
		var body := wrapper.get_node("Body")
		body.remove_child(old_mesh)
		old_mesh.free()
		body.add_child(new_mesh)
		return wrapper
	return null
