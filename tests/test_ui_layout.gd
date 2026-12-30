extends SceneTree

const HUDScript = preload("res://src/ui/hud.gd")
const StartupWorldSetupScript = preload("res://src/ui/startup_world_setup.gd")

const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1920, 1080),
	Vector2i(2560, 1080),
]

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if arguments.has("--capture-real-hud"):
		call_deferred("_run_real_hud_capture")
	else:
		call_deferred("_run")

func _run() -> void:
	await run_tests()

func run_tests() -> void:
	await process_frame
	await process_frame

	for size: Vector2i in SIZES:
		await test_size(size)

	print("UI layout: %d passed, %d failures" % [_passed, _failures])
	quit(1 if _failures > 0 else 0)

func _run_real_hud_capture() -> void:
	await process_frame
	await process_frame
	var main_scene: Node = load("res://main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	await process_frame
	await process_frame

	var hud: HUDScript = null
	for node in main_scene.find_children("*", "CanvasLayer", true, false):
		var candidate: HUDScript = node as HUDScript
		if candidate != null:
			hud = candidate
			break
	if hud == null:
		push_error("FAIL: real HUD capture could not find EvoWorldHUD")
		quit(1)
		return

	hud.close_world_setup()
	await process_frame
	await process_frame
	await process_frame
	await process_frame
	await process_frame
	await process_frame

	var output_path: String = "ui-hud-final.png"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-path="):
			output_path = argument.trim_prefix("--capture-path=")
	if not output_path.is_absolute_path():
		output_path = ProjectSettings.globalize_path("res://" + output_path)
	var image: Image = root.get_texture().get_image()
	var save_error: Error = image.save_png(output_path)
	if save_error != OK:
		push_error("FAIL: could not save real HUD screenshot: " + output_path)
		quit(1)
		return
	print("Real HUD screenshot: " + output_path)
	quit(0)

func test_size(p_size: Vector2i) -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "Viewport" + str(p_size.x) + "x" + str(p_size.y)
	viewport.size = p_size
	root.add_child(viewport)
	await process_frame

	var hud: HUDScript = HUDScript.new()
	hud.name = "TestHUD"
	viewport.add_child(hud)
	await process_frame
	await process_frame

	hud.show_world_setup()
	await process_frame
	await process_frame

	check(
		viewport.gui_get_focus_owner() != null,
		"startup setup has focus at " + str(p_size)
	)
	check(
		hud.find_child("SetupPanel", true, false) != null,
		"startup setup panel exists at " + str(p_size)
	)
	check(
		hud.find_child("SeedInput", true, false) != null,
		"seed field exists at " + str(p_size)
	)
	check(
		hud.find_child("StartWorldButton", true, false) != null,
		"start button exists at " + str(p_size)
	)
	check(
		hud.find_child("SetupBackdrop", true, false) != null,
		"startup backdrop exists at " + str(p_size)
	)
	check(
		hud.find_child("StartupWorldPreview", true, false) != null,
		"startup preview image exists at " + str(p_size)
	)
	check(
		hud.find_child("SetupStatusCard", true, false) != null,
		"startup status card exists at " + str(p_size)
	)
	var startup: StartupWorldSetupScript = hud.find_child("StartupWorldSetup", true, false) as StartupWorldSetupScript
	check(startup != null, "startup setup controller exists at " + str(p_size))
	if startup != null:
		var configuration: Dictionary = startup.get_configuration()
		check(
			int(configuration.get("seed", -1)) == 4242
				and int(configuration.get("population", -1)) == 45
				and int(configuration.get("width", -1)) == 48
				and int(configuration.get("height", -1)) == 48
				and String(configuration.get("preset", "")) == "temperate",
			"startup defaults are reproducible at " + str(p_size)
		)
		check(
			startup.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"startup root preserves click pass-through at " + str(p_size)
		)
		var backdrop: ColorRect = startup.find_child("SetupBackdrop", true, false) as ColorRect
		var setup_panel: PanelContainer = startup.find_child("SetupPanel", true, false) as PanelContainer
		var setup_style: StyleBoxFlat = setup_panel.get_theme_stylebox("panel") as StyleBoxFlat
		check(
			backdrop != null and backdrop.mouse_filter == Control.MOUSE_FILTER_STOP
				and backdrop.get_global_rect().encloses(Rect2(Vector2.ZERO, Vector2(p_size))),
			"startup modal owns the backdrop input at " + str(p_size)
		)
		check(
			backdrop != null and backdrop.color.a >= 0.70,
			"startup backdrop has readable contrast at " + str(p_size)
		)
		check(
			setup_style != null and setup_style.bg_color.a >= 0.95,
			"startup panel remains opaque on first frame at " + str(p_size)
		)
		check(
			setup_panel.size.x <= p_size.x * 0.61 and setup_panel.size.y <= p_size.y * 0.66,
			"startup panel stays compact at " + str(p_size)
		)
		check(
			startup.is_ancestor_of(viewport.gui_get_focus_owner()),
			"startup focus stays inside the modal at " + str(p_size)
		)
	check_visible_controls(hud, p_size, "startup setup")

	hud.close_world_setup()
	await process_frame
	await process_frame

	check(
		viewport.gui_get_focus_owner() != null,
		"main HUD restores focus at " + str(p_size)
	)
	check(
		hud.find_child("InspectorPanel", true, false) != null,
		"inspector exists at " + str(p_size)
	)
	check(
		hud.find_child("LineagePanel", true, false) != null,
		"lineage exists at " + str(p_size)
	)
	check(
		hud.find_child("BrainPanel", true, false) != null,
		"brain exists at " + str(p_size)
	)
	check(
		hud.find_child("BrainView", true, false) == null,
		"permanent brain visualization is removed at " + str(p_size)
	)
	check(
		hud.find_child("OpenNeuralLabButton", true, false) != null,
		"compact Neural Lab launcher exists at " + str(p_size)
	)
	check(
		(hud.find_child("OpenNeuralLabButton", true, false) as Button).disabled,
		"Neural Lab launcher waits for a creature selection at " + str(p_size)
	)
	check(
		(hud.find_child("RaiseToolButton", true, false) as Button) != null
			and (hud.find_child("LowerToolButton", true, false) as Button) != null
			and (hud.find_child("FlattenToolButton", true, false) as Button) != null,
		"terrain God Mode controls exist at " + str(p_size)
	)
	check(
		hud.find_child("MetricsPanel", true, false) != null,
		"metrics exist at " + str(p_size)
	)
	check(
		hud.find_child("MetricCards", true, false) != null
			and hud.find_child("MetricsSparkline", true, false) != null,
		"metrics card and history graph exist at " + str(p_size)
	)
	check(
		hud.find_child("PauseButton", true, false) != null,
		"pause control exists at " + str(p_size)
	)
	check(
		hud.find_child("WaterToolButton", true, false) != null,
		"tool control exists at " + str(p_size)
	)
	check(
		hud.find_child("MainUI", true, false).is_ancestor_of(viewport.gui_get_focus_owner()),
		"main HUD regains focus after modal close at " + str(p_size)
	)
	check_main_mouse_filters(hud, p_size)
	check_hud_panel_spacing(hud, p_size)
	hud.update_metrics({
		"population": 45,
		"births": 2,
		"deaths": 1,
		"food_obtained": 6.0,
		"step_count": 3,
		"average_energy": 72.0,
		"temperature": 22.5,
		"rainfall": 1.2,
	})
	await process_frame
	check(
		(hud.find_child("MetricsEnvironment", true, false) as Label).text.find("22.5") >= 0,
		"metrics environment reflects snapshots at " + str(p_size)
	)
	check(
		(hud.find_child("PopulationMetricCard", true, false) as Control).find_children(
			"*",
			"Label",
			true,
			false
		).size() >= 2,
		"population metric card is populated at " + str(p_size)
	)
	check_visible_controls(hud, p_size, "main HUD")
	hud.update_inspector("No creature selected")
	check(
		not (hud.find_child("LeftPanel", true, false) as Control).visible
			and not (hud.find_child("RightPanel", true, false) as Control).visible,
		"empty selection hides nonessential inspection panels at " + str(p_size)
	)
	hud.update_inspector("ID 1 | Gen 0")
	check(
		(hud.find_child("LeftPanel", true, false) as Control).visible
			and (hud.find_child("RightPanel", true, false) as Control).visible,
		"selection restores inspection panels at " + str(p_size)
	)
	hud.set_compact_mode(true)
	check(
		not (hud.find_child("MetricsPanel", true, false) as Control).visible,
		"1000-creature compact mode removes redundant metrics at " + str(p_size)
	)

	viewport.free()
	await process_frame

func check_visible_controls(p_hud: HUDScript, p_size: Vector2i, p_phase: String) -> void:
	var screen: Rect2 = Rect2(Vector2.ZERO, Vector2(p_size))
	for node in p_hud.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if not control.is_visible_in_tree():
			continue
		var rect: Rect2 = control.get_global_rect()
		if rect.size.x <= 0.0 or rect.size.y <= 0.0:
			continue
		var outside: bool = (
			rect.position.x < -1.0
			or rect.position.y < -1.0
			or rect.end.x > screen.end.x + 1.0
			or rect.end.y > screen.end.y + 1.0
		)
		check(
			not outside,
			p_phase + " control " + str(p_hud.get_path_to(control)) + " stays on-screen at " + str(p_size)
				+ " (rect " + str(rect) + ")"
		)

func check_main_mouse_filters(p_hud: HUDScript, p_size: Vector2i) -> void:
	for node_name: String in [
		"EvoWorldHUDRoot",
		"MainUI",
		"BrainPanel",
		"InspectorPanel",
		"LineagePanel",
		"NeuralLabLauncherSummary",
		"MetricsSparkline",
	]:
		var control: Control = p_hud.find_child(node_name, true, false) as Control
		check(
			control != null and control.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"main HUD control " + node_name + " does not swallow mouse input at " + str(p_size)
		)
	for node_name: String in [
		"TopBar",
		"LeftPanel",
		"RightPanel",
		"MetricsPanel",
	]:
		var control: Control = p_hud.find_child(node_name, true, false) as Control
		check(
			control != null and control.mouse_filter == Control.MOUSE_FILTER_STOP,
			"opaque HUD control " + node_name + " blocks world clicks at " + str(p_size)
		)

func check_hud_panel_spacing(p_hud: HUDScript, p_size: Vector2i) -> void:
	var left_panel: Control = p_hud.find_child("LeftPanel", true, false) as Control
	var right_panel: Control = p_hud.find_child("RightPanel", true, false) as Control
	var metrics_panel: Control = p_hud.find_child("MetricsPanel", true, false) as Control
	check(
		left_panel != null and metrics_panel != null
			and left_panel.get_global_rect().end.x <= metrics_panel.get_global_rect().position.x,
		"left panel clears metrics card at " + str(p_size)
	)
	check(
		right_panel != null and metrics_panel != null
			and metrics_panel.get_global_rect().end.x <= right_panel.get_global_rect().position.x,
		"metrics card clears right panel at " + str(p_size)
	)
	check(
		metrics_panel != null
			and metrics_panel.size.x >= 600.0
			and metrics_panel.size.x <= 840.0,
		"metrics card uses the intended responsive width at " + str(p_size)
	)
	check(
		right_panel != null and right_panel.size.y <= 270.0,
		"Neural Lab launcher panel stays compact at " + str(p_size)
	)

func check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
	else:
		_failures += 1
		push_error("FAIL: " + p_label)
