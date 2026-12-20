class_name FpsDemon
extends CharacterBody3D
## A demon for the dungeon shooter. Uses Kasper's rigged Trellis figures from
## models/trellis/*.tscn (which play the .glb's idle/walk/attack animations by
## themselves from this body's velocity).
##
## States: IDLE -> PATROL (wanders around its home) -> ALERT (spotted / heard
## the player, growls) -> CHASE (NavigationAgent3D path to the player) ->
## ATTACK (wind-up, blow lands if still in reach) -> STAGGER (hit hard: knocked
## back, animation stops) -> DEAD (the body becomes a physics ragdoll that is
## thrown by the shot).

signal died(demon: FpsDemon)

enum State { IDLE, PATROL, ALERT, CHASE, ATTACK, STAGGER, DEAD }

## Every kind of demon. model = scene in models/trellis.
## radius/height: collision capsule. head: fraction of height that counts as head.
const KINDS := {
	"imp": {"model": "imp", "hp": 45.0, "speed": 6.3, "walk": 1.8, "damage": 9.0, "range": 1.5,
		"cooldown": 0.9, "windup": 0.32, "stagger": 20.0, "radius": 0.35, "height": 1.2, "head": 0.72,
		"voice": "screech", "pitch": 1.5, "steps": "step_claw", "lunge": 7.0, "glow": Color(1.0, 0.35, 0.05)},
	"minion": {"model": "minion", "hp": 85.0, "speed": 4.5, "walk": 1.5, "damage": 14.0, "range": 1.7,
		"cooldown": 1.2, "windup": 0.45, "stagger": 30.0, "radius": 0.4, "height": 1.8, "head": 0.8,
		"voice": "growl", "pitch": 1.0, "steps": "step", "lunge": 0.0, "glow": Color(1.0, 0.15, 0.05)},
	"gargoyle": {"model": "gargoyle", "hp": 65.0, "speed": 7.2, "walk": 2.2, "damage": 11.0, "range": 2.0,
		"cooldown": 1.0, "windup": 0.3, "stagger": 22.0, "radius": 0.5, "height": 3.0, "head": 0.8,
		"voice": "screech", "pitch": 0.9, "steps": "", "lunge": 9.0, "glow": Color(0.4, 0.8, 1.0)},
	"hero": {"model": "hero", "hp": 150.0, "speed": 5.0, "walk": 1.6, "damage": 18.0, "range": 1.9,
		"cooldown": 1.1, "windup": 0.4, "stagger": 45.0, "radius": 0.4, "height": 1.85, "head": 0.82,
		"voice": "growl", "pitch": 0.8, "steps": "step", "lunge": 3.0, "glow": Color(0.6, 1.0, 0.3)},
	"brute": {"model": "brute", "hp": 340.0, "speed": 3.5, "walk": 1.3, "damage": 30.0, "range": 2.6,
		"cooldown": 1.8, "windup": 0.62, "stagger": 95.0, "radius": 0.9, "height": 3.0, "head": 0.78,
		"voice": "growl", "pitch": 0.55, "steps": "step_heavy", "lunge": 0.0, "glow": Color(1.0, 0.2, 0.0)},
	"boss": {"model": "boss", "hp": 2400.0, "speed": 4.1, "walk": 1.6, "damage": 38.0, "range": 3.6,
		"cooldown": 1.9, "windup": 0.8, "stagger": 420.0, "radius": 1.1, "height": 3.9, "head": 0.8,
		"voice": "roar", "pitch": 0.8, "steps": "step_heavy", "lunge": 0.0, "glow": Color(1.0, 0.1, 0.0),
		"scale": 0.86},
}

@export var kind: String = "minion"
## Wave demons spawn already hunting the player.
@export var start_alerted: bool = false

var state: State = State.IDLE
var hp: float
var max_hp: float
var stats: Dictionary
var home: Vector3
var model: Node3D
var agent: NavigationAgent3D
var voice: AudioStreamPlayer3D
var feet: AudioStreamPlayer3D

var _player: FpsPlayer
var _state_time := 0.0
var _think := 0.0
var _repath := 0.0
var _attack_cd := 0.0
var _attack_hit_done := false
var _attack_count := 0
var _voice_timer := 0.0
var _step_dist := 0.0
var _knock := Vector3.ZERO
var _last_seen := Vector3.ZERO
var _lost_time := 0.0
var _flash_mats: Array = []
var _overlay: StandardMaterial3D
var _rng := RandomNumberGenerator.new()
var _anim: AnimationPlayer
var _heavy := false
var _prev_yaw := 0.0
var _bank := 0.0
var _weave_phase := 0.0
var _charging := false


func _ready() -> void:
	add_to_group("fps_demon")
	_rng.randomize()
	stats = KINDS.get(kind, KINDS["minion"])
	max_hp = stats.hp
	hp = max_hp
	home = global_position
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	floor_snap_length = 0.4
	_build()
	_player = get_tree().get_first_node_in_group("fps_player") as FpsPlayer
	_voice_timer = _rng.randf_range(2.0, 8.0)
	if start_alerted:
		_set_state(State.CHASE)
	else:
		_set_state(State.IDLE)


func _build() -> void:
	var r: float = stats.radius
	var h: float = stats.height
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = r
	cap.height = maxf(h, r * 2.0 + 0.01)
	shape.shape = cap
	shape.position.y = h * 0.5
	add_child(shape)
	var ps := load("res://models/trellis/%s.tscn" % stats.model) as PackedScene
	model = ps.instantiate() as Node3D
	model.name = "Model"
	var s: float = stats.get("scale", 1.0)
	model.scale = Vector3.ONE * s
	add_child(model)
	_heavy = kind in ["brute", "boss"]
	_weave_phase = randf() * TAU
	# Lean harder into a run (the figure script leans by half of this).
	model.set("lean_degrees", 10.0 if _heavy else 18.0)
	model.set("blend_time", 0.28)
	_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	# Red hit flash overlay for every mesh of the figure.
	_overlay = StandardMaterial3D.new()
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_overlay.albedo_color = Color(1.0, 0.15, 0.05, 0.0)
	for m in model.find_children("*", "MeshInstance3D", true, false):
		if m.name != "ShadowBlob":
			(m as MeshInstance3D).material_overlay = _overlay
	# A faint glow from inside the demon: you see something is there in the dark.
	var glow := OmniLight3D.new()
	glow.light_color = stats.glow
	glow.light_energy = 0.5
	glow.omni_range = maxf(h * 0.9, 1.8)
	glow.omni_attenuation = 2.0
	glow.position = Vector3(0, h * 0.6, 0.35 + r)
	glow.light_volumetric_fog_energy = 0.0
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 25.0
	glow.distance_fade_length = 8.0
	add_child(glow)
	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.9
	agent.target_desired_distance = 1.0
	agent.radius = r
	agent.height = h
	agent.path_max_distance = 4.0
	add_child(agent)
	voice = AudioStreamPlayer3D.new()
	voice.max_distance = 40.0
	voice.unit_size = 7.0
	voice.attenuation_filter_cutoff_hz = 2500.0
	voice.attenuation_filter_db = -20.0
	voice.position.y = h * 0.8
	voice.pitch_scale = stats.pitch
	add_child(voice)
	feet = AudioStreamPlayer3D.new()
	feet.max_distance = 26.0
	feet.unit_size = 4.0
	feet.attenuation_filter_cutoff_hz = 2000.0
	feet.attenuation_filter_db = -18.0
	add_child(feet)


## True if a hit at this world position is on the head (more damage).
func is_head_hit(pos: Vector3) -> bool:
	var h: float = stats.height
	if kind == "gargoyle":
		return pos.y > global_position.y + h * 0.75
	return pos.y > global_position.y + h * float(stats.head)


# ------------------------------------------------------------------ states

func _set_state(s: State) -> void:
	state = s
	_state_time = 0.0
	match s:
		State.IDLE:
			velocity = Vector3.ZERO
		State.PATROL:
			_pick_patrol_point()
		State.ALERT:
			_say(true)
		State.CHASE:
			_repath = 0.0


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	_state_time += delta
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("fps_player") as FpsPlayer
	_think -= delta
	if _think <= 0.0:
		_think = 0.2 + _rng.randf() * 0.05
		_perceive()
	var desired := Vector3.ZERO
	match state:
		State.IDLE:
			if _state_time > _rng.randf_range(2.0, 5.0):
				_set_state(State.PATROL)
		State.PATROL:
			desired = _nav_velocity(stats.walk)
			if agent.is_navigation_finished() or _state_time > 14.0:
				_set_state(State.IDLE)
		State.ALERT:
			_face(_player.global_position, delta, 8.0)
			if _state_time > (1.1 if kind == "boss" else 0.5):
				_set_state(State.CHASE)
		State.CHASE:
			desired = _chase(delta)
		State.ATTACK:
			desired = _attack(delta)
		State.STAGGER:
			if _state_time > _stagger_duration():
				if _anim:
					_anim.speed_scale = 1.0
				_set_state(State.CHASE)
	# Knockback decays; gravity for walkers.
	_knock = _knock.lerp(Vector3.ZERO, minf(delta * 6.0, 1.0))
	var v := desired + _knock
	# Heavy demons build up speed slowly, small ones scurry.
	var accel := 3.5 if _heavy else 7.0
	velocity.x = lerpf(velocity.x, v.x, minf(delta * accel, 1.0))
	velocity.z = lerpf(velocity.z, v.z, minf(delta * accel, 1.0))
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= 18.0 * delta
	move_and_slide()
	var flat := Vector3(velocity.x, 0, velocity.z)
	if flat.length() > 0.4 and state != State.ATTACK and state != State.STAGGER and state != State.ALERT:
		_face(global_position + flat, delta, 4.0 if _heavy else 8.0)
	_update_bank(delta)
	_update_audio(delta, flat.length())


func _perceive() -> void:
	if _player == null or _player.is_dead:
		if state in [State.CHASE, State.ATTACK, State.ALERT]:
			_set_state(State.IDLE)
		return
	if state in [State.IDLE, State.PATROL]:
		if can_see_player():
			_set_state(State.ALERT)
			_last_seen = _player.global_position
	elif state == State.CHASE:
		if can_see_player(true):
			_last_seen = _player.global_position
			_lost_time = 0.0
		else:
			_lost_time += 0.2


## Called by the game when the player makes noise (gunshot, sprinting steps).
func hear(pos: Vector3, radius: float) -> void:
	if state in [State.IDLE, State.PATROL] and global_position.distance_to(pos) < radius:
		_last_seen = pos
		_set_state(State.ALERT)


func can_see_player(chasing: bool = false) -> bool:
	var to := _player.global_position - global_position
	var dist := to.length()
	if dist < 3.5:
		return true
	var sight := 30.0 if chasing else (24.0 if _player.flashlight_on else 11.0)
	if dist > sight:
		return false
	var fwd := global_basis.z
	if not chasing and fwd.dot(to.normalized()) < 0.2:
		return false
	var eye := global_position + Vector3(0, float(stats.height) * 0.8, 0)
	var q := PhysicsRayQueryParameters3D.create(eye, _player.head.global_position, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _nav_velocity(speed: float) -> Vector3:
	if agent.is_navigation_finished():
		return Vector3.ZERO
	var next := agent.get_next_path_position()
	var dir := next - global_position
	dir.y = 0
	if dir.length() < 0.05:
		return Vector3.ZERO
	return dir.normalized() * speed + _separation()


## Keep a little distance from other demons so a horde fans out.
func _separation() -> Vector3:
	var push := Vector3.ZERO
	for d in get_tree().get_nodes_in_group("fps_demon"):
		if d == self or not (d is FpsDemon) or d.state == State.DEAD:
			continue
		var off: Vector3 = global_position - d.global_position
		off.y = 0
		var want: float = float(stats.radius) + float(d.stats.radius) + 0.5
		var l := off.length()
		if l < want and l > 0.01:
			push += off / l * (want - l) * 2.0
	return push


func _pick_patrol_point() -> void:
	var map := get_world_3d().navigation_map
	var p := home + Vector3(_rng.randf_range(-9, 9), 0, _rng.randf_range(-9, 9))
	agent.target_position = NavigationServer3D.map_get_closest_point(map, p)


func _chase(delta: float) -> Vector3:
	if _player == null:
		return Vector3.ZERO
	var dist := global_position.distance_to(_player.global_position)
	var reach: float = stats.range + float(stats.radius) * 0.5
	if dist < reach and _attack_cd <= 0.0 and can_see_player(true):
		_start_attack()
		return Vector3.ZERO
	_repath -= delta
	if _repath <= 0.0:
		_repath = 0.25 if dist < 15.0 else 0.6
		agent.target_position = _player.global_position if _lost_time < 6.0 else _last_seen
	if dist < reach * 0.8:
		_face(_player.global_position, delta, 10.0)
		return Vector3.ZERO
	var speed: float = stats.speed
	# The boss gets angrier (faster) as he loses health.
	if kind == "boss":
		speed *= lerpf(1.35, 1.0, hp / max_hp)
	# Far away and in view: stalk slowly. Close: charge (with a roar).
	var sees := _lost_time <= 0.0
	if kind in ["minion", "hero", "brute"] and dist > 13.0 and sees:
		speed *= 0.55
		_charging = false
	elif not _charging and dist <= 13.0:
		_charging = true
		_say(true)
	# Slow down a little right before reaching the player (no sliding stop).
	speed *= clampf((dist - reach * 0.8) / 2.5, 0.4, 1.0)
	var vel := _nav_velocity(speed)
	# Imps and gargoyles weave from side to side: harder to hit, creepier.
	if kind in ["imp", "gargoyle"] and dist > 4.0 and vel.length() > 0.1:
		_weave_phase += delta * (3.0 if kind == "imp" else 2.0)
		var side := Vector3(-vel.z, 0, vel.x).normalized()
		vel += side * sin(_weave_phase) * speed * 0.45
	return vel


func _start_attack() -> void:
	_set_state(State.ATTACK)
	_attack_hit_done = false
	_attack_count += 1
	var windup: float = stats.windup
	var m := model
	if kind == "boss" and _attack_count % 3 == 0 and m.has_method("play_action"):
		m.call("play_action", "slam", windup * 1.3)
	elif kind == "boss" and _attack_count % 2 == 0 and m.has_method("play_action"):
		m.call("play_action", "attack_left", windup)
	elif m.has_method("play_attack"):
		m.call("play_attack", windup)
	FpsSfx.play_3d(get_parent(), global_position + Vector3.UP, "swing", -4.0, 0.7 / float(stats.pitch) * 0.8)
	if _rng.randf() < 0.5:
		_say(true)


func _attack(delta: float) -> Vector3:
	var windup: float = stats.windup
	if kind == "boss" and _attack_count % 3 == 0:
		windup *= 1.3
	var move := Vector3.ZERO
	if _player:
		if _state_time < windup:
			_face(_player.global_position, delta, 6.0)
		var lunge: float = stats.lunge
		if lunge > 0.0 and _state_time > windup * 0.5 and _state_time < windup:
			move = global_basis.z * lunge
	if not _attack_hit_done and _state_time >= windup:
		_attack_hit_done = true
		_land_blow()
	if _state_time >= windup + 0.45:
		_attack_cd = stats.cooldown
		_set_state(State.CHASE)
	return move


func _land_blow() -> void:
	if _player == null or _player.is_dead:
		return
	var to := _player.global_position - global_position
	to.y = 0
	var dist := to.length()
	var reach: float = stats.range + float(stats.radius) + 0.6
	var slam := kind == "boss" and _attack_count % 3 == 0
	if slam:
		# Ground slam: hits all around, shakes the room.
		FpsSfx.play_3d(get_parent(), global_position, "step_heavy", 8.0, 0.5)
		FpsFx.sparks(get_parent(), global_position + global_basis.z * 2.0, Vector3.UP)
		if dist < 6.0:
			_player.take_damage(float(stats.damage) * 1.2 * (1.0 - dist / 9.0), global_position)
		return
	var facing := global_basis.z.dot(to.normalized()) > 0.3
	if dist < reach and facing:
		_player.take_damage(stats.damage, global_position)


func _face(target: Vector3, delta: float, speed: float) -> void:
	var d := target - global_position
	d.y = 0
	if d.length() < 0.05:
		return
	var want := atan2(d.x, d.z)
	rotation.y = lerp_angle(rotation.y, want, minf(delta * speed, 1.0))


func _stagger_duration() -> float:
	return 0.55 if kind in ["imp", "minion", "gargoyle", "hero"] else 0.4


# ------------------------------------------------------------------ damage

## Pellets hit this demon. Returns true if it died.
func take_hit(damage: float, at: Vector3, dir: Vector3, pellet_count: int, headshot: bool) -> bool:
	if state == State.DEAD:
		return false
	hp -= damage
	_flash()
	if hp <= 0.0:
		_die(dir, damage, at)
		return true
	# Getting shot always makes them come for you.
	_last_seen = _player.global_position if _player else at
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	if damage >= float(stats.stagger) or (headshot and damage >= float(stats.stagger) * 0.6):
		_knock = flat * clampf(damage / float(stats.stagger), 1.0, 2.5) * (5.0 if kind != "boss" else 1.5)
		_set_state(State.STAGGER)
		if _anim:
			_anim.speed_scale = 0.3
		_stagger_tilt()
		_say(true)
	else:
		_knock += flat * minf(damage * 0.05, 2.0)
		if state in [State.IDLE, State.PATROL, State.ALERT]:
			_set_state(State.CHASE)
	return false


func _flash() -> void:
	_overlay.albedo_color.a = 0.85
	var tw := create_tween()
	tw.tween_property(_overlay, "albedo_color:a", 0.0, 0.18)


func _stagger_tilt() -> void:
	var body := model.get_node_or_null("Body") as Node3D
	if body == null:
		return
	var tw := create_tween()
	tw.tween_property(model, "rotation:x", -0.35, 0.08).set_ease(Tween.EASE_OUT)
	tw.tween_property(model, "rotation:x", 0.0, 0.35).set_ease(Tween.EASE_IN_OUT)


func _die(dir: Vector3, damage: float, at: Vector3) -> void:
	state = State.DEAD
	collision_layer = 0
	collision_mask = 0
	_overlay.albedo_color.a = 0.0
	FpsSfx.play_3d(get_parent(), global_position + Vector3.UP, "death", 2.0, float(stats.pitch) * _rng.randf_range(0.9, 1.1))
	FpsFx.blood(get_parent(), at, dir, 24)
	_spawn_ragdoll(dir, damage)
	died.emit(self)
	queue_free()


## The death "ragdoll": the figure freezes in its last pose and becomes a
## physics body that is thrown by the blast, tumbles and settles on the floor.
func _spawn_ragdoll(dir: Vector3, damage: float) -> void:
	var parent := get_parent()
	var body := RigidBody3D.new()
	body.collision_layer = 16
	body.collision_mask = 1 | 16
	var r: float = stats.radius
	var h: float = stats.height * float(stats.get("scale", 1.0))
	if kind == "gargoyle":
		h = 1.8
	body.mass = clampf(r * h * 40.0, 15.0, 400.0)
	var pm := PhysicsMaterial.new()
	pm.friction = 1.0
	pm.bounce = 0.05
	body.physics_material_override = pm
	body.linear_damp = 0.4
	body.angular_damp = 1.5
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(r * 1.8, h * 0.9, r * 1.4)
	shape.shape = box
	shape.position.y = h * 0.45
	body.add_child(shape)
	parent.add_child(body)
	body.global_transform = global_transform
	# Move the model into the corpse; stop its scripts and animation (pose freezes).
	var xf := model.global_transform
	remove_child(model)
	body.add_child(model)
	model.global_transform = xf
	model.process_mode = Node.PROCESS_MODE_DISABLED
	if kind == "gargoyle":
		var b := model.get_node_or_null("Body") as Node3D
		if b:
			b.position.y = 0.0
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	var force := clampf(damage / 60.0, 0.5, 1.5) * (1.0 if h < 2.5 else 0.5)
	# Set velocities directly (impulses before the first physics step ignore the mass).
	body.linear_velocity = flat * 3.5 * force + Vector3.UP * 1.6
	# Topple backwards (away from the shot) with a random twist.
	var axis := flat.cross(Vector3.UP).normalized() * -1.0
	body.angular_velocity = axis * (3.5 / maxf(h * 0.5, 0.6)) + Vector3(0, _rng.randf_range(-1.0, 1.0), 0)
	body.add_to_group("fps_corpse")
	var corpses := get_tree().get_nodes_in_group("fps_corpse")
	if corpses.size() > 24:
		corpses[0].queue_free()
	# After a while the corpse sinks into the floor and disappears.
	var tw := body.create_tween()
	tw.tween_interval(30.0)
	tw.tween_callback(func() -> void: body.freeze = true)
	tw.tween_property(body, "position:y", body.position.y - 2.5, 6.0)
	tw.tween_callback(body.queue_free)


# ------------------------------------------------------------------ audio

func _say(force: bool = false) -> void:
	if voice.playing and not force:
		return
	var v: String = stats.voice
	if v == "growl":
		v = "growl_%d" % _rng.randi_range(0, 2)
	voice.stream = FpsSfx.get_stream(v)
	voice.pitch_scale = float(stats.pitch) * _rng.randf_range(0.9, 1.1)
	voice.volume_db = 2.0 if kind in ["brute", "boss"] else -2.0
	voice.play()


func _update_audio(delta: float, speed: float) -> void:
	_voice_timer -= delta
	if _voice_timer <= 0.0:
		var hunting := state == State.CHASE
		_voice_timer = _rng.randf_range(2.5, 5.0) if hunting else _rng.randf_range(6.0, 14.0)
		_say()
	var steps: String = stats.steps
	if steps == "" or speed < 0.6:
		return
	_step_dist += speed * delta
	var stride := 1.2 + float(stats.height) * 0.35
	if _step_dist > stride:
		_step_dist = 0.0
		feet.stream = FpsSfx.get_stream(steps)
		feet.pitch_scale = _rng.randf_range(0.85, 1.15)
		feet.volume_db = 0.0 if steps == "step_heavy" else -4.0
		feet.play()


## Bank into turns: the figure tilts a little to the inside of a curve.
func _update_bank(delta: float) -> void:
	if state == State.STAGGER:
		return
	var yaw_rate := angle_difference(_prev_yaw, rotation.y) / maxf(delta, 0.001)
	_prev_yaw = rotation.y
	var speed := Vector2(velocity.x, velocity.z).length()
	var target := clampf(-yaw_rate * speed * 0.012, -0.22, 0.22)
	_bank = lerpf(_bank, target, minf(delta * 6.0, 1.0))
	model.rotation.z = _bank
