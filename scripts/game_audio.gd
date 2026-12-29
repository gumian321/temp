extends RefCounted
## Original synthesized sounds. No recordings or external sound banks.
const RATE = 16000
const HEARTBEAT_GAP := 0.14
const NOTES = {
	"menu": [55.0, 82.407, 130.813],
	"game": [65.406, 98.0, 146.832],
	"boss": [49.0, 73.416, 103.826],
}
static var music: Dictionary = {}
static var effects: Dictionary = {}

static func ambience(category: String) -> AudioStreamWAV:
	if music.has(category):return music[category]
	var duration := 4.0
	var count := int(RATE * duration)
	var samples := PackedByteArray()
	samples.resize(count * 2)
	var chord: Array = NOTES.get(category, NOTES.menu)
	var intensity := 1.0 if category=="menu" else (2.0 if category=="game" else 4.0)
	for i in count:
		var phase := TAU * float(i) / count
		var root := sin(phase * roundf(chord[0] * duration))
		var fifth := sin(phase * roundf(chord[1] * duration))
		var upper := sin(phase * roundf(chord[2] * duration) + sin(phase) * .8)
		var pulse := .65 + .35 * cos(phase * intensity)
		var sample := .08 * root * pulse + .034 * fifth + .032 * upper * (.5 + .5 * cos(phase))
		samples.encode_s16(i * 2, int(sample * 32767))
	music[category] = stream(samples, true)
	return music[category]

static func effect(type: int, looping: bool = false) -> AudioStreamWAV:
	var key := Vector2i(type, int(looping))
	if effects.has(key):return effects[key]
	var duration := .16
	var from_hz := 230.0 + (type % 7) * 65.0
	var to_hz := from_hz * .46
	var grit := .3
	if type >= 70 or type in [30,31,40,42,50,51,52,60,61]:
		duration = .075 if type in [70,71,72,73] else .21
		from_hz = 420.0 + (type % 8) * 62.0
		to_hz = from_hz * (.72 if type in [51,52,72,80] else 1.32)
		grit = .045
		if type == 71:
			duration = .23
			from_hz = 540.0
			to_hz = 1030.0
	elif type in [8,13,20,21,22,23,25,26]:
		duration = .24 + (type % 5) * .075
		from_hz = 110.0 + (type % 6) * 15.0
		to_hz = 40.0
		grit = .55
	if looping:
		duration = .5
		from_hz = 86.0 if type==41 else (54.0 if type==23 else 122.0)
		to_hz = from_hz
	var count := int(RATE * duration)
	var samples := PackedByteArray()
	samples.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 84277 + type
	var phase := 0.0
	var filtered_noise := 0.0
	for i in count:
		var progress := float(i) / count
		phase += TAU * lerpf(from_hz, to_hz, progress) / RATE
		filtered_noise = lerpf(filtered_noise, rng.randf_range(-1,1), .55)
		var envelope := minf(1.0, i / 72.0) * pow(1.0-progress, 2.0)
		if looping:
			envelope = .7 + .3 * sin(progress * TAU * 3)
			filtered_noise *= minf(1.0, minf(i, count-i) / 120.0)
		var tone := sin(phase) * .42 + sin(phase * 2.0) * .095
		if type == 71: tone += sin(phase * 1.5) * .23
		var sample := (tone + filtered_noise * grit) * envelope * (.27 if looping else .52)
		samples.encode_s16(i * 2, int(sample * 32767))
	effects[key] = stream(samples, looping)
	return effects[key]

static func heartbeat_strength(age: float) -> float:
	var second := age >= HEARTBEAT_GAP
	var local_time := age - HEARTBEAT_GAP if second else age
	var decay := clampf(1.0 - local_time / HEARTBEAT_GAP, 0.0, 1.0)
	return decay * decay * (0.68 if second else 1.0)

static func crystal_heartbeat() -> AudioStreamWAV:
	var tap_frames := roundi(RATE * HEARTBEAT_GAP)
	var samples := PackedByteArray()
	samples.resize(tap_frames * 2 * 2)
	for i in tap_frames * 2:
		var t := float(i % tap_frames) / RATE
		var pitch := 122.0 if i >= tap_frames else 102.0
		var phase := TAU * t * (pitch - 24.0 * t / HEARTBEAT_GAP)
		var tone := 0.65 * sin(phase) + 0.21 * sin(2.0 * phase) + 0.08 * sin(3.0 * phase)
		var amplitude := smoothstep(0.0, 0.012, t) * heartbeat_strength(float(i) / RATE)
		samples.encode_s16(i * 2, roundi(tone * amplitude * 32767.0))
	return stream(samples, false)

static func stream(samples: PackedByteArray, looping: bool) -> AudioStreamWAV:
	var result := AudioStreamWAV.new()
	result.format = AudioStreamWAV.FORMAT_16_BITS
	result.mix_rate = RATE
	result.data = samples
	if looping:
		result.loop_mode = AudioStreamWAV.LOOP_FORWARD
		result.loop_end = samples.size() / 2
	return result
