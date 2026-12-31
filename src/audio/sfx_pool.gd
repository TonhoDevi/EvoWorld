extends Node

const SoundBank = preload("res://src/audio/sound_bank.gd")
enum { INTERFACE, TOOL, WORLD }

# Pool, intervalo mínimo (ms), frequências inicial/final (Hz), duração (s), pico.
const SOUNDS := {
	"hover": [INTERFACE, 85, 760.0, 910.0, 0.055, 0.065],
	"confirm": [INTERFACE, 80, 554.4, 830.6, 0.14, 0.15],
	"cancel": [INTERFACE, 90, 493.9, 329.6, 0.14, 0.13],
	"focus": [INTERFACE, 180, 311.1, 440.0, 0.18, 0.10],
	"tree": [INTERFACE, 220, 293.7, 587.3, 0.26, 0.13],
	"tool_ok": [TOOL, 105, 392.0, 659.3, 0.15, 0.16],
	"tool_error": [TOOL, 220, 185.0, 116.5, 0.19, 0.17],
	"birth": [WORLD, 650, 587.3, 1174.7, 0.24, 0.12],
	"feed": [WORLD, 1100, 230.0, 90.0, 0.09, 0.085],
	"drink": [WORLD, 900, 410.0, 1050.0, 0.105, 0.09],
	"reproduction": [WORLD, 1200, 329.6, 493.9, 0.31, 0.11],
	"death": [WORLD, 950, 220.0, 110.0, 0.42, 0.10],
}

var _voices: Array[Array] = [[], [], []]
var _clips: Dictionary[String, AudioStreamWAV] = {}
var _worker := Thread.new()
var _pending: Dictionary[int, String] = {}
var _available_ms: Dictionary[String, int] = {}
var _variation := RandomNumberGenerator.new()

func _ready() -> void:
	for group: int in [INTERFACE, TOOL, WORLD]:
		for slot in (1 if group == TOOL else 2):
			var player := AudioStreamPlayer.new()
			player.bus = &"UI" if group == INTERFACE else &"SFX"
			add_child(player)
			_voices[group].append(player)
	var error := _worker.start(_render_clips)
	if error != OK:
		set_process(false)
		push_warning("SFX unavailable: " + error_string(error))

static func _render_clips() -> Dictionary[String, AudioStreamWAV]:
	var clips: Dictionary[String, AudioStreamWAV] = {}
	for event: String in SOUNDS:
		var data: Array = SOUNDS[event]
		clips[event] = SoundBank.effect(event, data[2], data[3], data[4], data[5])
	return clips

func _process(_delta: float) -> void:
	if _worker.is_alive():
		return
	_clips = _worker.wait_to_finish()
	set_process(false)
	for event: String in _pending.values():
		play(event)
	_pending.clear()

func _exit_tree() -> void:
	_pending.clear()
	for pool: Array in _voices:
		for player: AudioStreamPlayer in pool:
			player.stop()
	if _worker.is_started():
		_clips = _worker.wait_to_finish()
		set_process(false)

func play(event: String) -> void:
	if not SOUNDS.has(event):
		return
	var now := Time.get_ticks_msec()
	if now < _available_ms.get(event, 0):
		return
	var data: Array = SOUNDS[event]
	var group: int = data[0]
	var pool := _voices[group]
	var player: AudioStreamPlayer = pool.front()
	if group == WORLD and player.playing:
		player = pool.back()
		if player.playing:
			return
	if AudioServer.is_bus_mute(AudioServer.get_bus_index(player.bus)):
		return
	if _clips.is_empty():
		_pending[group] = event
		return
	# Reutiliza a voz mais antiga; uma multidão não toma as vozes de interação.
	pool.erase(player)
	pool.push_back(player)
	_available_ms[event] = now + int(data[1])
	player.stream = _clips[event]
	player.pitch_scale = _variation.randf_range(0.965, 1.035)
	player.volume_db = _variation.randf_range(-1.0, 0.0)
	player.play()
