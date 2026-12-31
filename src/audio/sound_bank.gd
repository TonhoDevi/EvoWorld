extends RefCounted

const RATE := 12000
const BAR := 4.0
# Oito compassos em ré maior: baixo, vozes internas e resposta da celesta (MIDI).
const SCORE := [
	[50, 57, 66, 76], [47, 54, 62, 69], [43, 50, 59, 71], [45, 52, 62, 76],
	[50, 57, 64, 78], [42, 49, 57, 73], [43, 50, 59, 74], [45, 52, 61, 69],
]

var _stop := Semaphore.new()
var _stopped := false

func cancel() -> void:
	_stop.post()

# Só a thread de síntese lê o semáforo. Evita esperar um compasso inteiro ao sair.
func _cancelled() -> bool:
	_stopped = _stopped or _stop.try_wait()
	return _stopped

static func effect(event: String, start: float, end: float, duration: float,
		peak: float) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	var count := roundi(duration * RATE)
	bytes.resize(count * 2)
	var paired := event in ["confirm", "tree", "birth", "reproduction"]
	var grain := 0.68 if event == "feed" else (0.16 if event == "tool_error" else 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 709
	var phase := 0.0
	for i in count:
		var t := float(i) / count
		var frequency := lerpf(start, end, t)
		if paired:
			frequency = start if t < 0.5 else end
			t = fmod(t * 2.0, 1.0)
		phase += TAU * frequency / RATE
		var envelope := minf(1.0, t * 30.0) * (1.0 - t) * (1.0 - t)
		var tone := 0.78 * sin(phase) + 0.22 * sin(phase * 2.01)
		if grain > 0.0:
			tone = lerpf(tone, rng.randf_range(-1.0, 1.0), grain)
		bytes.encode_s16(2 * i, roundi(32767.0 * peak * envelope * tone))
	return _wav(bytes, false)

# Trabalho isolado: não acessa Nodes, AudioServer ou RNG da simulação.
func render() -> Dictionary:
	var tracks := {}
	var reflection := _silence(BAR * SCORE.size())
	var pulse := _silence(BAR * SCORE.size())
	for bar in SCORE.size():
		if _cancelled():
			return {}
		var chord: Array = SCORE[bar]
		var at := bar * BAR
		for voice in 3:
			_note(reflection, at + voice * 0.12, BAR + 1.4, chord[voice], 0.063, true)
		_note(reflection, at + 0.8, 2.8, chord[3], 0.068)
		if bar % 2 == 0:
			_note(reflection, at + 2.55, 2.1, chord[2] + 12, 0.042)
		for beat in 4:
			_note(pulse, at + beat, 0.85, chord[beat % 2] - 12, 0.12)
			_note(pulse, at + beat + 0.5, 0.43, chord[2], 0.043)
	if _cancelled():
		return {}
	tracks["reflection"] = _encode(reflection, true)
	tracks["pulse"] = _encode(pulse, true)
	if _cancelled():
		return {}
	tracks["shore"] = _shore()
	tracks["candidate"] = _chime([62, 69, 76], 0.22)
	tracks["confirmed"] = _chime([62, 66, 69, 76, 78, 86], 0.16)
	tracks["extinct"] = _chime([69, 64, 59, 54, 47], 0.35)
	return tracks

static func _silence(seconds: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(roundi(seconds * RATE))
	return samples

func _note(samples: PackedFloat32Array, at: float, length: float, midi: int,
		gain: float, pad: bool = false) -> void:
	var offset := roundi(at * RATE)
	var count := roundi(length * RATE)
	var step := TAU * 440.0 * pow(2.0, (midi - 69) / 12.0) / RATE
	for i in count:
		if i % 4096 == 0 and _cancelled():
			return
		var t := float(i) / count
		var phase := step * i
		var wave: float
		if pad:
			var swell := sin(PI * t)
			wave = swell * swell * (sin(phase) + 0.42 * sin(phase * 1.004))
		else:
			var decay := minf(1.0, t * 80.0) * (1.0 - t) * (1.0 - t)
			wave = decay * (sin(phase) + 0.26 * (1.0 - t) * sin(phase * 2.008))
		# A cauda do último acorde continua no primeiro compasso, sem cortar o loop.
		samples[(offset + i) % samples.size()] += wave * gain

func _chime(notes: Array, interval: float) -> AudioStreamWAV:
	var samples := _silence(interval * notes.size() + 1.35)
	for i in notes.size():
		_note(samples, interval * i, 1.35, notes[i], 0.13)
	return _encode(samples, false)

func _shore() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 707
	var samples := _silence(11.0)
	var wind := 0.0
	for i in samples.size():
		if i % 4096 == 0 and _cancelled():
			return null
		wind = lerpf(wind, rng.randf_range(-1.0, 1.0), 0.092)
		var phase := TAU * i / samples.size()
		var swell := 0.065 + 0.025 * sin(phase * 2.0) + 0.014 * sin(phase * 5.0)
		samples[i] = wind * swell * minf(1.0, minf(i, samples.size() - 1 - i) / 600.0)
	_note(samples, 3.4, 0.32, 87, 0.013)
	_note(samples, 3.58, 0.42, 90, 0.012)
	_note(samples, 8.2, 0.28, 78, 0.009)
	return _encode(samples, true)

func _encode(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(2 * samples.size())
	for i in samples.size():
		if i % 4096 == 0 and _cancelled():
			return null
		bytes.encode_s16(2 * i, roundi(clampf(samples[i], -1.0, 1.0) * 32767.0))
	return _wav(bytes, loop)

static func _wav(bytes: PackedByteArray, loop: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.mix_rate = RATE
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.data = bytes
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = bytes.size() >> 1
	return stream
