extends Node2D
## THE GAME MANAGER (attached to the root of main.tscn).
## Every round:
##   1. PLANNING  - the game is paused. A new hero arrives: you see what he remembers.
##   2. FIGHT     - the boss lands in the arena and fights the WHOLE round, inside an
##                  endless horde (wave_manager.gd). Demon hits put MARKS on the hero,
##                  the boss's REAP uses them up (an EXECUTION at 6+ marks).
##                  Orders (1-4) and Shift Gates (Shift) steer the horde (horde_control.gd).
## Hero dies -> the hero "learns" (counter to your biggest damage source), then THE ALTAR
##              (round_screen.gd): pick 1 of 3 cards, chest, blood shop, DESCEND.
## Boss dies -> game over screen with the number of rounds survived.
## (Phase.HORDES is no longer used: the boss is in the arena from the start.)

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
## Duel test: what the hero has adapted to (newest last, at most HeroAdapt.MAX_SLOTS).
## Kept from hero to hero (they remember), cleared by F5.
var hero_adaptations: Array = []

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
	boss.reaped.connect(_on_boss_reaped)
	_base_max_mana = boss.max_mana
	Progress.apply_perks(boss)
	rerolls_left = int(boss.bonus("rerolls"))
	hero_name = HeroCounters.NAMES[randi() % HeroCounters.NAMES.size()]
	Pronouns.female = Pronouns.is_female_name(hero_name)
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
	hero.adaptations = hero_adaptations
	hero.setup(round_number, {} if Features.duel_test_mode else hero_counters, hero_veteran, traits)
	_start_event()
	_add_companion()
	camera.snap()
	hero.damaged.connect(_on_hero_damaged)
	hero.died.connect(_on_hero_died)
	round_started.emit(round_number, hero)
	print("Round %d: %s (%s) has %d health, %.1f damage, veteran %d, traits %s, counters %s" % [
		round_number, ChampionList.hero_title(round_number, traits), hero.hero_class, hero.max_health, hero.damage, hero_veteran, traits, hero_counters])

	hero.scarred.connect(_on_hero_scarred)
	hud.visible = true
	_set_phase(Phase.PLANNING)
	get_tree().paused = true
	planning_screen.open(round_number, hero, boss)


# ---------------------------------------------------------------- 2. Hordes

## The round starts: the boss lands in the arena (south of the middle), the hero
## walks in from the north door, and the horde starts pouring in.
func _on_plan_confirmed(_waves: Array) -> void:
	get_tree().paused = false
	_set_phase(Phase.BOSS)
	hero.active = true
	round_time = 0.0
	executions = 0
	wave_manager.start(boss, round_number)
	horde_control.start()
	boss.jump_in(BOSS_START * Arena.PX)
	print("Round %d fight starts (weights %s, intensity %.2f)" % [round_number, wave_manager.get_weights(), wave_manager.get_intensity()])


## Where the boss lands at the start of a round (meters).
const BOSS_START := Vector2(0.0, 5.0)
## Seconds since the fight started, and Executions this round (for the log and the altar).
var round_time: float = 0.0
var executions: int = 0


## A Reap broke one of the hero's scar lines (75 / 50 / 25 %): he staggers, your
## demons go into a FRENZY, and you get blood and rage.
func _on_hero_scarred(index: int) -> void:
	if not is_instance_valid(hero) or hero.is_dead:
		return
	if not Features.duel_test_mode:
		hero.stagger(1.2)  # Duel: no free openings, you have to set them up.
	boss.blood += RoundExtras.BLOOD_PER_SCAR
	boss.add_rage(15.0)
	for node in ([] if Features.duel_test_mode else Minion.all_alive(get_tree())):
		var m := node as Minion
		if not m.is_dead:
			m.give_order("swarm", 4.0)
	var labels := ["FIRST SCAR", "SECOND SCAR", "THIRD SCAR"]
	Effects.spawn_text(units, hero.global_position + Vector2(0, -4.4 * Arena.PX), labels[mini(index, 2)], Color(0.95, 0.15, 0.2), 70)
	if not Features.duel_test_mode:
		Effects.spawn_text(units, hero.global_position + Vector2(0, -2.8 * Arena.PX), "the horde goes into a frenzy", Color(1, 0.6, 0.5), 32)
	Effects.spawn_decal(units, hero.global_position, 1.6, Color(0.5, 0.02, 0.05, 0.55), 20.0)
	Effects.shake_camera(get_viewport(), 0.3, 0.3)


# ---------------------------------------------------------------- Duel test debug keys
## F5 reset the fight, F6 force an adaptation (3-in-a-row), F7 set up an Execution.
func _unhandled_input(event: InputEvent) -> void:
	if not Features.duel_test_mode or phase != Phase.BOSS:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if not is_instance_valid(hero) or hero.is_dead or boss.is_dead:
		return
	match (event as InputEventKey).keycode:
		KEY_F5:
			_reset_fight()
		KEY_F6:
			hero.force_adapt()
		KEY_F7:
			hero.debug_setup_execution()
			Effects.spawn_text(units, boss.global_position + Vector2(0, -4.0 * Arena.PX), "EXECUTION READY - HEAVY BREAK NOW", Color(1.0, 0.8, 0.3), 46, true)
		_:
			return
	get_viewport().set_input_as_handled()


func _reset_fight() -> void:
	_clear_minions()
	hero_adaptations.clear()
	hero.debug_reset()
	boss.debug_reset()
	boss.global_position = BOSS_START * Arena.PX
	damage_tracker.reset()
	round_time = 0.0
	executions = 0
	for t in horde_control.cooldowns:
		horde_control.cooldowns[t] = 0.0
	wave_manager.start(boss, round_number)
	Effects.spawn_text(units, Vector2(0, -2.0 * Arena.PX), "FIGHT RESET", Color(0.9, 0.85, 0.75), 70, true)


func _on_boss_reaped(marks: float, execution: bool) -> void:
	if execution:
		executions += 1


func _process(delta: float) -> void:
	if phase == Phase.BOSS:
		round_time += delta
		# Rage: the hero is surrounded by many troops.
		if is_instance_valid(hero) and not hero.is_dead and not Features.duel_test_mode:
			var close := 0
			for minion in get_tree().get_nodes_in_group("minions"):
				if Arena.meters(minion.global_position, hero.global_position) < 3.5:
					close += 1
			if close >= boss.surround_count:
				boss.add_rage(boss.rage_surrounded_per_second * delta)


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
	if Features.duel_test_mode and is_instance_valid(hero) and hero.max_health > 0.0:
		boss.on_duel_hit(amount / hero.max_health * 100.0)  # Rage: you hit him.
		return
	# Rage: your demons hurting the hero makes the boss angrier.
	if source != "boss" and is_instance_valid(hero) and hero.max_health > 0.0:
		boss.add_rage(boss.rage_per_hero_damage_percent * amount / hero.max_health * 100.0)


# ---------------------------------------------------------------- Round end

func _on_hero_died(_unit: Unit) -> void:
	if is_game_over:
		return
	var hero_max_health := hero.max_health
	print("Hero %d slain after %.1f s: %d executions, %d orders, %d gate shifts, boss health %d / %d, %d demons, %d fps" % [
		round_number, round_time, executions, horde_control.orders_given, horde_control.gate_shifts,
		boss.health, boss.max_health, wave_manager.spawned_total, Engine.get_frames_per_second()])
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
	_open_chest_and_shop()
	hud.visible = false
	round_screen.open_altar(self, {
		"round": round_number, "totals": damage_tracker.totals.duplicate(), "top_source": top_source,
		"counter": counter, "message": learn_message, "choices": roll_upgrades(),
		"troop_share": troop_share, "spoils": spoils_next_round, "time": round_time, "executions": executions,
	})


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
	if Features.duel_test_mode:
		# Duel test: no new counters. He keeps what he adapted to during the fight.
		if hero_adaptations.is_empty():
			return {"counter": "", "message": Pronouns.fit("You kept him guessing - he adapted to nothing.")}
		var names := []
		for kind in hero_adaptations:
			names.append(HeroAdapt.display_name(kind))
		return {"counter": "", "message": Pronouns.fit("He remembers how you fight: ") + ", ".join(names) + "."}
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
		return {"counter": "", "message": Pronouns.fit("Your attacks were too varied to learn from - but he became a hardened Veteran (+%d%% health and damage)." % roundi(Hero.VETERAN_BONUS * 100))}
	var level: int = hero_counters.get(counter, 0)
	if level >= HeroCounters.MAX_LEVEL:
		hero_veteran += 1
		return {"counter": "", "message": Pronouns.fit("His %s can't get any better - so he became a hardened Veteran instead." % HeroCounters.level_name(counter, level))}
	var dropped := ""
	if level == 0 and hero_counters.size() >= HeroCounters.MAX_CARRIED:
		dropped = hero_counters.keys()[0]
	if dropped != "":
		hero_counters.erase(dropped)
	# Re-insert, so the counter he just used counts as his newest.
	hero_counters.erase(counter)
	hero_counters[counter] = level + 1
	var message := Pronouns.fit(HeroCounters.learn_message(top_source, counter, level + 1))
	if dropped != "":
		message += Pronouns.fit("\nTo carry it, he dropped his %s!" % HeroCounters.INFO[dropped]["name"])
	return {"counter": counter, "message": message}


# ---------------------------------------------------------------- Between rounds (round_extras.gd)

## The event picked last round happens now (Blood Moon, Holy Day...).
func _start_event() -> void:
	if not Features.EVENTS:
		next_event = {}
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
	if not Features.COMPANIONS or not RoundExtras.COMPANION_ROUNDS.has(round_number):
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
	next_event = RoundExtras.pick_event(round_number + 1) if Features.EVENTS else {}


## Demon types whose family just reached Minion.EVOLVE_AT cards.
func _check_evolutions(families_before: Dictionary) -> void:
	evolved_now = []
	if not Features.EVOLUTIONS:
		return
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
