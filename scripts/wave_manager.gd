class_name WaveManager
extends Node
## THE SPAWN DIRECTOR (Brotato-style chaos).
## During the horde phase, demons pour in non-stop, faster and faster:
## - It keeps a MINIMUM number of demons alive. If the hero kills them too fast,
##   new ones come at once, so the chaos never thins out.
## - Demons come in PATTERNS: a clump, a ring around the hero, a line storming
##   in from a gate, or two clumps from both sides.
## - Three SURGES per round (when the rage meter passes 25 %, 55 % and 85 %):
##   a few seconds of extra packs, then a short breather.
## - You can CHOOSE THE GATE the next packs come through (Tab or the HUD buttons).
## - A warning ring on the floor shows where demons are about to appear.
## - Some demons are ELITE: bigger, tougher, with a golden glow.
## The stream stops when the boss transforms (the survivors rally).
##
## ALL the numbers are in data/horde_settings.tres (double-click it in Godot).

## Sent every time a pack enters the arena.
signal pack_sent(troop_type: String)
## Sent when a surge starts (the HUD shows "THE HORDE SURGES!").
signal surge_started
## Sent when the chosen gate changes (-1 = mixed).
signal gate_changed(gate_index: int)

## The numbers for the horde. Change them in data/horde_settings.tres.
@export var settings: HordeSettings = preload("res://data/horde_settings.tres")

## Names of the gates, in the same order as Arena.GATES.
## The 5th name is the Hell Portal (an unlock from the Throne Room).
const GATE_NAMES: Array[String] = ["South-west", "South-east", "West", "East", "Hell Portal"]
## Where the Hell Portal opens (Throne Room unlock "hell_portal"): mid-arena,
## a bit south of the middle.
const HELL_PORTAL := Vector3(0.0, 0.0, 4.0)

## How long the horde has been running (seconds).
var time_running: float = 0.0
var packs_sent: int = 0
var troops_sent: int = 0
var running: bool = false
## Which gate the packs come through: -1 = all of them, taking turns.
var chosen_gate: int = -1
## Packs come this much faster for a while (the boss's War Roar sets it).
var speed_boost: float = 1.0
var speed_boost_left: float = 0.0

var _boss: Boss
var _round_number: int = 1
var _timer: float = 0.0
var _gate_index: int = 0
var _next_surge: int = 0
## "normal", "surge" or "breather".
var _mood: String = "normal"
var _mood_left: float = 0.0
# Counts up every round, so a pack that was "on its way" when the round
# ended never appears in the next round.
var _round_id: int = 0
# Demons that are announced (warning ring) but not in the arena yet.
var _incoming: int = 0
## Brutes on their way (warning ring shown, not spawned yet).
var _incoming_brutes: int = 0


func start(boss: Boss, round_number: int = 1) -> void:
	_boss = boss
	_round_number = round_number
	_round_id += 1
	time_running = 0.0
	packs_sent = 0
	troops_sent = 0
	_incoming = 0
	_incoming_brutes = 0
	_gate_index = randi() % gate_count()
	_timer = settings.first_pack_delay
	_next_surge = 0
	_mood = "normal"
	_mood_left = 0.0
	speed_boost = 1.0
	speed_boost_left = 0.0
	running = true
	Minion.horde_damage_mult = settings.demon_damage_in_horde
	if Progress.is_unlocked("hell_portal") and _portal_fx == null:
		_make_portal_fx()


## How many gates there are (4, or 5 with the Hell Portal unlocked).
func gate_count() -> int:
	return Arena.GATES.size() + (1 if Progress.is_unlocked("hell_portal") else 0)


func stop() -> void:
	running = false
	Minion.horde_damage_mult = 1.0


## True while the hero is clearly lower than he should be at this rage
## (see "Keep the hero alive" in horde_settings). Then no new packs come,
## so the horde wears him down instead of killing him before the boss transforms.
func hero_needs_mercy() -> bool:
	var hero := get_tree().get_first_node_in_group("hero") as Hero
	if hero == null or hero.is_dead or _boss == null:
		return false
	var rage_part := clampf(_boss.rage / 100.0, 0.0, 1.0)
	var target := 1.0 - (1.0 - settings.hero_health_at_full_rage) * rage_part
	return hero.health / hero.max_health < target - settings.mercy_margin


## Picks the gate for the next packs (-1 = mixed).
func choose_gate(gate_index: int) -> void:
	chosen_gate = clampi(gate_index, -1, gate_count() - 1)
	gate_changed.emit(chosen_gate)


## Tab: mixed -> South-west -> South-east -> West -> East (-> Hell Portal) -> mixed ...
func cycle_gate() -> void:
	var next := chosen_gate + 1
	choose_gate(-1 if next >= gate_count() else next)


## Packs come "multiplier" times faster for "seconds" (War Roar).
func boost(multiplier: float, seconds: float) -> void:
	speed_boost = multiplier
	speed_boost_left = seconds


## The least number of demons the director keeps alive this round.
func min_alive() -> int:
	return settings.min_alive_in_round(_round_number)


## Seconds between packs right now (gets shorter as the horde goes on).
## Upgrades with the stat "spawn_rate" make it faster.
func current_seconds_between_packs() -> float:
	var ramp := clampf(time_running / maxf(settings.ramp_seconds, 0.1), 0.0, 1.0)
	var seconds := lerpf(settings.start_seconds_between_packs, settings.end_seconds_between_packs, ramp)
	if _mood == "surge":
		seconds /= settings.surge_speed
	elif _mood == "breather":
		seconds /= settings.breather_speed
	return seconds / (_boss.mult("spawn_rate") * speed_boost)


## Sends the next pack right now (Space).
func send_next_pack() -> void:
	if running:
		_send_pattern(pick_troop_type())
		_timer = current_seconds_between_packs()


func _process(delta: float) -> void:
	if not running:
		return
	if DuelSettings.enabled():
		_duel_process(delta)
		return
	time_running += delta
	_update_mood(delta)
	if speed_boost_left > 0.0:
		speed_boost_left -= delta
		if speed_boost_left <= 0.0:
			speed_boost = 1.0
	if hero_needs_mercy():
		_timer = maxf(_timer, 0.25)
		return
	var alive := Minion.all_alive(get_tree()).size()
	# Too few demons on the floor: hurry up (no breather is that long).
	if alive + _incoming < min_alive() and _mood != "breather":
		_timer = minf(_timer, 0.12)
	_timer -= delta
	if _timer > 0.0:
		return
	if alive + _incoming >= settings.max_alive:
		_timer = 0.3
		return
	_send_pattern(pick_troop_type())
	_timer = current_seconds_between_packs()


## Surges: when the rage passes the next mark, a few seconds of extra packs,
## then a breather.
func _update_mood(delta: float) -> void:
	if _mood_left > 0.0:
		_mood_left -= delta
		if _mood_left <= 0.0:
			if _mood == "surge":
				_mood = "breather"
				_mood_left = settings.breather_seconds
			else:
				_mood = "normal"
	if _mood == "normal" and _next_surge < settings.surge_at_rage.size() \
			and _boss.rage >= settings.surge_at_rage[_next_surge]:
		_next_surge += 1
		_mood = "surge"
		_mood_left = settings.surge_seconds
		_timer = 0.0
		surge_started.emit()


## Picks a random demon type. "weight" in minion_data.gd says how often each
## one comes; upgrades with the stat "<type>_weight" add percent to it.
## DUEL TEST: only a few helpers (data/duel_settings.tres): a couple of imps
## at a time, and now and then ONE brute. No surges, no mercy, no ramp.
func _duel_process(delta: float) -> void:
	time_running += delta
	_timer -= delta
	if _timer > 0.0:
		return
	var duel := DuelSettings.current()
	_timer = duel.seconds_between_refills
	var alive := Minion.all_alive(get_tree()).size() + _incoming
	var room := duel.max_active_demons - alive
	if room <= 0:
		return
	var troop_type := "imp"
	var count := mini(duel.imps_per_refill, room)
	if _brutes_alive() < duel.max_brutes and randf() < duel.brute_chance:
		troop_type = "brute"
		count = 1
	_send_group(troop_type, _pick_spot(), count, 1.6)
	packs_sent += 1
	pack_sent.emit(troop_type)


## Brutes are rare tanks: when the brute limit is reached, no more come.
func pick_troop_type() -> String:
	var total := 0.0
	var weights := {}
	var brutes_full := _brutes_alive() >= settings.max_brutes_in_round(_round_number)
	for troop_type in MinionData.ORDER:
		var w: float = MinionData.INFO[troop_type].get("weight", 10) * _boss.mult(troop_type + "_weight")
		if troop_type == "brute" and brutes_full:
			w = 0.0
		weights[troop_type] = w
		total += w
	var roll := randf() * total
	for troop_type in MinionData.ORDER:
		roll -= weights[troop_type]
		if roll <= 0.0:
			return troop_type
	return MinionData.ORDER[0]


func _brutes_alive() -> int:
	var count := _incoming_brutes
	for minion in Minion.all_alive(get_tree()):
		if minion.minion_type == "brute":
			count += 1
	return count


## Picks a spawn pattern and sends the demons. Returns the pattern's name.
## Small packs (brutes come 1 at a time) always come as one clump, so a
## "ring" or "line" pattern never turns one brute into five.
func _send_pattern(troop_type: String) -> String:
	var hero := get_tree().get_first_node_in_group("hero") as Node3D
	var boost := settings.surge_pattern_boost if _mood == "surge" else 1.0
	var choices := {
		"clump": settings.pattern_clump,
		"ring": settings.pattern_ring * boost,
		"line": settings.pattern_line * boost,
		"flanks": settings.pattern_flanks * boost,
	}
	if hero == null or _boss.get_pack_size(troop_type) < 3:
		choices = {"clump": 1.0}
	var total := 0.0
	for w in choices.values():
		total += w
	var roll := randf() * total
	var pattern := "clump"
	for key in choices:
		roll -= choices[key]
		if roll <= 0.0:
			pattern = key
			break
	var pack := _boss.get_pack_size(troop_type)
	match pattern:
		"ring":
			# 5-8 small groups all around the hero at once.
			var groups := clampi(pack, 5, 8)
			var start_angle := randf() * TAU
			for i in groups:
				var angle := start_angle + TAU * i / groups
				var spot := hero.global_position + Vector3(cos(angle), 0, sin(angle)) * settings.ring_distance
				_send_group(troop_type, Arena.clamp_position(spot, 2.0), maxi(1, ceili(pack * 1.5 / groups)), 1.2)
		"line":
			# A row of demons at a gate, side by side, storming at the hero.
			var gate := _next_gate_spot()
			var to_hero := (hero.global_position - gate)
			to_hero.y = 0.0
			var side := Vector3(-to_hero.z, 0, to_hero.x).normalized()
			var count := clampi(pack + 2, 4, 7)
			for i in count:
				var spot := gate + side * (i - (count - 1) / 2.0) * 1.8
				_send_group(troop_type, Arena.clamp_position(spot, 1.5), 1, 1.0)
		"flanks":
			# Two clumps on both sides of the hero.
			var angle := randf() * TAU
			for k in 2:
				var a := angle + PI * k
				var spot := hero.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(9.0, 12.0)
				_send_group(troop_type, Arena.clamp_position(spot, 2.0), maxi(1, ceili(pack * 0.75)), 1.6)
		_:
			_send_group(troop_type, _pick_spot(), pack, 2.0)
	packs_sent += 1
	pack_sent.emit(troop_type)
	return pattern


## Shows a warning ring, waits, then puts "count" demons there.
func _send_group(troop_type: String, spot: Vector3, count: int, ring_radius: float) -> void:
	_spawn_warning(spot, MinionData.INFO[troop_type]["color"], ring_radius)
	var my_round := _round_id
	var brutes := count if troop_type == "brute" else 0
	_incoming += count
	_incoming_brutes += brutes
	await get_tree().create_timer(settings.warning_time, false).timeout
	if my_round != _round_id:
		return
	_incoming = maxi(_incoming - count, 0)
	_incoming_brutes = maxi(_incoming_brutes - brutes, 0)
	# Skip it if the round ended while the pack was on its way.
	var hero := get_tree().get_first_node_in_group("hero") as Hero
	if not running or hero == null or hero.is_dead:
		return
	var spawned := _boss.spawn_troops(troop_type, spot, count)
	troops_sent += spawned.size()
	var chance := settings.elite_chance + _boss.bonus("elite_chance") / 100.0
	for minion in spawned:
		if randf() < chance:
			minion.make_elite(settings.elite_health, settings.elite_damage, settings.elite_size)


## Where a clump appears: at a gate, or somewhere in the dark around the hero.
## When you picked a gate, gate packs always use that one.
func _pick_spot() -> Vector3:
	var hero := get_tree().get_first_node_in_group("hero") as Node3D
	var near_chance := settings.near_hero_chance * (0.4 if chosen_gate >= 0 else 1.0)
	if hero and randf() < near_chance:
		for attempt in 6:
			var angle := randf() * TAU
			var dist := randf_range(settings.near_hero_distance.x, settings.near_hero_distance.y)
			var spot := hero.global_position + Vector3(cos(angle), 0, sin(angle)) * dist
			if absf(spot.x) < Arena.ARENA_HALF_SIZE.x - 2.0 and absf(spot.z) < Arena.ARENA_HALF_SIZE.y - 2.0:
				return spot
	return _next_gate_spot() + Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(-2.0, 2.0))


## The spot just inside the next gate (the chosen one, or the gates take turns).
func _next_gate_spot() -> Vector3:
	var index := chosen_gate
	if index < 0:
		index = _gate_index % gate_count()
		_gate_index += 1
	if index >= Arena.GATES.size():
		return HELL_PORTAL
	var gate: Vector3 = Arena.GATES[index]
	# A little into the arena so the pack doesn't start inside the wall.
	return gate - gate.normalized() * 2.0


## The Hell Portal: a burning ring in the floor with a red light.
var _portal_fx: Node3D


func _make_portal_fx() -> void:
	_portal_fx = Node3D.new()
	get_parent().add_child(_portal_fx)
	_portal_fx.global_position = HELL_PORTAL + Vector3(0, 0.05, 0)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.6
	torus.outer_radius = 2.0
	ring.mesh = torus
	ring.scale = Vector3(1, 0.15, 1)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.25, 0.05)
	ring.material_override = mat
	_portal_fx.add_child(ring)
	var pit := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.65
	disc.bottom_radius = 1.65
	disc.height = 0.02
	pit.mesh = disc
	var pit_mat := StandardMaterial3D.new()
	pit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pit_mat.albedo_color = Color(0.25, 0.01, 0.0)
	pit.material_override = pit_mat
	_portal_fx.add_child(pit)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.3, 0.1)
	light.light_energy = 2.5
	light.omni_range = 6.0
	light.position.y = 0.8
	_portal_fx.add_child(light)
	var spin := ring.create_tween().set_loops()
	spin.tween_property(ring, "rotation:y", TAU, 6.0).from(0.0)


## A red circle on the floor that grows and blinks: "something is coming here!"
func _spawn_warning(spot: Vector3, troop_color: Color, radius: float = 2.0) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.04
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.12, 0.08, 0.08).lerp(Color(troop_color, 0.08), 0.25)
	var circle := MeshInstance3D.new()
	circle.mesh = mesh
	circle.material_override = mat
	circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(circle)
	circle.global_position = spot + Vector3(0, 0.06, 0)
	# A bright blinking edge, so it reads as "something comes here" without a big red blob.
	var edge_mesh := TorusMesh.new()
	edge_mesh.inner_radius = radius - 0.15
	edge_mesh.outer_radius = radius
	edge_mesh.rings = 40
	var edge := MeshInstance3D.new()
	edge.mesh = edge_mesh
	var edge_mat := mat.duplicate() as StandardMaterial3D
	edge.material_override = edge_mat
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	edge.scale = Vector3(1, 0.04, 1)
	circle.add_child(edge)
	circle.scale = Vector3(0.2, 1, 0.2)
	var grow := circle.create_tween()
	grow.tween_property(circle, "scale", Vector3.ONE, settings.warning_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	grow.tween_callback(circle.queue_free)
	var blink := circle.create_tween().set_loops(4)
	blink.tween_property(edge_mat, "albedo_color:a", 0.9, settings.warning_time / 8.0)
	blink.tween_property(edge_mat, "albedo_color:a", 0.25, settings.warning_time / 8.0)
