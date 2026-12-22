class_name PlaceholderSfx
extends RefCounted
## Generated placeholder sounds (Phase 3.4) so every audio cue works before the real sounds arrive in
## Phase 6.4. Replace a cue by assigning a real AudioStream to the player node or export that uses it.
## PlaceholderSfx.get_sound(&"scrape") returns a cached AudioStreamWAV.

const RATE := 22050

static var _cache: Dictionary = {}


static func get_sound(sound: StringName) -> AudioStreamWAV:
	if not _cache.has(sound):
		_cache[sound] = _make(sound)
	return _cache[sound]


static func _make(sound: StringName) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sound)
	var samples := PackedFloat32Array()
	match sound:
		&"scrape": # Plaster dragged on stone.
			samples = _noise(rng, 0.28, 0.25, func(t: float) -> float: return minf(t * 30.0, 1.0) * exp(-t * 9.0))
		&"creak": # Plaster straining: a wobbling low tone with grit.
			samples = _tone(0.7, func(t: float) -> float: return 170.0 + 60.0 * sin(t * 23.0), 0.5,
				func(t: float) -> float: return minf(t * 8.0, 1.0) * exp(-t * 2.0))
			_mix(samples, _noise(rng, 0.7, 0.4, func(t: float) -> float: return 0.25 * exp(-t * 3.0)))
		&"heartbeat": # Lub-dub.
			samples = _tone(0.45, func(_t: float) -> float: return 52.0, 0.9,
				func(t: float) -> float: return exp(-t * 28.0) + 0.7 * exp(-maxf(t - 0.17, 0.0) * 28.0) * float(t > 0.17))
		&"breath": # A slow exhale close to the ear.
			samples = _noise(rng, 0.9, 0.85, func(t: float) -> float: return 0.35 * sin(PI * t / 0.9))
		&"shutter":
			samples = _noise(rng, 0.12, 0.0, func(t: float) -> float: return exp(-t * 60.0) + 0.6 * exp(-maxf(t - 0.06, 0.0) * 70.0) * float(t > 0.06))
		&"click":
			samples = _noise(rng, 0.04, 0.0, func(t: float) -> float: return exp(-t * 150.0))
		&"slam":
			samples = _tone(0.6, func(_t: float) -> float: return 48.0, 0.0, func(t: float) -> float: return exp(-t * 7.0))
			_mix(samples, _noise(rng, 0.6, 0.6, func(t: float) -> float: return 0.8 * exp(-t * 12.0)))
		&"rattle":
			samples = _noise(rng, 0.3, 0.3, func(t: float) -> float: return absf(sin(t * 90.0)) * exp(-t * 6.0))
		&"hit": # Screen-crack hit on the first touch.
			samples = _noise(rng, 0.45, 0.2, func(t: float) -> float: return exp(-t * 10.0))
			_mix(samples, _tone(0.45, func(_t: float) -> float: return 70.0, 0.0, func(t: float) -> float: return 0.8 * exp(-t * 8.0)))
		&"sting": # Death scare: clashing tones.
			for f in [233.0, 247.0, 370.0]:
				var part := _tone(1.2, func(_t: float) -> float: return f, 0.0, func(t: float) -> float: return 0.3 * minf(t * 40.0, 1.0) * exp(-t * 1.8))
				if samples.is_empty():
					samples = part
				else:
					_mix(samples, part)
		&"bell": # One ring of the fire bell.
			for f in [880.0, 1320.0, 2210.0]:
				var part := _tone(1.6, func(_t: float) -> float: return f, 0.0, func(t: float) -> float: return 0.35 * minf(t * 200.0, 1.0) * exp(-t * 2.2) * (0.6 + 0.4 * sin(t * 40.0)))
				if samples.is_empty():
					samples = part
				else:
					_mix(samples, part)
		&"rain": # Steady rain (loops in the prologue).
			samples = _noise(rng, 2.0, 0.55, func(_t: float) -> float: return 0.35)
		&"pencil": # A pencil stroke.
			samples = _noise(rng, 0.18, 0.1, func(t: float) -> float: return 0.25 * sin(PI * t / 0.18))
		&"chime": # A part of the portrait comes alive.
			for f in [523.0, 659.0, 784.0]:
				var part := _tone(1.4, func(_t: float) -> float: return f, 0.0, func(t: float) -> float: return 0.25 * minf(t * 60.0, 1.0) * exp(-t * 2.5))
				if samples.is_empty():
					samples = part
				else:
					_mix(samples, part)
		&"drawer":
			samples = _noise(rng, 0.45, 0.5, func(t: float) -> float: return 0.6 * sin(PI * t / 0.45))
		_:
			samples = _noise(rng, 0.1, 0.0, func(t: float) -> float: return exp(-t * 40.0))
	return _to_wav(samples)


## Noise with a one-pole low-pass (`smooth` 0 = bright, near 1 = dull) and an envelope.
static func _noise(rng: RandomNumberGenerator, seconds: float, smooth: float, env: Callable) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	var last := 0.0
	for i in out.size():
		var t := float(i) / RATE
		last = lerpf(rng.randf_range(-1.0, 1.0), last, smooth)
		out[i] = last * env.call(t)
	return out


static func _tone(seconds: float, freq: Callable, grit: float, env: Callable) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	var phase := 0.0
	for i in out.size():
		var t := float(i) / RATE
		phase += TAU * freq.call(t) / RATE
		var s := sin(phase)
		s = lerpf(s, signf(s), grit * 0.3)
		out[i] = s * env.call(t)
	return out


static func _mix(into: PackedFloat32Array, other: PackedFloat32Array) -> void:
	for i in mini(into.size(), other.size()):
		into[i] += other[i]


static func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var peak := 0.001
	for s in samples:
		peak = maxf(peak, absf(s))
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i] / peak * 0.9, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
