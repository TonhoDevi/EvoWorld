extends CanvasLayer

const Settings = preload("res://src/config/game_settings.gd")
const MainMenu = preload("res://src/ui/main_menu/main_menu.gd")
const ScenarioCatalog = preload("res://src/gameplay/scenario_catalog.gd")

signal scenario_requested(scenario_id: String)
signal sandbox_requested(population: int, recipe: String, life_form: int, seed: int)
signal continue_requested
signal library_requested
signal resume_requested
signal settings_changed(values: Dictionary)

var _menu := MainMenu.new()
var _history: Array[Dictionary] = []
var _in_game := false
var _preferences: Settings
var _settings_path: String
var _warning := ""
var _allow_display_changes := false
var _allow_vsync := false

func _init(settings_path: String = Settings.PATH) -> void:
	layer = 130
	process_mode = Node.PROCESS_MODE_ALWAYS
	_settings_path = settings_path

func _ready() -> void:
	# Os runners usam uma SceneTree própria, inclusive os benchmarks com vídeo.
	_allow_display_changes = (
		DisplayServer.get_name() != "headless"
		and get_tree().get_script() == null
		and get_viewport() == get_tree().root
		and _settings_path == Settings.PATH
		and not OS.get_cmdline_user_args().has("--benchmark")
		and not OS.get_cmdline_user_args().has("--gate-benchmark")
	)
	if not _allow_display_changes and _settings_path == Settings.PATH:
		_settings_path = ""
	_allow_vsync = (
		_allow_display_changes
		and not OS.get_cmdline_args().has("--disable-vsync")
		and DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
	)
	_preferences = Settings.new(_settings_path)
	_warning = _preferences.read()
	hide()
	add_child(_menu)
	_menu.buttons.Resume.pressed.connect(resume_requested.emit)
	_menu.buttons.Continue.pressed.connect(continue_requested.emit)
	_menu.buttons.Sandbox.pressed.connect(func() -> void: _push(_menu.sandbox, _menu.sandbox.first_control()))
	_menu.buttons.Scenarios.pressed.connect(func() -> void: _push(_menu.scenarios, _menu.scenarios.first_control()))
	_menu.buttons.Play.pressed.connect(scenario_requested.emit.bind(ScenarioCatalog.DEFAULT_SCENARIO))
	_menu.scenarios.scenario_selected.connect(scenario_requested.emit)
	_menu.scenarios.cancelled.connect(_back)
	_menu.sandbox.start_requested.connect(sandbox_requested.emit)
	_menu.sandbox.cancelled.connect(_back)
	_menu.buttons.Library.pressed.connect(library_requested.emit)
	_menu.buttons.Settings.pressed.connect(_show_settings)
	_menu.buttons.Tutorial.pressed.connect(_show_tutorial)
	_menu.buttons.Credits.pressed.connect(_push.bind(_menu.credits, _menu.buttons.Back))
	_menu.settings.applied.connect(_save_settings)
	_menu.settings.cancelled.connect(_back)
	_menu.back_requested.connect(_back)
	_apply_preferences()

func show_menu(can_continue: bool, in_game: bool) -> void:
	_history.clear()
	_in_game = in_game
	show()
	var first := _menu.start(can_continue, in_game)
	_menu.present(_menu.home, first)
	_restore_focus.call_deferred(first)
	if not _warning.is_empty():
		show_error(_warning)
		_warning = ""

func close_menu() -> void:
	_history.clear()
	hide()

func show_error(message: String) -> void:
	if not visible:
		show_menu(false, _in_game)
	_menu.show_notice(message)
	if _menu.current_page != _menu.notice:
		_push(_menu.notice, _menu.buttons.Dismiss)

func get_settings() -> Dictionary:
	return _preferences.values.duplicate()

func _restore_focus(first: Button) -> void:
	if not visible or _menu.current_page != _menu.home:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus == null or not _menu.is_ancestor_of(focus):
		first.grab_focus()

func _show_settings() -> void:
	_menu.settings.edit(get_settings())
	_push(_menu.settings, _menu.settings.first_control())

func _show_tutorial() -> void:
	_menu.show_step(0)
	_push(_menu.tutorial, _menu.buttons.Next)

func _push(page: Control, first: Control) -> void:
	_history.append({"page": _menu.current_page, "focus": get_viewport().gui_get_focus_owner()})
	_menu.present(page, first)

func _back() -> void:
	if not _history.is_empty():
		var previous: Dictionary = _history.pop_back()
		_menu.present(previous.page, previous.focus)
	elif _in_game:
		resume_requested.emit()

func _save_settings(values: Dictionary) -> void:
	var error := _preferences.save(values)
	if error != OK:
		show_error("Não foi possível salvar as preferências: " + error_string(error))
		return
	_apply_preferences()
	_back()
	settings_changed.emit(get_settings())

func _apply_preferences() -> void:
	var preferences := get_settings()
	_menu.theme.default_font_size = 22 if preferences.large_text else 18
	_menu.theme.set_font_size("font_size", "Eyebrow", 17 if preferences.large_text else 14)
	if not _allow_display_changes:
		return
	var window := get_window()
	var fullscreen := window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	if preferences.fullscreen != fullscreen:
		window.mode = Window.MODE_FULLSCREEN if preferences.fullscreen else Window.MODE_WINDOWED
	window.content_scale_factor = preferences.ui_scale
	if _allow_vsync:
		DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if preferences.vsync else DisplayServer.VSYNC_DISABLED
		)

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()

func _unhandled_input(_event: InputEvent) -> void:
	if visible:
		get_viewport().set_input_as_handled()
