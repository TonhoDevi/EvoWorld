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
