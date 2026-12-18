extends Node2D
## THE GAME MANAGER (attached to the root of main.tscn).
## Every round has three phases:
##   1. PLANNING  - the game is paused. You see the hero and your build.
##   2. HORDES    - an endless horde of demons attacks the hero (wave_manager.gd),
##                  more and more of them. Left click = the boss jumps in early.
##                  After about a minute the boss jumps in by himself.
##   3. BOSS      - the boss fights with WASD/mouse. The horde keeps coming, slower.
##                  Mana summons extra troops with 1-4.
## Hero dies -> the hero "learns" (counter to your biggest damage source),
##              you pick 1 of 3 upgrades, the next round starts.
## Boss dies -> game over screen with the number of rounds survived.

enum Phase { PLANNING, HORDES, BOSS, ROUND_END, GAME_OVER }

signal round_started(round_number: int, hero: Hero)
signal phase_changed(phase: Phase)

const HERO_SCENE := preload("res://scenes/hero.tscn")

## Fraction of the boss's max health restored between rounds.
@export var heal_between_rounds: float = 0.3
## Extra mana for the boss fight (summons with 1-4) for every round after the first.
@export var mana_per_round: float = 15.0
## War spoils: bonus mana next round for how much of the hero's health your
## TROOPS took away (not the boss). All of it = this much mana.
@export var war_spoils_max: float = 30.0

var round_number: int = 0
var phase: Phase = Phase.PLANNING
var hero_counters: Dictionary = {}
var damage_tracker := DamageTracker.new()
var hero: Hero
var is_game_over: bool = false
var rerolls_left: int = 0
## Bonus mana for the next round (war spoils).
var spoils_next_round: float = 0.0
## How many times the hero only got tougher instead of learning a counter.
var hero_veteran: int = 0
## Champion traits used so far this run (so the next champion is different).
var used_traits: Array = []
## True once the hero of the final round is beaten.
var run_won: bool = false
## THE HERO REMEMBERS: his name, his titles and his scars (shown before each round).
var hero_name: String = ""
var hero_titles: Array = []
var hero_scars: Array = []
## The counter he learned last round (shown as NEW before the round).
var last_learned: String = ""
## Between rounds (round_extras.gd): the event of the coming round, the companion,
## the last chest, the blood shop and how often it was rerolled this round.
var next_event: Dictionary = {}
var active_event: Dictionary = {}
var companion: Companion
var last_chest: Array = []
var shop_items: Array = []
var shop_rerolls: int = 0
var evolved_now: Array = []

@onready var units: Node2D = $Units
@onready var boss: Boss = $Units/Boss
@onready var wave_manager: WaveManager = $WaveManager
@onready var landing_marker: Node2D = $LandingMarker
@onready var hud = $HUD
@onready var planning_screen = $PlanningScreen
@onready var round_screen = $RoundScreen
@onready var game_over_screen = $GameOverScreen
@onready var camera: Camera2D = $Camera2D

var _base_max_mana: float = 0.0
## The boss on the sideline giving orders during the horde (horde_control.gd).
var horde_control: HordeControl


func _ready() -> void:
	boss.died.connect(_on_boss_died)
	boss.landed.connect(_on_boss_landed)
	planning_screen.plan_confirmed.connect(_on_plan_confirmed)
	round_screen.upgrade_chosen.connect(_on_upgrade_chosen)
	wave_manager.horde_time_up.connect(_on_horde_time_up)
	_base_max_mana = boss.max_mana
	Progress.apply_perks(boss)
	rerolls_left = int(boss.bonus("rerolls"))
	hero_name = HeroCounters.NAMES[randi() % HeroCounters.NAMES.size()]
	horde_control = HordeControl.new()
	horde_control.name = "HordeControl"
	add_child(horde_control)
	horde_control.setup(self, boss)
	hud.setup(self, boss)
	landing_marker.radius = boss.landing_radius * Arena.PX
	if "--autotest" in OS.get_cmdline_user_args():
		add_child(load("res://scripts/debug/autotest.gd").new())
	start_round(1)


func _set_phase(new_phase: Phase) -> void:
	phase = new_phase
	landing_marker.visible = phase == Phase.HORDES
	phase_changed.emit(phase)


# ---------------------------------------------------------------- 1. Planning

func start_round(number: int) -> void:
	round_number = number
	boss.current_round = number
	damage_tracker.reset()
	boss.leave_arena()
	# The mana budget grows every round. Upgrades ("War Chest") and war spoils add to it.
	boss.max_mana = roundf((_base_max_mana + mana_per_round * (number - 1) + boss.bonus("mana_budget")) * maxf(boss.mult("mana_budget_pct"), 0.3) + spoils_next_round)
	boss.mana = boss.max_mana
	spoils_next_round = 0.0

	hero = HERO_SCENE.instantiate()
	units.add_child(hero)
	hero.global_position = Arena.hero_door()
	hero.face_towards(Vector2.ZERO)
	var traits := ChampionList.pick_traits(round_number, used_traits)
	hero.hero_class = ChampionList.pick_class(round_number)
	used_traits.append_array(traits)
	hero.setup(round_number, hero_counters, hero_veteran, traits)
	_start_event()
	_add_companion()
	camera.snap()
	hero.damaged.connect(_on_hero_damaged)
	hero.died.connect(_on_hero_died)
	round_started.emit(round_number, hero)
	print("Round %d: %s (%s) has %d health, %.1f damage, veteran %d, traits %s, counters %s" % [
		round_number, ChampionList.hero_title(round_number, traits), hero.hero_class, hero.max_health, hero.damage, hero_veteran, traits, hero_counters])

	_set_phase(Phase.PLANNING)
	get_tree().paused = true
	planning_screen.open(round_number, hero, boss)


# ---------------------------------------------------------------- 2. Hordes

func _on_plan_confirmed(_waves: Array) -> void:
	get_tree().paused = false
	_set_phase(Phase.HORDES)
	hero.active = true
	wave_manager.start(boss, round_number)
	horde_control.start()
	print("The horde is unleashed (weights %s, intensity %.2f)" % [wave_manager.get_weights(), wave_manager.get_intensity()])


## The horde had its time: the boss jumps in by himself, next to the hero.
func _on_horde_time_up() -> void:
	if phase != Phase.HORDES or not is_instance_valid(hero):
		return
	var target := hero.global_position + Vector2(0, 2.5 * Arena.PX)
	if not boss.controlled_by_ai:
		target = boss.get_mouse_ground_point()
	jump_in(target)


func _process(delta: float) -> void:
	if phase == Phase.HORDES:
		if not boss.controlled_by_ai:
			landing_marker.global_position = boss.get_mouse_ground_point()
		# Rage: the hero is surrounded by many troops.
		if is_instance_valid(hero) and not hero.is_dead:
			var close := 0
			for minion in get_tree().get_nodes_in_group("minions"):
				if Arena.meters(minion.global_position, hero.global_position) < 3.5:
					close += 1
			if close >= boss.surround_count:
				boss.add_rage(boss.rage_surrounded_per_second * delta)


func _unhandled_input(event: InputEvent) -> void:
	if phase != Phase.HORDES or boss.controlled_by_ai:
		return
	if event.is_action_pressed("attack"):
		jump_in(boss.get_mouse_ground_point())


# ---------------------------------------------------------------- 3. Boss fight

## The boss jumps in at "target" (pixels). The horde keeps coming, slower.
func jump_in(target: Vector2) -> void:
	if phase != Phase.HORDES:
		return
	wave_manager.enter_boss_phase()
	horde_control.stop()
	if is_instance_valid(hero):
		print("Jumping in with %d rage after %d troops. Hero health %d / %d (%d fps, %d alive, %d demon nodes made, %d reused)" % [boss.rage, wave_manager.spawned_total, hero.health, hero.max_health, Engine.get_frames_per_second(), get_tree().get_nodes_in_group("minions").size(), boss.pool_made, boss.pool_reused])
	_set_phase(Phase.BOSS)
	boss.jump_in(target)


func _on_boss_landed() -> void:
	# Rally: the troops that are still alive fight harder now that their boss is here.
	var rallied := 0
	for minion in get_tree().get_nodes_in_group("minions"):
		(minion as Minion).rally(boss.rally_damage_bonus * boss.mult("rally_bonus"), boss.rally_speed_bonus)
		rallied += 1
	if rallied > 0:
		Effects.spawn_text(units, boss.global_position + Vector2(0, -6.0 * Arena.PX), "%d TROOPS RALLY!" % rallied, Color(1, 0.8, 0.3), 56)
	if is_instance_valid(hero):
		print("Boss jumped in. Hero health left: %d / %d" % [hero.health, hero.max_health])


func _on_hero_damaged(amount: float, source: String) -> void:
	damage_tracker.record(amount, source)


# ---------------------------------------------------------------- Round end

func _on_hero_died(_unit: Unit) -> void:
	if is_game_over:
		return
	var hero_max_health := hero.max_health
	wave_manager.stop()
	horde_control.stop()
	_set_phase(Phase.ROUND_END)
	Engine.time_scale = Effects.base_time_scale * 0.3
	Effects.spawn_text(units, hero.global_position + Vector2(0, -3.0 * Arena.PX), "HERO SLAIN", Color(1, 0.3, 0.2), 90)
	await get_tree().create_timer(0.6, true, false, true).timeout
	Engine.time_scale = Effects.base_time_scale
	await get_tree().create_timer(1.0).timeout
	if is_game_over:
		return
	_clear_minions()
	_end_round_extras()

	# The final hero is dead: YOU WIN the run.
	if round_number >= ChampionList.FINAL_ROUND:
		run_won = true
		is_game_over = true
		_set_phase(Phase.GAME_OVER)
		print("VICTORY after round %d!" % round_number)
		var souls := Progress.finish_run(round_number, hero_counters, true)
		get_tree().paused = true
		game_over_screen.show_victory(round_number, boss, souls)
		return

	var top_source := damage_tracker.get_top_source()
	var learn := learn_from_round(top_source)
	if top_source != "":
		_remember(top_source)
	var counter: String = learn["counter"]
	var learn_message: String = learn["message"]
	last_learned = counter
	print("Round %d won. Damage to hero: %s -> %s" % [round_number, damage_tracker.totals, learn_message])

	# War spoils: bonus mana next round for what your troops did.
	var troop_damage := 0.0
	for source in damage_tracker.totals:
		if source != "boss":
			troop_damage += damage_tracker.totals[source]
	var troop_share := clampf(troop_damage / hero_max_health, 0.0, 1.0)
	spoils_next_round = roundf(troop_share * war_spoils_max)
	print("  War spoils: troops did %d%% of the hero's health -> +%d mana next round" % [roundi(troop_share * 100.0), spoils_next_round])

	get_tree().paused = true
	round_screen.set_spoils(troop_share, spoils_next_round)
	_open_chest_and_shop()
	round_screen.show_round_end(round_number, damage_tracker.totals, top_source, counter, learn_message, roll_upgrades(), boss)
	round_screen.show_extras(self)


func roll_upgrades() -> Array:
	return Upgrades.random_choices(3 + int(boss.bonus("upgrade_choices")), boss)


func reroll_upgrades() -> Array:
	if rerolls_left <= 0:
		return []
	rerolls_left -= 1
	return roll_upgrades()


func _on_upgrade_chosen(upgrade_id: String) -> void:
	var unlocked := Upgrades.apply(upgrade_id, boss)
	for synergy in unlocked:
		print("  SYNERGY unlocked: %s (%s %d)" % [synergy["title"], synergy["tag"], synergy["tier"]])
	boss.heal(boss.max_health * (heal_between_rounds + boss.bonus("round_heal") / 100.0))
	get_tree().paused = false
	start_round(round_number + 1)


func _on_boss_died(_unit: Unit) -> void:
	wave_manager.stop()
	horde_control.stop()
	is_game_over = true
	_set_phase(Phase.GAME_OVER)
	var rounds_survived := round_number - 1
	print("Game over. Rounds survived: %d" % rounds_survived)
	var souls := Progress.finish_run(rounds_survived, hero_counters)
	await get_tree().create_timer(1.5).timeout
	get_tree().paused = true
	game_over_screen.show_game_over(rounds_survived, hero_counters, souls)


func _clear_minions() -> void:
	for minion in get_tree().get_nodes_in_group("minions"):
		minion.put_away()


## The hero survived... in memory: he gets a title and a scar from what hurt him most.
func _remember(top_source: String) -> void:
	var title: String = HeroCounters.TITLE_FOR_SOURCE.get(top_source, "")
	if title != "" and not hero_titles.has(title):
		hero_titles.append(title)
		if hero_titles.size() > 3:
			hero_titles.pop_front()
	var place: String = HeroCounters.SCAR_PLACES[randi() % HeroCounters.SCAR_PLACES.size()]
	hero_scars.append("a scar %s from %s (round %d)" % [place, HeroCounters.SOURCE_PHRASE.get(top_source, top_source), round_number])


## "Sir Aldric, Imp-Slayer, Sky-Hunter"
func hero_full_name() -> String:
	return ", ".join([hero_name] + hero_titles)


## THE HERO LEARNS (see hero_counters.gd for the rules).
## Returns {"counter": counter learned or "", "message": text for the round screen}.
func learn_from_round(top_source: String) -> Dictionary:
	if top_source == "":
		return {"counter": "", "message": "The hero learned nothing this time."}
	var total := 0.0
	for source in damage_tracker.totals:
		total += damage_tracker.totals[source]
	var share: float = damage_tracker.totals[top_source] / maxf(total, 1.0)
	var counter: String = HeroCounters.COUNTER_FOR_SOURCE[top_source]
	# Damage spread out: no clear lesson, he just gets tougher.
	if share < HeroCounters.LEARN_SHARE:
		hero_veteran += 1
		return {"counter": "", "message": "Your attacks were too varied to learn from - but he became a hardened Veteran (+%d%% health and damage)." % roundi(Hero.VETERAN_BONUS * 100)}
	var level: int = hero_counters.get(counter, 0)
	if level >= HeroCounters.MAX_LEVEL:
		hero_veteran += 1
		return {"counter": "", "message": "His %s can't get any better - so he became a hardened Veteran instead." % HeroCounters.level_name(counter, level)}
	var dropped := ""
	if level == 0 and hero_counters.size() >= HeroCounters.MAX_CARRIED:
		dropped = hero_counters.keys()[0]
	if dropped != "":
		hero_counters.erase(dropped)
	# Re-insert, so the counter he just used counts as his newest.
	hero_counters.erase(counter)
	hero_counters[counter] = level + 1
	var message := HeroCounters.learn_message(top_source, counter, level + 1)
	if dropped != "":
		message += "\nTo carry it, he dropped his %s!" % HeroCounters.INFO[dropped]["name"]
	return {"counter": counter, "message": message}


# ---------------------------------------------------------------- Between rounds (round_extras.gd)

## The event picked last round happens now (Blood Moon, Holy Day...).
func _start_event() -> void:
	active_event = next_event
	next_event = {}
	if active_event.is_empty():
		return
	boss.add_stats(active_event.get("stats", {}))
	if active_event.has("hero_health"):
		hero.max_health *= 1.0 + active_event["hero_health"]
		hero.health = hero.max_health
		hero.health_changed.emit(hero.health, hero.max_health)
	boss.blood += active_event.get("blood", 0)
	print("  EVENT: %s" % active_event["title"])


## Champion rounds 4 and 8: the hero brings a companion (a priest or an archer).
func _add_companion() -> void:
	companion = null
	if not RoundExtras.COMPANION_ROUNDS.has(round_number):
		return
	var kinds := Companion.KINDS.keys()
	companion = Companion.create(kinds[randi() % kinds.size()], hero, round_number)
	units.add_child(companion)
	companion.global_position = hero.global_position + Vector2(-1.5, 1.0) * Arena.PX
	companion.slain.connect(_on_companion_slain)
	print("  COMPANION: %s (%d health)" % [companion.display_name(), companion.max_health])


## You killed the companion while the hero still stands: rage, blood, and a grieving hero.
func _on_companion_slain(c: Companion) -> void:
	if not is_instance_valid(hero) or hero.is_dead:
		return
	boss.add_rage(Companion.KILL_REWARD_RAGE)
	boss.blood += Companion.KILL_REWARD_BLOOD
	hero.grief = Companion.GRIEF_VULN
	Effects.spawn_text(units, c.global_position + Vector2(0, -2.5 * Arena.PX),
		"%s SLAIN!  +%d blood" % [c.display_name().to_upper(), Companion.KILL_REWARD_BLOOD], Color(1, 0.85, 0.3), 60)
	Effects.spawn_text(units, hero.global_position + Vector2(0, -3.2 * Arena.PX), "The hero grieves...", Color(0.7, 0.7, 1.0), 44)
	Effects.shake_camera(get_viewport(), 0.3, 0.3)
	print("  Companion slain while the hero lived: +%d rage, +%d blood" % [Companion.KILL_REWARD_RAGE, Companion.KILL_REWARD_BLOOD])


## The round is over: the event ends and the companion leaves.
func _end_round_extras() -> void:
	if not active_event.is_empty():
		var undo := {}
		var stats: Dictionary = active_event.get("stats", {})
		for stat in stats:
			undo[stat] = -float(stats[stat])
		boss.add_stats(undo)
		active_event = {}
	if companion and is_instance_valid(companion):
		companion.queue_free()
	companion = null


## After the hero falls: blood for the round, a free chest, a fresh shop and next round's event.
func _open_chest_and_shop() -> void:
	boss.blood += RoundExtras.BLOOD_PER_ROUND
	var families_before := boss.tag_counts.duplicate()
	var size := RoundExtras.chest_size(round_number, boss.bonus("chest_luck"))
	last_chest = RoundExtras.chest_cards(size, boss)
	var titles: Array = []
	for card in last_chest:
		titles.append(card["title"])
	print("  CHEST: %d cards %s" % [last_chest.size(), titles])
	_check_evolutions(families_before)
	shop_rerolls = 0
	shop_items = Upgrades.random_choices(RoundExtras.SHOP_SIZE, boss)
	next_event = RoundExtras.pick_event(round_number + 1)


## Demon types whose family just reached Minion.EVOLVE_AT cards.
func _check_evolutions(families_before: Dictionary) -> void:
	evolved_now = []
	for troop_type in WaveManager.FAMILY_FOR_TROOP:
		var family: String = WaveManager.FAMILY_FOR_TROOP[troop_type]
		if families_before.get(family, 0) < Minion.EVOLVE_AT and boss.tag_count(family) >= Minion.EVOLVE_AT:
			evolved_now.append(troop_type)
	if not evolved_now.is_empty():
		print("  EVOLVED: %s" % [evolved_now])


## Blood shop: buy one card. Returns true if it worked.
func buy_shop_item(index: int) -> bool:
	if index < 0 or index >= shop_items.size() or shop_items[index] == null:
		return false
	var card: Dictionary = shop_items[index]
	var cost := RoundExtras.price(card)
	if boss.blood < cost:
		return false
	boss.blood -= cost
	var families_before := boss.tag_counts.duplicate()
	for synergy in Upgrades.apply(card["id"], boss):
		print("  SYNERGY unlocked: %s (%s %d)" % [synergy["title"], synergy["tag"], synergy["tier"]])
	_check_evolutions(families_before)
	shop_items[index] = null
	print("  SHOP: bought %s for %d blood" % [card["title"], cost])
	return true


## Blood shop: new cards. Every reroll this round costs more.
func reroll_shop() -> bool:
	var cost := RoundExtras.reroll_price(shop_rerolls)
	if boss.blood < cost:
		return false
	boss.blood -= cost
	shop_rerolls += 1
	shop_items = Upgrades.random_choices(RoundExtras.SHOP_SIZE, boss)
	return true
