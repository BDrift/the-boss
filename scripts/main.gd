extends Node3D
## THE GAME MANAGER (attached to the root of main.tscn).
## Every round has three phases:
##   1. PLANNING  - the game is paused. The War Table: spend mana to shape the
##                  horde (planning_screen.gd, items in war_table_list.gd).
##   2. HORDES    - mixed demons pour in non-stop (wave_manager.gd). You walk
##                  among them in NORMAL FORM (small and weak): lead them, shove
##                  the hero into them, roar commands. They wear the hero down
##                  and your RAGE fills up (about a minute).
##                  Space = send a pack now. When rage is FULL: F = TRANSFORM.
##   3. BOSS      - the boss transforms into his full demon form and you finish
##                  the hero. Leftover mana can still summon troops with 1-4.
## Hero dies -> the hero "learns" what you did MOST (hero_counters.gd memory),
##              you pick 1 of 3 upgrades, the next round starts.
## A run is 12 rounds (ProgressionList.RUN_ROUNDS). Every 5th round is an
## ELITE round: the hero brings one companion (companion.gd). The hero of
## the last round is the Champion. Beat him and you WIN the run.
## Boss dies -> the run is lost. Either way you earn gold for the Throne Room.
##
## DUEL TEST (data/duel_settings.tres, "duel_test_mode" ON): after the War
## Table the boss starts in his full demon form and duels the hero, with a few
## helper demons (mostly imps, max 1 brute). No rage meter, no F transform.
## Debug keys: F5 (or 8) = reset the round, F6 (or 9) = force the hero to
## adapt, F7 (or 0) = knock the hero DOWN.

enum Phase { PLANNING, HORDES, BOSS, ROUND_END, GAME_OVER }

## Sent when a round starts (the HUD listens to this).
signal round_started(round_number: int, hero: Hero)
## Sent whenever the phase changes (the HUD listens to this).
signal phase_changed(phase: Phase)

const HERO_SCENE := preload("res://scenes/hero.tscn")

## Fraction of the boss's max health restored between rounds.
@export var heal_between_rounds: float = 0.3
## Extra mana to spend for every round after the first.
@export var mana_per_round: float = 45.0
## War spoils: bonus mana next round for how much of the hero's health your
## TROOPS took away (not the boss). All of it = this much mana.
@export var war_spoils_max: float = 30.0

var round_number: int = 0
var phase: Phase = Phase.PLANNING
## Counters the hero knows right now: counter name -> level (from his memory).
var hero_counters: Dictionary = {}
## The hero's memory of how you hurt him: source -> memory (see hero_counters.gd).
var hero_memory: Dictionary = {}
var damage_tracker := DamageTracker.new()
var hero: Hero
## The hero's companion this round ("priest", "archer" or "" = none).
var companion_kind: String = ""
var is_game_over: bool = false
## Rerolls of the upgrade cards left this run (perk "Fate Weaver").
var rerolls_left: int = 0
## Bonus mana for the next round (war spoils).
var spoils_next_round: float = 0.0
## Upgrade cards you locked: they are offered again next round.
var locked_upgrades: Array = []
## Paid rerolls this round (each one costs more; resets every round).
var paid_rerolls: int = 0
## Mana taken from next round's budget by paid rerolls.
var reroll_mana_spent: float = 0.0
## A reroll costs this much mana from the next round, +REROLL_PRICE_STEP each time.
const REROLL_PRICE := 8.0
const REROLL_PRICE_STEP := 6.0
## Set bonuses unlocked by the last card (shown when the horde starts).
var _set_bonus_texts: Array[String] = []

@onready var units: Node3D = $Units
@onready var boss: Boss = $Units/Boss
@onready var wave_manager: WaveManager = $WaveManager
@onready var landing_marker: Node3D = $LandingMarker
@onready var hud = $HUD
@onready var planning_screen = $PlanningScreen
@onready var round_screen = $RoundScreen
@onready var game_over_screen = $GameOverScreen

var _base_max_mana: float = 0.0
# Only used for the balance log in the output window.
var _boss_fight_start_time: int = 0
var _boss_health_at_landing: float = 0.0


func _ready() -> void:
	boss.died.connect(_on_boss_died)
	boss.landed.connect(_on_boss_landed)
	boss.rage_full.connect(_on_rage_full)
	wave_manager.surge_started.connect(_on_surge_started)
	planning_screen.plan_confirmed.connect(_on_plan_confirmed)
	round_screen.upgrade_chosen.connect(_on_upgrade_chosen)
	_base_max_mana = boss.max_mana
	# Permanent perks bought at the Dark Altar (see progression_list.gd).
	Progress.apply_perks(boss)
	rerolls_left = int(boss.bonus("rerolls"))
	hud.setup(self, boss)
	# Combat callouts (OPEN!, BLOCKED...) as neat screen text, see callouts.gd.
	var callouts := Callouts.new()
	add_child(callouts)
	move_child(callouts, 0)
	# Dust motes and embers floating in the air (scripts/fx/atmosphere.gd).
	add_child(Atmosphere.new())
	ContactShadow.attach(boss)
	# The automatic test only runs when the game is started with extra
	# command line arguments. Pressing F5 in Godot never starts it.
	if "--autotest" in OS.get_cmdline_user_args():
		add_child(load("res://scripts/debug/autotest.gd").new())
	var first_round := 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--start_round="):
			first_round = maxi(int(arg.trim_prefix("--start_round=")), 1)
	start_round(first_round)


func _set_phase(new_phase: Phase) -> void:
	phase = new_phase
	# In the boss fight the demons' small effects are toned down, so the hero's
	# attack warnings are always easy to read.
	Effects.boss_fight = new_phase == Phase.BOSS
	landing_marker.visible = false
	phase_changed.emit(phase)


# ---------------------------------------------------------------- 1. Planning

## skip_planning = start the fight at once (debug reset, F5).
func start_round(number: int, skip_planning: bool = false) -> void:
	round_number = number
	damage_tracker.reset()
	Effects.clear_splats()
	if Callouts.instance:
		Callouts.instance.clear()
	boss.leave_arena()
	# The mana budget grows every round. Upgrades ("War Chest") add to it.
	boss.max_mana = maxf(_base_max_mana + mana_per_round * (number - 1) + boss.bonus("mana_budget") + spoils_next_round
		- reroll_mana_spent, 40.0)
	boss.mana = boss.max_mana
	spoils_next_round = 0.0
	reroll_mana_spent = 0.0
	paid_rerolls = 0

	hero = HERO_SCENE.instantiate()
	units.add_child(hero)
	hero.global_position = Arena.HERO_DOOR
	hero.face_towards(Vector3.ZERO, true)
	# The duel has ONE memory: 3 identical moves in a row change his stance
	# (hero.gd adapt_to). The horde memory (habits) stays out of the duel.
	hero.setup(round_number, {} if DuelSettings.enabled() else hero_counters, forced_hero_type)
	_duel_adapts.clear()
	hero.stance_changed.connect(_on_hero_stance_changed)
	# Elite round: the hero brings ONE companion (priest or archer, taking turns).
	companion_kind = ""
	if number % ProgressionList.ELITE_EVERY == 0:
		companion_kind = "priest" if roundi(float(number) / ProgressionList.ELITE_EVERY) % 2 == 1 else "archer"
		Companion.create(units, companion_kind, hero, 1.0 + Progress.oath_value("companion_power") / 100.0)
	$Camera3D.snap()
	hero.damaged.connect(_on_hero_damaged)
	hero.died.connect(_on_hero_died)
	round_started.emit(round_number, hero)
	print("Round %d: hero has %d health, %.1f damage, counters %s" % [
		round_number, hero.max_health, hero.damage, hero_counters])

	_set_phase(Phase.PLANNING)
	if skip_planning:
		_on_plan_confirmed()
		return
	get_tree().paused = true
	planning_screen.open(round_number, hero, boss)


# ---------------------------------------------------------------- 2. Hordes

func _on_plan_confirmed() -> void:
	get_tree().paused = false
	print("The horde is unleashed (mana left %d)" % boss.mana)
	hero.active = true
	if DuelSettings.enabled():
		# Duel test: straight into the fight, the boss in full demon form.
		_set_phase(Phase.BOSS)
		boss.enter_duel()
		wave_manager.start(boss, round_number)
		_boss_fight_start_time = Time.get_ticks_msec()
		_boss_health_at_landing = boss.health
		if not _announce_round():
			Effects.spawn_text(units, hero.global_position + Vector3(0, 5, 0), "DUEL!", Color(1, 0.75, 0.35), 72)
		_show_set_bonuses()
		return
	_set_phase(Phase.HORDES)
	boss.enter_normal_form()
	_announce_round()
	# Show clearly what the hero remembers: his strongest counter above his head.
	var best_counter := ""
	for c in hero_counters:
		if best_counter == "" or hero_counters[c] > hero_counters[best_counter]:
			best_counter = c
	if best_counter != "":
		Effects.spawn_text(units, hero.global_position + Vector3(0, 3.4, 0),
			"HE REMEMBERS: " + HeroCounters.level_name(best_counter, hero_counters[best_counter]).to_upper(),
			HeroCounters.INFO[best_counter]["color"], 48)
	_show_set_bonuses()
	wave_manager.start(boss, round_number)


## Elite round (every 5th) and the Champion (last round) are announced in big
## letters, in the horde game AND in the duel. Returns true when it said something.
func _announce_round() -> bool:
	if not is_instance_valid(hero):
		return false
	if companion_kind != "":
		Effects.spawn_text(units, hero.global_position + Vector3(0, 5, 0),
			"ELITE ROUND: THE HERO BRINGS A %s!" % companion_kind.to_upper(), Color(1, 0.85, 0.4), 60)
		return true
	if hero.is_champion:
		Effects.spawn_text(units, hero.global_position + Vector3(0, 5, 0), "THE CHAMPION ARRIVES!", Color(1, 0.85, 0.4), 72)
		return true
	return false


## The set bonuses your last upgrade card unlocked, as toasts.
func _show_set_bonuses() -> void:
	for text in _set_bonus_texts:
		hud.toast("SET BONUS  " + text, Color(1, 0.85, 0.4))
	_set_bonus_texts.clear()


## Duel: how often the hero took each stance this round (shown on the round screen).
var _duel_adapts: Dictionary = {}
func _on_hero_stance_changed(new_stance: String) -> void:
	if new_stance != "":
		_duel_adapts[new_stance] = _duel_adapts.get(new_stance, 0) + 1


func _process(delta: float) -> void:
	# Duel test: no rage that fills by itself.
	if phase == Phase.HORDES and not DuelSettings.enabled():
		if is_instance_valid(hero) and not hero.is_dead:
			# Rage: it fills by itself while the horde fights...
			boss.add_rage(boss.rage_per_second_waiting * delta)
			# ...and the hero is surrounded by many troops.
			if Minion.near(get_tree(), hero.global_position, 3.5).size() >= boss.surround_count:
				boss.add_rage(boss.rage_surrounded_per_second * delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if _debug_key(event.physical_keycode):
			get_viewport().set_input_as_handled()
			return
	if phase != Phase.HORDES or boss.controlled_by_ai or DuelSettings.enabled():
		return
	if event.is_action_pressed("send_wave"):
		wave_manager.send_next_pack()
	elif event.is_action_pressed("next_gate"):
		wave_manager.cycle_gate()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F:
		if boss.is_rage_full():
			transform_boss()
		else:
			hud.flash_rage_not_full()


## Debug keys for testing the duel. F5/F6/F7, or 8/9/0 if the Godot editor
## takes the F keys. Returns true when the key was used.
func _debug_key(key: Key) -> bool:
	if phase != Phase.BOSS and phase != Phase.HORDES:
		return false
	match key:
		KEY_F5, KEY_8:
			reset_round()
		KEY_F6, KEY_9:
			force_adaptation()
		KEY_F7, KEY_0:
			if is_instance_valid(hero):
				hero.knock_down(true)
		KEY_F8, KEY_7:
			# The next hero type (Knight -> Archer -> Priest), the round starts over.
			if is_instance_valid(hero) and DuelSettings.enabled():
				var types: Array = HeroTypes.ORDER
				forced_hero_type = types[(types.find(hero.hero_type) + 1) % types.size()]
				reset_round()
		_:
			return false
	return true


## Debug key F8: play this hero type ("" = the round's own type).
var forced_hero_type: String = ""


## F5: the same round starts over at once (fresh hero, full boss health).
func reset_round() -> void:
	if is_game_over:
		return
	wave_manager.stop()
	_clear_minions()
	_clear_companions()
	if is_instance_valid(hero):
		hero.died.disconnect(_on_hero_died)
		hero.queue_free()
	boss.health = boss.max_health
	boss.health_changed.emit(boss.health, boss.max_health)
	Effects.spawn_text(units, Vector3(0, 4, 0), "ROUND RESET", Color(0.8, 0.9, 1.0), 64)
	start_round(round_number, true)


## F6: the hero adapts to your last move at once (or the next stance each press).
var _forced_adapt: int = 0
func force_adaptation() -> void:
	if not is_instance_valid(hero) or hero.is_dead:
		return
	var moves := ["slash", "break", "dash"]
	var move: String = boss.action_history.back() if boss.action_history.size() > 0 else moves[_forced_adapt % 3]
	if not Hero.STANCE_FOR_MOVE.has(move):
		move = moves[_forced_adapt % 3]
	if Hero.STANCE_FOR_MOVE.get(move, "") == hero.stance:
		_forced_adapt += 1
		move = moves[_forced_adapt % 3]
	hero.adapt_to(move)


## A surge (three per round): many packs at once for a few seconds.
func _on_surge_started() -> void:
	if not is_instance_valid(hero):
		return
	Effects.spawn_text(units, hero.global_position + Vector3(0, 5, 0), "THE HORDE SURGES!", Color(1, 0.45, 0.2), 72)
	Effects.add_trauma(get_viewport(), 0.3)
	Effects.play_sound(self, "rage_full", -6.0, 0.1)


## The rage meter just became full: the boss may transform now (F).
func _on_rage_full() -> void:
	if phase != Phase.HORDES:
		return
	# A big moment: slow motion, zoom in, the screen edge goes dark red, the
	# boss roars somewhere off-screen and every demon cheers.
	Effects.slow_motion(get_tree(), 0.3, 0.6)
	Effects.punch_zoom(get_viewport(), 0.12)
	Effects.add_trauma(get_viewport(), 0.5)
	Effects.screen_flash(get_tree(), Color(0.6, 0.02, 0.02, 0.3), 0.7)
	Effects.play_sound(self, "rage_full")
	Effects.play_sound(self, "roar", 0.0, 0.05)
	for minion in get_tree().get_nodes_in_group("minions"):
		(minion as Minion).cheer(randf() * 0.25)
	if is_instance_valid(hero):
		Effects.spawn_text(units, hero.global_position + Vector3(0, 5, 0), "RAGE FULL - PRESS F!", Color(1, 0.2, 0.1), 80)


# ---------------------------------------------------------------- 3. Boss fight

## F at full rage: the boss transforms into his full demon form.
func transform_boss() -> void:
	if phase != Phase.HORDES or not boss.is_rage_full() or not boss.normal_form:
		return
	# The stream stops: from now on it's you (and the survivors) against him.
	wave_manager.stop()
	print("Transforming after %.1f s of horde: %d packs, %d demons. Hero health %d / %d" % [
		wave_manager.time_running, wave_manager.packs_sent, wave_manager.troops_sent,
		hero.health if is_instance_valid(hero) else 0, hero.max_health if is_instance_valid(hero) else 0])
	_set_phase(Phase.BOSS)
	boss.transform()


func _on_boss_landed() -> void:
	_boss_fight_start_time = Time.get_ticks_msec()
	_boss_health_at_landing = boss.health
	# Rally: the troops that are still alive fight harder now that their boss is here.
	var rallied := 0
	for minion in get_tree().get_nodes_in_group("minions"):
		(minion as Minion).rally(boss.rally_damage_bonus, boss.rally_speed_bonus)
		(minion as Minion).cheer(0.1 + randf() * 0.2)
		rallied += 1
	if rallied > 0:
		Effects.spawn_text(units, boss.global_position + Vector3(0, 9, 0), "%d TROOPS RALLY!" % rallied, Color(1, 0.8, 0.3), 56)
	print("Boss transformed. Hero health left: %d / %d" % [hero.health, hero.max_health] if is_instance_valid(hero) else "")


func _on_hero_damaged(amount: float, source: String) -> void:
	damage_tracker.record(amount, source)
	# Big hits on the hero shake the screen a little.
	if is_instance_valid(hero) and amount >= hero.max_health * 0.03:
		Effects.shake_camera(get_viewport(), 0.12, 0.1)
		Effects.play_sound(self, "hero_hurt", -2.0)
	# Rage: every 1 % of the hero's health your troops take away.
	if phase == Phase.HORDES and source != "boss" and is_instance_valid(hero):
		boss.add_rage(amount / hero.max_health * 100.0 * boss.rage_per_hero_damage_percent)


# ---------------------------------------------------------------- Round end

func _on_hero_died(_unit: Unit) -> void:
	if is_game_over:
		return
	var hero_max_health := hero.max_health
	wave_manager.stop()
	_set_phase(Phase.ROUND_END)
	# Slow motion on the killing blow, then let the death animation play.
	Engine.time_scale = Effects.base_time_scale * 0.3
	Effects.spawn_text(units, hero.global_position + Vector3(0, 3, 0), "HERO SLAIN", Color(1, 0.3, 0.2), 90)
	Effects.screen_flash(get_tree(), Color(1, 0.95, 0.85, 0.6), 0.6)
	Effects.spawn_shockwave(units, hero.global_position, 9.0, Color(1, 0.85, 0.4, 0.9), 0.8)
	Effects.spawn_sparks(units, hero.global_position + Vector3(0, 1, 0), Color(1, 0.85, 0.4), 50, 8.0, 0.16)
	Effects.shake_camera(get_viewport(), 0.6, 0.6)
	Effects.play_sound(self, "hero_slain")
	await get_tree().create_timer(0.6, true, false, true).timeout
	Engine.time_scale = Effects.base_time_scale
	await get_tree().create_timer(1.0).timeout
	if is_game_over:
		return
	_clear_minions()
	_clear_companions()
	# The Champion of the last round is dead: the run is WON.
	if round_number >= ProgressionList.RUN_ROUNDS:
		_win_run()
		return

	# ---- THE HERO LEARNS (and forgets) ----
	var top_source := damage_tracker.get_top_source()
	var old_counters := hero_counters.duplicate()
	var duel := DuelSettings.enabled()
	# The duel has its own memory (3 in a row -> stance, during the fight), so
	# the horde memory is not updated here.
	if not duel:
		HeroCounters.update_memory(hero_memory, damage_tracker.totals)
		hero_counters = HeroCounters.counters_from_memory(hero_memory)
	# What changed: the biggest new or stronger counter is the headline.
	var lines: Array[String] = []
	var counter := ""
	if duel:
		lines = _duel_adapt_lines()
	for source in ([] if duel else HeroCounters.COUNTER_FOR_SOURCE.keys()):
		var c: String = HeroCounters.COUNTER_FOR_SOURCE[source]
		var before: int = old_counters.get(c, 0)
		var after: int = hero_counters.get(c, 0)
		if after > before:
			lines.append(HeroCounters.learn_message(source, c, after))
			if counter == "" or source == top_source:
				counter = c
	for c in old_counters:
		if hero_counters.get(c, 0) < old_counters[c]:
			lines.append(HeroCounters.forget_message(c, hero_counters.get(c, 0)))
	var learn_message := "\n".join(lines)
	print("Round %d won. Damage to hero: %s -> memory %s, counters %s" % [round_number, damage_tracker.totals, hero_memory, hero_counters])
	if _boss_fight_start_time > 0:
		print("  Boss fight: %.1f s (game time), boss lost %d health" % [
			(Time.get_ticks_msec() - _boss_fight_start_time) / 1000.0 * Engine.time_scale, _boss_health_at_landing - boss.health])
	_boss_fight_start_time = 0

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
	round_screen.hero_memory = hero_memory
	round_screen.show_round_end(round_number, damage_tracker.totals, top_source, counter, learn_message, roll_upgrades(), boss, duel)


## Duel: one line per stance he took this round ("GUARD STANCE x2 - after 3 Fast Slashes").
func _duel_adapt_lines() -> Array[String]:
	var move_for := {"guard": "Fast Slashes", "evasive": "Heavy Breaks", "patient": "Dashes/Parries"}
	var lines: Array[String] = []
	for stance_name in _duel_adapts:
		var look: Dictionary = Hero.STANCE_LOOK.get(stance_name, {})
		if look.is_empty():
			continue
		var times: int = _duel_adapts[stance_name]
		lines.append("He took %s%s after %d %s in a row." % [look["text"],
			" (x%d)" % times if times > 1 else "", DuelSettings.current().adapt_after, move_for.get(stance_name, "move")])
	return lines


## The upgrade cards to choose from (3, or more with the "Wide Choice" perk).
## Locked cards come first. Rarity follows the NEXT round (rarer cards later).
func roll_upgrades() -> Array:
	return Upgrades.random_choices(3 + int(boss.bonus("upgrade_choices")), boss, round_number + 1, locked_upgrades)


## What the next reroll costs: 0 while you have free rerolls (perk "Fate Weaver").
func reroll_price() -> float:
	return 0.0 if rerolls_left > 0 else REROLL_PRICE + REROLL_PRICE_STEP * paid_rerolls


## Called by the round screen's Reroll button. Free rerolls first, then each
## reroll takes a little mana from next round's budget (and costs more each time).
func reroll_upgrades() -> Array:
	if rerolls_left > 0:
		rerolls_left -= 1
	else:
		reroll_mana_spent += reroll_price()
		paid_rerolls += 1
	return roll_upgrades()


## Locks or unlocks a card (a locked card is offered again next round).
func toggle_lock(upgrade_id: String) -> bool:
	if locked_upgrades.has(upgrade_id):
		locked_upgrades.erase(upgrade_id)
		return false
	locked_upgrades.append(upgrade_id)
	return true


func _on_upgrade_chosen(upgrade_id: String) -> void:
	locked_upgrades.erase(upgrade_id)
	_set_bonus_texts = Upgrades.apply(upgrade_id, boss)
	for text in _set_bonus_texts:
		print("  Set bonus: ", text)
	# The Hero's Oath "Oath of Attrition" makes this heal smaller.
	boss.heal(boss.max_health * (heal_between_rounds + boss.bonus("round_heal") / 100.0)
		* (1.0 + Progress.oath_value("boss_heal") / 100.0))
	get_tree().paused = false
	start_round(round_number + 1)


func _on_boss_died(_unit: Unit) -> void:
	is_game_over = true
	_set_phase(Phase.GAME_OVER)
	# Rounds survived = heroes defeated (the current round was lost).
	var rounds_survived := round_number - 1
	print("Game over. Rounds survived: %d" % rounds_survived)
	var gold := Progress.finish_run(rounds_survived, hero_counters, false)
	await get_tree().create_timer(1.5).timeout
	get_tree().paused = true
	game_over_screen.show_game_over(rounds_survived, hero_counters, gold, false)


## You beat the Champion of the last round.
func _win_run() -> void:
	is_game_over = true
	_set_phase(Phase.GAME_OVER)
	print("RUN WON! All %d heroes defeated." % round_number)
	var gold := Progress.finish_run(round_number, hero_counters, true)
	Effects.screen_flash(get_tree(), Color(1, 0.8, 0.3, 0.4), 1.0)
	for minion in get_tree().get_nodes_in_group("minions"):
		(minion as Minion).cheer(randf() * 0.3)
	get_tree().paused = true
	game_over_screen.show_game_over(round_number, hero_counters, gold, true)


func _clear_minions() -> void:
	# The demons go back to the pool (DemonPool) to be re-used next round.
	for minion in get_tree().get_nodes_in_group("minions"):
		var m := minion as Minion
		m.is_dead = true
		DemonPool.give_back(m)


func _clear_companions() -> void:
	for companion in get_tree().get_nodes_in_group("companions"):
		companion.queue_free()


func _exit_tree() -> void:
	DemonPool.clear()
