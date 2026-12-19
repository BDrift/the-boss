class_name FpsSfx
extends RefCounted
## All sounds of the dungeon shooter are made in code (the project has no sound
## files), so nothing needs importing. Each sound is generated once and cached.
## Play them with FpsSfx.play_3d(...) for positional (directional) sound, or
## FpsSfx.play_2d(...) for sounds in the player's head.

const RATE := 22050

static var _cache: Dictionary = {}


static func get_stream(sound: String) -> AudioStreamWAV:
	if _cache.has(sound):
		return _cache[sound]
	var s := _make(sound)
	_cache[sound] = s
	return s


## Plays a sound at a place in the world. Gets quieter and muffled with distance.
static func play_3d(parent: Node, pos: Vector3, sound: String, volume_db: float = 0.0,
		pitch: float = 1.0, max_distance: float = 45.0) -> AudioStreamPlayer3D:
	if parent == null or not parent.is_inside_tree():
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = get_stream(sound)
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.max_distance = max_distance
	p.unit_size = 6.0
	p.attenuation_filter_cutoff_hz = 3200.0
	p.attenuation_filter_db = -18.0
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()
	return p


static func play_2d(parent: Node, sound: String, volume_db: float = 0.0, pitch: float = 1.0) -> AudioStreamPlayer:
	if parent == null or not parent.is_inside_tree():
		return null
	var p := AudioStreamPlayer.new()
	p.stream = get_stream(sound)
	p.volume_db = volume_db
	p.pitch_scale = pitch
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	return p


# ---------------------------------------------------------------- generation

static func _to_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


static func _lp_coef(cutoff: float) -> float:
	return 1.0 - exp(-TAU * cutoff / RATE)


static func _make(sound: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sound)
	match sound:
		"shotgun":
			return _to_wav(_gunshot(rng))
		"pump":
			return _to_wav(_pump(rng))
		"shell_in":
			return _to_wav(_click(rng, 0.09, 1800.0, 0.7))
		"dry":
			return _to_wav(_click(rng, 0.06, 3500.0, 0.5))
		"step":
			return _to_wav(_thump(rng, 0.16, 700.0, 70.0, 0.55))
		"step_heavy":
			return _to_wav(_thump(rng, 0.32, 260.0, 42.0, 1.0))
		"step_claw":
			return _to_wav(_claw_step(rng))
		"growl_0", "growl_1", "growl_2":
			return _to_wav(_growl(rng, 1.3, 58.0 + rng.randf() * 20.0, 600.0))
		"screech":
			return _to_wav(_growl(rng, 0.8, 260.0, 2600.0))
		"roar":
			return _to_wav(_growl(rng, 2.2, 38.0, 420.0, 1.4))
		"death":
			return _to_wav(_death(rng))
		"flesh":
			return _to_wav(_flesh(rng))
		"impact":
			return _to_wav(_click(rng, 0.12, 5200.0, 0.55))
		"swing":
			return _to_wav(_swing(rng))
		"hurt":
			return _to_wav(_thump(rng, 0.35, 900.0, 95.0, 1.0))
		"pickup":
			return _to_wav(_pickup())
		"heartbeat":
			return _to_wav(_heartbeat(rng))
		"portal":
			return _to_wav(_portal(rng))
		"drone":
			return _to_wav(_drone(rng), true)
	return _to_wav(PackedFloat32Array([0.0]))


static func _gunshot(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(RATE * 1.1)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		# The crack: bright noise for a few ms, then darker and darker.
		var cutoff := lerpf(9000.0, 500.0, clampf(t * 6.0, 0.0, 1.0))
		lp += _lp_coef(cutoff) * (noise - lp)
		lp2 += _lp_coef(180.0) * (noise - lp2)
		var crack := lp * exp(-t * 14.0) * 1.6
		# The boom: a low sine that drops in pitch.
		phase += TAU * lerpf(95.0, 38.0, clampf(t * 4.0, 0.0, 1.0)) / RATE
		var boom := sin(phase) * exp(-t * 7.0) * 1.1
		# The room: a long low rumble (echo in the stone corridors).
		var tail := lp2 * exp(-t * 3.2) * 1.8
		var v := crack + boom + tail
		if t < 0.004:
			v *= t / 0.004
		out[i] = tanh(v * 1.4)
	return out


static func _pump(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(RATE * 0.45)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for start in [0.0, 0.2]:
			var dt: float = t - start
			if dt >= 0.0:
				var noise := rng.randf_range(-1.0, 1.0)
				lp += _lp_coef(2600.0) * (noise - lp)
				v += lp * exp(-dt * 60.0) * 1.2
				v += sin(TAU * 2300.0 * dt) * exp(-dt * 90.0) * 0.35
				v += sin(TAU * 140.0 * dt) * exp(-dt * 40.0) * 0.4
		out[i] = tanh(v)
	return out


static func _click(rng: RandomNumberGenerator, length: float, freq: float, vol: float) -> PackedFloat32Array:
	var n := int(RATE * length)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		lp += _lp_coef(freq) * (noise - lp)
		out[i] = (lp * 1.5 + sin(TAU * freq * 0.6 * t) * 0.3) * exp(-t * 70.0) * vol
	return out


static func _thump(rng: RandomNumberGenerator, length: float, cutoff: float, freq: float, vol: float) -> PackedFloat32Array:
	var n := int(RATE * length)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		lp += _lp_coef(cutoff) * (noise - lp)
		phase += TAU * freq * (1.0 - t * 0.8) / RATE
		var env := exp(-t * (10.0 / length))
		out[i] = (lp * 1.4 + sin(phase) * 0.8) * env * vol
	return out


static func _claw_step(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var a := _thump(rng, 0.18, 500.0, 60.0, 0.6)
	var b := _click(rng, 0.08, 4200.0, 0.35)
	for i in b.size():
		var j := i + int(RATE * 0.03)
		if j < a.size():
			a[j] += b[i]
	return a


## A demon voice: a rough low sawtooth with wobbling pitch, through a filter
## that opens and closes like a throat.
static func _growl(rng: RandomNumberGenerator, length: float, base: float, cutoff: float, vol: float = 1.0) -> PackedFloat32Array:
	var n := int(RATE * length)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var phase2 := 0.0
	var lp := 0.0
	var lp_b := 0.0
	var wob_rate := rng.randf_range(5.0, 9.0)
	for i in n:
		var t := float(i) / RATE
		var u := t / length
		var f := base * (1.0 + 0.25 * sin(u * PI) + 0.06 * sin(t * TAU * wob_rate)) * (1.0 + rng.randf_range(-0.04, 0.04))
		phase = fmod(phase + f / RATE, 1.0)
		phase2 = fmod(phase2 + f * 1.507 / RATE, 1.0)
		var saw := (phase * 2.0 - 1.0) * 0.7 + (phase2 * 2.0 - 1.0) * 0.35
		var noise := rng.randf_range(-1.0, 1.0)
		var src := saw * (0.7 + 0.5 * absf(noise)) + noise * 0.25
		var c := cutoff * (0.6 + 0.6 * sin(u * PI) + 0.2 * sin(t * 23.0))
		lp += _lp_coef(c) * (src - lp)
		lp_b += _lp_coef(c * 0.5) * (lp - lp_b)
		var env := sin(clampf(u, 0.0, 1.0) * PI)
		env = pow(env, 0.6)
		out[i] = tanh(lp_b * 2.2 * env * vol)
	return out


static func _death(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var g := _growl(rng, 1.4, 90.0, 900.0, 1.2)
	for i in g.size():
		var t := float(i) / RATE
		g[i] *= exp(-t * 1.2)
	return g


static func _flesh(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(RATE * 0.22)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		lp += _lp_coef(lerpf(2400.0, 300.0, t / 0.22)) * (noise - lp)
		out[i] = (lp * 1.8 + sin(TAU * 80.0 * t) * 0.5) * exp(-t * 18.0)
	return out


static func _swing(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(RATE * 0.35)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / 0.35
		var noise := rng.randf_range(-1.0, 1.0)
		lp += _lp_coef(400.0 + 2400.0 * sin(u * PI)) * (noise - lp)
		out[i] = lp * sin(u * PI) * 1.2
	return out


static func _pickup() -> PackedFloat32Array:
	var n := int(RATE * 0.3)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var f := 330.0 if t < 0.1 else 495.0
		out[i] = (sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.0 * t)) * exp(-fmod(t, 0.1) * 12.0) * 0.35
	return out


static func _heartbeat(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(RATE * 0.9)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for start in [0.0, 0.22]:
			var dt: float = t - start
			if dt >= 0.0:
				v += sin(TAU * 48.0 * dt) * exp(-dt * 18.0)
		out[i] = v * 0.9
	return out


static func _portal(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(RATE * 1.6)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / 1.6
		var noise := rng.randf_range(-1.0, 1.0)
		lp += _lp_coef(200.0 + 1800.0 * u) * (noise - lp)
		phase += TAU * (40.0 + 160.0 * u * u) / RATE
		out[i] = tanh((lp * 1.5 + sin(phase) * 0.6) * sin(u * PI) * 1.4)
	return out


## The dungeon itself: a low, slowly beating rumble that loops.
static func _drone(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var length := 8.0
	var n := int(RATE * length)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		lp += _lp_coef(120.0) * (noise - lp)
		# Frequencies are whole cycles per 8 s, so the loop has no click.
		var v := sin(TAU * 41.0 * t) * 0.35 + sin(TAU * 41.375 * t) * 0.3 + sin(TAU * 55.125 * t) * 0.18
		v *= 0.7 + 0.3 * sin(TAU * t / length * 2.0)
		out[i] = v * 0.5 + lp * 2.5
	# Fade the noise part across the loop point.
	var fade := int(RATE * 0.25)
	for i in fade:
		var w := float(i) / fade
		out[i] = out[i] * w + out[n - fade + i] * (1.0 - w)
	return out
