extends SceneTree

const Router = preload("res://src/app/screen_router.gd")
const Settings = preload("res://src/config/game_settings.gd")
const Setup = preload("res://src/ui/startup_world_setup.gd")
const SIZES := [
	Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1080),
	Vector2i(1707, 720), Vector2i(1164, 655),
]

var _passed := 0
var _failed := 0
var _path := "res://.godot/menu_test_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var _capture := OS.get_cmdline_user_args().has("--capture-menu") and DisplayServer.get_name() != "headless"

func _initialize() -> void:
	await process_frame
	var original_scale := root.content_scale_factor
	var original_mode := root.mode
	for size: Vector2i in SIZES:
		var viewport := SubViewport.new()
		viewport.size = size
		if _capture:
			viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		_check(await _exercise_menu(viewport), "menu finished at %s" % size)
		_check(await _exercise_setup(viewport), "setup finished at %s" % size)
		viewport.free()
	_check(_persistence(), "settings round trip finished")
	_check(original_scale == root.content_scale_factor and original_mode == root.mode, "display untouched")
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(_path + suffix))
	await process_frame
	print("Menu: %d passed, %d failures" % [_passed, _failed])
	quit(1 if _failed else 0)

func _exercise_menu(viewport: SubViewport) -> bool:
	var router := Router.new(_path)
	var events: Array = []
	router.new_world_requested.connect(func(challenge: bool) -> void: events.append(challenge))
	router.continue_requested.connect(func() -> void: events.append("continue"))
	router.resume_requested.connect(func() -> void: events.append("resume"))
	router.library_requested.connect(func() -> void: events.append("library"))
	router.settings_changed.connect(func(values: Dictionary) -> void: events.append(values))
	viewport.add_child(router)
	router.show_menu(false, false)
	await _layout(viewport, "menu")
	_check(_focused(viewport, "SandboxButton"), "no save: focus on sandbox")
	_check((router.find_child("ContinueButton", true, false) as Button).disabled, "no slot assumed")
	_key(viewport, KEY_ESCAPE)
	_check(router.visible and events.is_empty(), "Esc cannot resume an absent world")
	_key(viewport, KEY_DOWN)
	_check(_focused(viewport, "ChallengeButton"), "arrow navigates to challenge")
	_key(viewport, KEY_ENTER)
	_click(router, "SandboxButton")
	_click(router, "LibraryButton")
	_check(events == [true, false, "library"] and router.visible, "parent owns transitions")
	router.show_menu(true, false)
	_check(_focused(viewport, "ContinueButton"), "existing save: focus on continue")
	_click(router, "ContinueButton")
	_check(events.pop_back() == "continue" and router.visible, "continue awaits controller")
	router.show_error("Não foi possível abrir o mundo.")
	await _layout(viewport, "notice")
	_key(viewport, KEY_ESCAPE)
	_check(_focused(viewport, "ContinueButton"), "error returns focus")

	_click(router, "SettingsButton")
	await _layout(viewport, "settings")
	_check(_focused(viewport, "MusicSlider"), "settings focus")
	var music := router.find_child("MusicSlider", true, false) as HSlider
	var original := router.get_settings()
	_key(viewport, KEY_RIGHT)
	_check(music.value > original.music and _focused(viewport, "MusicSlider"), "arrows edit volume")
	_key(viewport, KEY_DOWN)
	_check(_focused(viewport, "SfxSlider"), "down moves to next setting")
	_key(viewport, KEY_ESCAPE)
	_check(_focused(viewport, "SettingsButton") and router.get_settings() == original, "Esc discards edits and restores focus")
	_click(router, "SettingsButton")
	_check(is_equal_approx(music.value, original.music), "reopen discards draft")
	music.value = 0.0
	(router.find_child("InterfaceScale", true, false) as OptionButton).select(2)
	for id: String in ["FullscreenToggle", "LargeTextToggle", "ReduceMotionToggle"]:
		(router.find_child(id, true, false) as CheckBox).button_pressed = true
	_click(router, "ApplyButton")
	_check(_focused(viewport, "SettingsButton"), "apply restores focus")
	var saved := router.get_settings()
	_check(events.pop_back() == saved and saved.music == 0.0 and saved.large_text and saved.reduce_motion, "settings signal matches applied values")
	_check(saved.ui_scale == 1.1 and saved.fullscreen, "video preferences retained")
	_click(router, "SettingsButton")
	await _layout(viewport, "settings large")
	_click(router, "ResetButton")
	_click(router, "CancelButton")
	_check(router.get_settings() == saved, "cancel after reset leaves saved preferences intact")
	_click(router, "CreditsButton")
	await _layout(viewport, "credits")
	_click(router, "BackButton")
	_check(_focused(viewport, "CreditsButton"), "credits return focus")
	_click(router, "TutorialButton")
	for step in range(5):
		await _layout(viewport, "tutorial %d" % (step + 1))
		_check(_focused(viewport, "NextButton"), "guide remains open at %d" % (step + 1))
		_click(router, "NextButton")
	_check(_focused(viewport, "TutorialButton"), "tutorial ends on step five")
	router.show_menu(true, true)
	await _layout(viewport, "pause")
	_key(viewport, KEY_ESCAPE)
	_check(events.pop_back() == "resume" and router.visible, "Esc asks parent to resume")
	router.close_menu()
	_check(not router.visible, "controller closes menu")
	router.free()
	var restored := Router.new(_path)
	viewport.add_child(restored)
	_check(restored.get_settings() == saved, "new router loads isolated preferences")
	restored.free()
	return true

func _exercise_setup(viewport: SubViewport) -> bool:
	var setup := Setup.new()
	setup.theme = Theme.new()
	setup.theme.default_font = preload("res://assets/fonts/SpaceGrotesk.ttf")
	setup.theme.default_font_size = 17
	viewport.add_child(setup)
	setup.set_reduced_motion(true)
	setup.show_setup()
	await _layout(viewport, "setup")
	var population := setup.find_child("PopulationPreset", true, false) as OptionButton
	var pace := setup.find_child("TimeScaleInput", true, false) as OptionButton
	var requests: Array = []
	setup.world_setup_requested.connect(func(world_seed: int, count: int, w: int, h: int, biome: String) -> void:
		requests.append([world_seed, count, w, h, biome])
	)
	for index in range(5):
		population.select(index)
		population.item_selected.emit(index)
		_check(setup.get_initial_population() == [2, 10, 45, 180, 1000][index], "population preset %d" % index)
		if index == 0:
			await _layout(viewport, "founders")
			_click(setup, "StartWorldButton")
			_check(requests.pop_back() == [4242, 2, 48, 48, "temperate"], "pair reaches controller intact")
	(setup.find_child("PopulationInput", true, false) as SpinBox).value = 86
	_check(setup.get_initial_population() == 86, "manual population preserved")
	_check(
		population.selected < 0 and population.text == "Manual",
		"manual population does not claim a preset"
	)
	setup.reset_setup()
	for index in range(3):
		pace.select(index)
		_click(setup, "StartWorldButton")
		_check(setup.get_time_scale() == [0.25, 1.0, 4.0][index], "clock preset %d" % index)
		_check(requests.pop_back() == [4242, 45, 48, 48, "temperate"], "pace does not change world request")
	setup.setup_cancelled.connect(func() -> void: requests.append("cancel"))
	_key(viewport, KEY_ESCAPE)
	_check(requests == ["cancel"], "Esc cancels setup")
	setup.free()
	return true

func _persistence() -> bool:
	var store := Settings.new(_path)
	store.read()
	_check(store.save({"sfx": 2.0, "ui": -1.0, "reduce_motion": "no", "ui_scale": 99}) == OK, "save preferences")
	var fresh := Settings.new(_path)
	fresh.read()
	_check(fresh.values.sfx == 1.0 and fresh.values.ui == 0.0 and not fresh.values.reduce_motion and fresh.values.ui_scale == 1.0, "invalid preferences sanitized")
	var file := FileAccess.open(_path, FileAccess.WRITE)
	file.store_string("{")
	file.close()
	var recovered := Settings.new(_path)
	_check(not recovered.read().is_empty() and recovered.values.music == 0.0, "truncated settings recover backup")
	file = FileAccess.open(_path, FileAccess.WRITE)
	file.store_string('{"version":99,"settings":{}}')
	file.close()
	var future := Settings.new(_path)
	_check(not future.read().is_empty() and future.save(Settings.DEFAULTS) != OK, "newer settings not overwritten")
	return true

func _layout(viewport: SubViewport, screen: String) -> void:
	await process_frame
	await process_frame
	var bounds := Rect2(Vector2.ZERO, Vector2(viewport.size)).grow(1)
	var overflow: Array[String] = []
	for node: Node in viewport.find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree() and not bounds.encloses(control.get_global_rect()):
			overflow.append("%s %s" % [control.name, control.get_global_rect()])
	_check(overflow.is_empty(), "%s %s overflow: %s" % [screen, viewport.size, overflow])
	var focus := viewport.gui_get_focus_owner()
	_check(focus != null and focus.is_visible_in_tree(), "%s has focus" % screen)
	if _capture and screen in ["menu", "settings large", "founders", "tutorial 1", "credits"]:
		await RenderingServer.frame_post_draw
		var file := "%s_%d_%s.png" % [_path.get_basename(), viewport.size.x, screen.replace(" ", "_")]
		_check(viewport.get_texture().get_image().save_png(file) == OK, "capture " + file)
		print("Menu screenshot: ", file)

func _focused(viewport: SubViewport, id: String) -> bool:
	var focus := viewport.gui_get_focus_owner()
	return focus != null and focus.name == id

func _click(parent: Node, id: String) -> void:
	var button := parent.find_child(id, true, false) as Button
	_check(button.is_visible_in_tree() and not button.disabled, "%s can be activated" % id)
	button.grab_focus()
	button.pressed.emit()

func _key(viewport: SubViewport, key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = pressed
		viewport.push_input(event)

func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: " + label)
