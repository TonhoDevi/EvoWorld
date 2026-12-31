extends Node

const SoundBank = preload("res://src/audio/sound_bank.gd")
const DUCK_DB := -8.0

var target := 0.0
var _intensity := 0.0
var _layers := AudioStreamSynchronized.new()
var _music := AudioStreamPlayer.new()
var _ambience := AudioStreamPlayer.new()
var _accent := AudioStreamPlayer.new()
var _duck_bus: int
var _duck_db := 0.0
var _worker := Thread.new()
var _renderer: SoundBank
var _tracks: Dictionary = {}
var _pending := ""
var _next_sting_ms: Dictionary[String, int] = {}

func _init() -> void:
	_music.bus = &"Music"
	_ambience.bus = &"Ambience"
	_accent.bus = &"SFX"
	add_child(_music)
	add_child(_ambience)
	add_child(_accent)

func _ready() -> void:
	_duck_bus = AudioServer.get_bus_index(&"MusicDuck")
	if not _tracks.is_empty():
		_start_loops()
		return
	_renderer = SoundBank.new()
	var error := _worker.start(_renderer.render, Thread.PRIORITY_LOW)
	if error != OK:
		push_warning("Music unavailable: " + error_string(error))

func _exit_tree() -> void:
	if _worker.is_started():
		_renderer.cancel()
		_worker.wait_to_finish()
	_accent.stop()
	_music.stop()
	_ambience.stop()
	_pending = ""
	_next_sting_ms.clear()
	_duck_db = 0.0
	AudioServer.set_bus_volume_db(_duck_bus, 0.0)
	request_ready()

func _process(delta: float) -> void:
	if _worker.is_started() and not _worker.is_alive():
		_tracks = _worker.wait_to_finish()
		_start_loops()
	if _intensity != target:
		_intensity = move_toward(_intensity, target, delta / 1.25)
		if not _tracks.is_empty():
			_mix_layers()
	var duck := _accent.playing and not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX"))
	var goal := DUCK_DB if duck else 0.0
	if _duck_db != goal:
		var seconds := 0.08 if duck else 0.5
		_duck_db = move_toward(_duck_db, goal, delta * absf(DUCK_DB) / seconds)
		AudioServer.set_bus_volume_db(_duck_bus, _duck_db)

func _start_loops() -> void:
	_layers.stream_count = 2
	_layers.set_sync_stream(0, _tracks["reflection"])
	_layers.set_sync_stream(1, _tracks["pulse"])
	_mix_layers()
	_music.stream = _layers
	_ambience.stream = _tracks["shore"]
	_music.play()
	_ambience.play()
	if not _pending.is_empty():
		sting(_pending)
		_pending = ""

func _mix_layers() -> void:
	_layers.set_sync_stream_volume(0, -3.0 * _intensity)
	_layers.set_sync_stream_volume(1, linear_to_db(maxf(0.0001, _intensity)))

func sting(event: String) -> void:
	if AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")):
		return
	if _tracks.is_empty():
		if event != "candidate" or _pending.is_empty():
			_pending = event
		return
	var now := Time.get_ticks_msec()
	if now < _next_sting_ms.get(event, 0) or (event == "candidate" and _accent.playing):
		return
	_next_sting_ms[event] = now + 3000
	_accent.stream = _tracks[event]
	_accent.play()
