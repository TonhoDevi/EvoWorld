extends SceneTree

const CameraRigScript = preload("res://src/3d/camera_rig.gd")
const WorldBoundariesScript = preload("res://src/core/world_boundaries.gd")

var _failures: int = 0


func _initialize() -> void:
	await _run()


func _run() -> void:
	await process_frame

	var boundaries: WorldBoundariesScript = WorldBoundariesScript.new(96.0, 96.0)
	_check(boundaries.contains_3d(Vector3(48.0, 0.0, 48.0)), "world boundaries contain center")
	var clamped: Vector3 = boundaries.clamp_3d(Vector3(-20.0, 0.0, 120.0), 10.0)
	_check(clamped.x == 10.0 and clamped.z == 86.0, "world boundaries clamp camera focus")

	var rig: CameraRigScript = CameraRigScript.new()
	rig.configure(96.0, 96.0, 28.0, 120.0, 76.0)
	root.add_child(rig)
	await process_frame

	rig.reset_camera()
	var reset_state: Dictionary = rig.get_camera_state()
	var reset_x: float = float(reset_state.get("focus_x", 0.0))
	var reset_z: float = float(reset_state.get("focus_z", 0.0))
	var reset_zoom: float = float(reset_state.get("zoom", 0.0))
	_check(absf(reset_x - 48.0) < 0.001, "camera reset centers on world x")
	_check(absf(reset_z - 48.0) < 0.001, "camera reset centers on world z")
	_check(absf(reset_zoom - 76.0) < 0.001, "camera reset restores default zoom")

	rig.pan_world(Vector2(8.0, -6.0))
	var pan_state: Dictionary = rig.get_camera_state()
	var pan_x: float = float(pan_state.get("focus_x", 0.0))
	var pan_z: float = float(pan_state.get("focus_z", 0.0))
	_check(absf(pan_x - 56.0) < 0.001, "camera pan changes x")
	_check(absf(pan_z - 42.0) < 0.001, "camera pan changes z")

	var zoom_before: float = float(rig.get_camera_state().get("zoom", 0.0))
	rig.zoom_camera(1.10)
	var zoom_after: float = float(rig.get_camera_state().get("zoom", 0.0))
	_check(zoom_after < zoom_before, "camera zoom decreases orthographic size")

	rig.reset_camera()
	var reset_again: Dictionary = rig.get_camera_state()
	_check(absf(float(reset_again.get("focus_x", 0.0)) - 48.0) < 0.001, "camera reset after pan")
	_check(absf(float(reset_again.get("zoom", 0.0)) - 76.0) < 0.001, "camera reset after zoom")

	rig.queue_free()
	await process_frame

	print("Camera rig headless: %d failures" % _failures)
	quit(1 if _failures > 0 else 0)


func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		print("PASS: " + p_label)
	else:
		push_error("FAIL: " + p_label)
		_failures += 1
