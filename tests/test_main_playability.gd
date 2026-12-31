extends SceneTree

const SimulationCoreScript = preload("res://src/core/simulation_core.gd")

var _passed: int = 0
var _failures: int = 0
var _main: Node3D = null

func _initialize() -> void:
	await _run()

func _run() -> void:
	await process_frame
	var packed: PackedScene = load("res://main.tscn") as PackedScene
	_main = packed.instantiate() as Node3D
	root.add_child(_main)
	await process_frame
	await process_frame

	_check(_main != null, "main scene instantiates")
	_check(_main.has_method("start_world"), "main exposes start_world")
	_check(_main.get("hud") != null, "main creates HUD")
	_check(_main.get("camera_rig") != null, "main creates 3D camera")
	_check(_main.get("world_3d") != null, "main creates 3D world")

	_main.call("start_world", 4242, 60, 48, 48, "temperate")
	await process_frame
	var chart := _main.find_child("MetricsSparkline", true, false)
	var history: PackedFloat32Array = chart.get("population_history")
	_check(history.has(60.0) and not history.has(45.0), "new island starts its own population history")
	_main.get("hud").call("show_world_setup")
	await process_frame
	_check(not bool(_main.get("core").is_running()), "opening world setup pauses simulation")
	_main.get("hud").call("close_world_setup")
	await process_frame
	_check(bool(_main.get("core").is_running()), "closing world setup restores simulation")

	var core: Variant = _main.get("core")
	var before: int = int(core.step_count)
	core.advance_microsteps(SimulationCoreScript.CREATURE_BATCH_COUNT)
	_check(int(core.step_count) == before + 1, "six microsteps complete one simulation step")
	_main.call("_begin_world_edit")
	_check(
		not bool(core.is_running())
		and not bool(_main.get("world_3d").call("are_creatures_visible")),
		"world edit freezes simulation and hides creature bodies"
	)
	_main.call("_cancel_world_edit")
	_check(
		bool(core.is_running())
		and bool(_main.get("world_3d").call("are_creatures_visible")),
		"cancelled world edit restores the game clock and creature view"
	)

	var selected: Variant = core.creatures.creatures[0]
	_main.set("selected_creature_id", int(selected.id))
	_check(
		bool(_main.call("open_neural_lab_for_selected")),
		"selected creature opens the Neural Lab"
	)
	await process_frame
	_check(
		_main.get("hud").call("is_neural_lab_open"),
		"Neural Lab becomes the active modal"
	)
	_check(
		not bool(core.is_running()),
		"opening Neural Lab pauses the simulation"
	)
	var lab = _main.get("hud").find_child(
		"NeuralLab",
		true,
		false
	)
	var lab_snapshot: Dictionary = (
		lab.call("get_snapshot") if lab != null else {}
	)
	_check(
		not (lab_snapshot.get("decision", {}) as Dictionary)[
			"top_scores"
		].is_empty(),
		"live Neural Lab snapshot contains Utility AI scores"
	)
	_check(
		bool(
			(
				(lab_snapshot.get("evolution", {}) as Dictionary)[
					"swim_capacity"
				] as Dictionary
			).get("observation_available", false)
		),
		"live Neural Lab snapshot exposes inherited swimming capacity"
	)
	var lab_step: int = int(core.step_count)
	_main.call("close_neural_lab")
	await process_frame
	_check(
		bool(core.is_running()) and int(core.step_count) == lab_step,
		"closing Neural Lab restores the previous running state"
	)
	core.set_running(false)
	_check(
		bool(_main.call("open_neural_lab_for_selected")),
		"Neural Lab also opens from a paused game"
	)
	_main.call("close_neural_lab")
	await process_frame
	_check(
		not bool(core.is_running()),
		"closing Neural Lab preserves an originally paused game"
	)

	print("Main playability: %d passed, %d failures" % [_passed, _failures])
	_main.queue_free()
	await process_frame
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		print("PASS: " + p_label)
	else:
		_failures += 1
		push_error("FAIL: " + p_label)
