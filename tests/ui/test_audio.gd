extends SceneTree

const AudioManager = preload("res://src/audio/audio_manager.gd")

var _audio: AudioManager
var _capture := AudioEffectCapture.new()
var _players: Array[Node] = []
var _passed := 0
var _failures := 0

func _initialize() -> void:
	await process_frame
	var effect_index := AudioServer.get_bus_effect_count(0)
	_capture.buffer_length = 0.4
	AudioServer.add_bus_effect(0, _capture)
	var existing := Button.new()
	root.add_child(existing)
	if DisplayServer.get_name() == "headless":
		var silent := AudioManager.new()
		root.add_child(silent)
		silent.cue("birth")
		silent.set_instability(1.0)
		_check(silent.get_child_count() == 0 and existing.pressed.get_connections().is_empty(),
			"headless scene needs neither playback nor UI listeners")
		silent.free()
	var start := Time.get_ticks_usec()
	_audio = AudioManager.new(true)
	root.add_child(_audio)
	var setup_ms := (Time.get_ticks_usec() - start) / 1000.0
	_players = _audio.find_children("*", "AudioStreamPlayer", true, false)
	var added := Button.new()
	root.add_child(added)
	_check(_check_layout(), "bus graph routes every player through a named mixer group")
	_check(await _test_mixer(start), "mixer test completed")
	_check(await _test_buttons(existing, added), "button test completed")
	_check(await _test_effects(), "SFX test completed")
	_check(await _test_score(), "score test completed")
	_audio.cue("extinct")
	await create_timer(0.15).timeout
	_check(_duck() < 0.0, "extinction stinger ducks music")
	root.remove_child(_audio)
	_check(_duck() == 0.0 and not _wired(existing) and not _wired(added), "cleanup on detach")
	root.add_child(_audio)
	_check(_wired(existing) and _wired(added), "buttons reconnect on re-entry")
	_audio.free()
	_audio = AudioManager.new(true)
	root.add_child(_audio)
	_audio.cue("candidate")
	await create_timer(0.07).timeout
	var stop := Time.get_ticks_usec()
	_audio.free()
	print("Audio cancel during render: %.3f ms" % ((Time.get_ticks_usec() - stop) / 1000.0))
	_check(_duck() == 0.0 and existing.pressed.get_connections().is_empty(),
		"early shutdown releases audio worker and button listeners")
	existing.free()
	added.free()
	AudioServer.remove_bus_effect(0, effect_index)
	await create_timer(0.12).timeout
	print("Audio: %d passed, %d failures; setup %.3f ms" % [_passed, _failures, setup_ms])
	quit(1 if _failures > 0 else 0)

func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
	else:
		_failures += 1
		push_error("FAIL: " + label)

func _check_layout() -> bool:
	for bus: String in ["Music", "MusicDuck", "SFX", "Ambience", "UI", "Voice"]:
		var index := AudioServer.get_bus_index(bus)
		var destination := &"MusicDuck" if bus == "Music" else &"Master"
		if index < 0 or AudioServer.get_bus_send(index) != destination:
			return false
	for player: AudioStreamPlayer in _players:
		if player.bus not in [&"UI", &"Music", &"SFX", &"Ambience"]:
			return false
	return not _players.is_empty()

func _test_mixer(start: int) -> bool:
	_audio.apply_settings({"music": 0.5, "sfx": 0.5, "ambience": 0.5, "ui": 0.5})
	for bus: String in ["Music", "SFX", "Ambience", "UI"]:
		var index := AudioServer.get_bus_index(bus)
		_check(is_equal_approx(AudioServer.get_bus_volume_linear(index), 0.25), bus + " slider")
	var frames := PackedFloat64Array()
	var last := Time.get_ticks_usec()
	while _active(&"Music").is_empty() and Time.get_ticks_usec() - start < 8000000:
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
	if _active(&"Music").is_empty():
		return false
	print("Audio loops ready after %.1f ms" % ((Time.get_ticks_usec() - start) / 1000.0))
	if frames.size() > 0:
		frames.sort()
		print("Audio warmup frames: p95 %.3f ms p99 %.3f ms max %.3f ms" % [
			frames[ceili(0.95 * frames.size()) - 1], frames[ceili(0.99 * frames.size()) - 1], frames[-1]])
	_check(_active(&"Ambience").size() == 1, "ambience starts with music")
	_audio.apply_settings({"ambience": 0.0})
	await create_timer(0.12).timeout
	_check(await _peak() > 0.0001, "music reaches Master")
	_audio.apply_settings({"music": 0.0, "ambience": 0.5})
	await create_timer(0.12).timeout
	_check(await _peak() > 0.0001, "ambience reaches Master")
	_audio.apply_settings({"music": 0.0, "sfx": 0.0, "ambience": 0.0, "ui": -1.0})
	for bus: String in ["Music", "SFX", "Ambience", "UI"]:
		var index := AudioServer.get_bus_index(bus)
		_check(AudioServer.is_bus_mute(index) and is_finite(AudioServer.get_bus_volume_db(index)),
			bus + " mutes without storing -INF")
	_audio.cue("candidate")
	await create_timer(0.15).timeout
	_check(_duck() == 0.0 and await _peak() == 0.0, "zero sliders silence Master without ducking")
	return true

func _test_buttons(existing: Button, added: Button) -> bool:
	_audio.apply_settings({"ui": 1.25})
	_check(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(&"UI")), 1.0),
		"UI gain clamps to unity")
	existing.mouse_entered.emit()
	added.pressed.emit()
	_check(_active(&"UI").size() == 2, "existing hover and newly added press are audible")
	_check(await _peak() > 0.001, "only UI unmuted reaches Master")
	root.remove_child(added)
	_check(not _wired(added), "detached button releases listeners")
	root.add_child(added)
	_check(_wired(added), "button reparented without duplicate listeners")
	for event: String in ["cancel", "focus", "tree"]:
		_check(_trigger(event, &"UI") != null, event + " reaches UI")
	return true

func _test_effects() -> bool:
	_audio.apply_settings({"sfx": 1.0})
	var first := _trigger("birth", &"SFX")
	if first == null:
		return false
	var clip := first.stream
	var pitch := first.pitch_scale
	_check(_trigger("reproduction", &"SFX") != null, "birth and reproduction can coincide")
	var start := Time.get_ticks_usec()
	for i in 1000:
		_audio.cue("birth")
		_audio.cue("feed")
		_audio.cue("drink")
	print("Audio 3000 burst: %.3f ms" % ((Time.get_ticks_usec() - start) / 1000.0))
	_check(_active(&"SFX").size() == 2 and first.pitch_scale == pitch, "burst is rate-limited")
	for event: String in ["tool_ok", "tool_error"]:
		_check(_trigger(event, &"SFX") != null, event + " has a reserved voice")
	for event: String in ["feed", "drink", "death", "birth"]:
		await create_timer(0.30).timeout
		var voice := _trigger(event, &"SFX")
		if voice == null:
			return false
		_check(voice.pitch_scale >= 0.965 and voice.pitch_scale <= 1.035, event + " pitch bounds")
		if event == "birth":
			_check(voice.stream == clip and voice.pitch_scale != pitch, "cached clip, varied pitch")
	var count := _audio.find_children("*", "AudioStreamPlayer", true, false).size()
	_check(count == _players.size() and count <= 8, "fixed player cap after crowd")
	return true

func _test_score() -> bool:
	var player := _active(&"Music")[0]
	var layers := player.stream as AudioStreamSynchronized
	var bed := layers.get_sync_stream(0) as AudioStreamWAV
	var pulse := layers.get_sync_stream(1) as AudioStreamWAV
	_check(bed.loop_mode == AudioStreamWAV.LOOP_FORWARD and bed.loop_end == pulse.loop_end
		and pulse.loop_mode == bed.loop_mode and bed.mix_rate == pulse.mix_rate,
		"stems share a loop boundary")
	player.seek(bed.get_length() - 0.06)
	await create_timer(0.2).timeout
	_check(player.playing, "song survives a loop boundary")
	var playback := player.get_stream_playback()
	var quiet := layers.get_sync_stream_volume(1)
	_audio.set_instability(2.0)
	_audio.apply_settings({"music": 0.5})
	var accent := _trigger("candidate", &"SFX")
	if accent == null:
		return false
	await create_timer(0.15).timeout
	_check(_duck() < 0.0, "candidate ducks the dedicated bus")
	var candidate := accent.stream
	_audio.apply_settings({"music": 0.25})
	_check(_trigger("confirmed", &"SFX") == accent and accent.stream != candidate,
		"confirmation replaces candidate on one reserved voice")
	_check(_trigger("confirmed", &"SFX") == null, "confirmation repeat suppressed")
	await create_timer(1.35).timeout
	_check(layers.get_sync_stream_volume(1) > quiet and player.get_stream_playback() == playback,
		"instability fades in a layer without restarting the song")
	_audio.set_instability(-1.0)
	await create_timer(1.6).timeout
	_check(layers.get_sync_stream_volume(1) == quiet, "instability fades back to rest")
	_check(_duck() == 0.0 and is_equal_approx(
		AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(&"Music")), 0.0625),
		"natural release preserves Music adjustment made while ducked")
	return true

func _active(bus: StringName) -> Array[AudioStreamPlayer]:
	var result: Array[AudioStreamPlayer] = []
	for player: AudioStreamPlayer in _players:
		if player.bus == bus and player.playing:
			result.append(player)
	return result

func _trigger(event: String, bus: StringName) -> AudioStreamPlayer:
	var before := {}
	for player: AudioStreamPlayer in _active(bus):
		before[player] = player.get_stream_playback()
	_audio.cue(event)
	for player: AudioStreamPlayer in _active(bus):
		if player.get_stream_playback() != before.get(player):
			return player
	return null

func _wired(button: Button) -> bool:
	return button.mouse_entered.is_connected(_audio._hover) and button.pressed.is_connected(_audio._confirm)

func _duck() -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"MusicDuck"))

func _peak() -> float:
	_capture.clear_buffer()
	await create_timer(0.09).timeout
	var frames := _capture.get_frames_available()
	if frames == 0:
		return -1.0
	var peak := 0.0
	for frame: Vector2 in _capture.get_buffer(frames):
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	return peak
