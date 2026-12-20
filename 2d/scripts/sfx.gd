class_name Sfx
## SOUND EFFECTS made in code (no sound files needed): thumps, whooshes, booms.
## Sfx.play(node, "hit") plays one. The volume follows Settings (Master bus).
## Every sound is generated once, the first time it is played.

const RATE := 22050
const VOICES := 12

static var _streams: Dictionary = {}
static var _players: Array = []
static var _next: int = 0
## The same sound twice within this many ms is skipped (no phasing, no stacking).
const MIN_GAP_MS := 45
static var _last_play: Dictionary = {}
## Every sound is normalised to this peak, and a limiter on the Master bus
## catches several loud ones at once (Execution + hit + slam), so nothing clips.
const PEAK := 0.8
## No single sound is played louder than this (PEAK 0.8 = -1.9 dB, so +1.5 dB stays below 0 dB).
const MAX_VOLUME_DB := 1.5
## Big moments (an EXECUTION) own the mix: the hit/slam sounds of the same impact are
## cut, and other sounds in the next DUCK_MS play DUCK_DB quieter, so they don't pile up.
const PRIORITY := ["execution"]
const DUCK_MS := 260
const DUCK_DB := -14.0
static var _duck_until: int = 0
static var _started: Dictionary = {}


static func play(from: Node, id: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if from == null or not from.is_inside_tree():
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(id, -1000)) < MIN_GAP_MS:
		return
	_last_play[id] = now
	if _players.is_empty() or not is_instance_valid(_players[0]):
		_make_pool(from.get_tree())
	if not _streams.has(id):
		var s := _generate(id)
		if s == null:
			return
		_streams[id] = s
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	if not p.is_inside_tree():
		return  # The pool joins the tree at the end of this frame.
	var vol := minf(volume_db, MAX_VOLUME_DB)
	if PRIORITY.has(id):
		for other in _players:
			if other != p and is_instance_valid(other) and other.playing and now - int(_started.get(other, -1000)) < 80:
				other.stop()
		_duck_until = now + DUCK_MS
	elif now < _duck_until:
		vol += DUCK_DB
	_started[p] = now
	p.stream = _streams[id]
	p.volume_db = vol
	p.pitch_scale = pitch * randf_range(0.93, 1.07)
	p.play()


static func _make_pool(tree: SceneTree) -> void:
	_players.clear()
	_started.clear()
	_add_limiter()
	var holder := Node.new()
	holder.name = "SfxPool"
	holder.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(holder)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		holder.add_child(p)
		_players.append(p)


static func _add_limiter() -> void:
	var bus := AudioServer.get_bus_index("Master")
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectHardLimiter:
			return
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	limiter.pre_gain_db = 0.0
	AudioServer.add_bus_effect(bus, limiter)


# ---------------------------------------------------------------- Synthesis

static func _generate(id: String) -> AudioStreamWAV:
	match id:
		"hit": return _build(0.22, func(t, n): return _sweep(t, 110.0, 45.0, 0.22) * _decay(t, 10.0) * 0.9 + n * _decay(t, 40.0) * 0.5)
		"heavy": return _build(0.45, func(t, n): return _sweep(t, 75.0, 30.0, 0.45) * _decay(t, 6.0) + n * _decay(t, 18.0) * 0.6)
		"swing": return _build(0.24, func(t, n): return n * sin(PI * clampf(t / 0.24, 0.0, 1.0)) * 0.45, 0.85)
		"whoosh_big": return _build(0.38, func(t, n): return n * sin(PI * clampf(t / 0.38, 0.0, 1.0)) * 0.6, 0.93)
		"roll": return _build(0.16, func(t, n): return n * _decay(t, 14.0) * 0.35, 0.9)
		"bolt": return _build(0.08, func(t, n): return _sweep(t, 1400.0, 500.0, 0.08) * _decay(t, 40.0) * 0.4 + n * _decay(t, 90.0) * 0.3)
		"bolt_hit": return _build(0.1, func(t, n): return n * _decay(t, 45.0) * 0.5 + _sweep(t, 300.0, 150.0, 0.1) * _decay(t, 30.0) * 0.4)
		"block": return _build(0.3, func(t, n): return (sin(TAU * 1480.0 * t) * 0.5 + sin(TAU * 2310.0 * t) * 0.3) * _decay(t, 14.0) * 0.5 + n * _decay(t, 80.0) * 0.3)
		"spikes": return _build(0.14, func(t, n): return n * _decay(t, 28.0) * 0.6 + _sweep(t, 600.0, 200.0, 0.14) * _decay(t, 25.0) * 0.3, 0.3)
		"quake": return _build(0.8, func(t, n): return (_sweep(t, 48.0, 32.0, 0.8) * 0.8 + n * 0.5) * _decay(t, 3.5), 0.95)
		"fire": return _build(0.35, func(t, n): return n * (0.5 + 0.5 * sin(TAU * 31.0 * t)) * _decay(t, 6.0) * 0.45, 0.6)
		"lava": return _build(0.14, func(t, n): return _sweep(t, 180.0, 420.0, 0.14) * _decay(t, 18.0) * 0.5)
		"execution": return _build(1.1, func(t, n): return _sweep(t, 60.0, 28.0, 1.1) * _decay(t, 3.0) + n * _decay(t, 9.0) * 0.6 + sin(TAU * 880.0 * t) * _decay(t, 4.0) * 0.18)
		"roar": return _build(0.8, func(t, n): return _saw(t, 95.0 + 12.0 * sin(TAU * 7.0 * t)) * sin(PI * clampf(t / 0.8, 0.0, 1.0)) * 0.45 + n * _decay(t, 4.0) * 0.2, 0.5)
		"hero_rise": return _build(1.2, func(t, n): return (sin(TAU * 330.0 * t) + sin(TAU * 415.0 * t) * 0.8 + sin(TAU * 495.0 * t) * 0.7) * minf(t * 6.0, 1.0) * _decay(t, 2.2) * 0.25)
		"heal": return _build(0.6, func(t, n): return (sin(TAU * 660.0 * t) + sin(TAU * 990.0 * t) * 0.5) * sin(PI * clampf(t / 0.6, 0.0, 1.0)) * 0.22)
		"warn": return _build(0.2, func(t, n): return sin(TAU * 520.0 * t) * _decay(t, 12.0) * 0.25)
	return null


## Builds a 16-bit mono sound. "fn(t, noise)" returns the sample (-1..1).
## "smooth" (0..1) low-passes the noise: higher = darker, softer noise.
static func _build(length: float, fn: Callable, smooth: float = 0.5) -> AudioStreamWAV:
	var count := int(length * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var n := 0.0
	var peak := 0.0001
	for i in count:
		var t := float(i) / RATE
		n = lerpf(rng.randf_range(-1.0, 1.0), n, smooth)
		var v: float = fn.call(t, n)
		# Short fade in and out so nothing clicks.
		v *= clampf((length - t) / 0.02, 0.0, 1.0) * clampf(t / 0.002, 0.0, 1.0)
		samples[i] = v
		peak = maxf(peak, absf(v))
	# Normalise: the loudest point is exactly PEAK (never hard-clipped).
	var gain := PEAK / peak
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(samples[i] * gain * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s


static func _decay(t: float, speed: float) -> float:
	return exp(-t * speed)


static func _sweep(t: float, f0: float, f1: float, length: float) -> float:
	# Phase of a sine whose frequency slides from f0 to f1.
	var k := (f1 - f0) / maxf(length, 0.001)
	return sin(TAU * (f0 * t + 0.5 * k * t * t))


static func _saw(t: float, f: float) -> float:
	return 2.0 * fmod(t * f, 1.0) - 1.0
