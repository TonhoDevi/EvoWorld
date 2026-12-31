extends SceneTree

var _passed: int = 0
var _failures: int = 0


func _initialize() -> void:
	_test_default_profile()
	_test_explicit_zoom_profile()
	_test_zoom_clamping()
	_test_invalid_measurement_arguments()
	_test_headless_gate_reports_unavailable_renderer()
	print(
		"Performance profile compatibility: %d passed, %d failed"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)


func _test_default_profile() -> void:
	var result: Dictionary = _run_profile([])
	_check(
		int(result.get("exit_code", -1)) == 0,
		"default profile exits successfully"
	)
	var output: String = str(result.get("output", ""))
	_check(
		output.contains("EVOWORLD_FRAME_PROFILE population=1000"),
		"default profile emits its start marker"
	)
	_check(
		output.contains("FRAME_STATS ")
		and output.contains("render_profile=available")
		and output.contains("render_profile_validation=pass"),
		"default profile emits the compatibility report marker"
	)
	_check(
		output.contains("repeat_policy=external_three_run_powershell"),
		"default profile identifies the external repeat workflow"
	)
	_check(
		not _has_runtime_error(output),
		"default profile has no runtime error"
	)


func _test_explicit_zoom_profile() -> void:
	var result: Dictionary = _run_profile([
		"--population", "2",
		"--warmup", "0",
		"--frames", "10",
		"--budget-ms", "1000",
		"--zoom", "28",
		"--hide-hud",
		"--gate",
	])
	var output: String = str(result.get("output", ""))
	# The founder pair now spawns together near the centre, inside the zoomed view.
	_check(
		int(result.get("exit_code", -1)) == 1
		and output.contains("render_submitted_instances=2 ")
		and output.contains("reason=render_backend_unavailable"),
		"visible founder pair requires a real renderer for the gated zoom profile"
	)
	_check(
		output.contains("FRAME_PROFILE_ZOOM ")
		and output.contains("configured=28.000")
		and output.contains("actual=28"),
		"explicit zoom reports configured and actual zoom"
	)
	_check(
		output.contains("zoom_applied=true")
		and output.contains("zoom_settled=true"),
		"explicit zoom is applied and settled"
	)
	_check(
		output.contains("hud_visible=false"),
		"HUD visibility remains independent from zoom"
	)
	_check(
		output.contains("render_visible_creatures=")
		and output.contains("render_culled_creatures=")
		and output.contains("render_lod_0_count=")
		and output.contains("render_lod_1_count=")
		and output.contains("render_lod_2_count=")
		and output.contains("render_submitted_instances=")
		and output.contains("render_profile_validation=pass"),
		"render profile gate exposes validated visibility and LOD metrics"
	)
	_check(
		not _has_runtime_error(output),
		"explicit zoom profile has no runtime error"
	)


func _test_invalid_measurement_arguments() -> void:
	var result: Dictionary = _run_profile([
		"--population", "0",
		"--zoom", "not-a-size",
	])
	var output: String = str(result.get("output", ""))
	_check(
		int(result.get("exit_code", -1)) == 2,
		"invalid measurement arguments exit with setup failure"
	)
	_check(
		output.contains("population=out_of_range:0")
		and output.contains("zoom=not_number:not-a-size"),
		"invalid population and zoom are reported"
	)


func _test_headless_gate_reports_unavailable_renderer() -> void:
	var result: Dictionary = _run_profile([
		"--population", "10",
		"--warmup", "0",
		"--frames", "10",
		"--budget-ms", "1000",
		"--gate",
	])
	var output: String = str(result.get("output", ""))
	_check(
		int(result.get("exit_code", -1)) == 1,
		"headless gated graphics profile fails explicitly"
	)
	_check(
		output.contains("render_backend=unavailable")
		and output.contains("render_backend_unavailable"),
		"headless gate distinguishes CPU work from real render activity"
	)


func _test_zoom_clamping() -> void:
	var result: Dictionary = _run_profile([
		"--population", "1",
		"--warmup", "0",
		"--frames", "10",
		"--budget-ms", "1000",
		"--zoom", "999",
	])
	var output: String = str(result.get("output", ""))
	_check(
		int(result.get("exit_code", -1)) == 0,
		"out-of-range positive zoom is clamped by the rig"
	)
	_check(
		output.contains("zoom_requested=999.000")
		and output.contains("zoom_configured=120.000"),
		"clamped zoom reports requested, configured, and actual values"
	)
	var actual_zoom: RegExMatch = (
		RegEx.create_from_string("zoom_actual=([0-9]+(?:\\.[0-9]+)?)").search(output)
	)
	_check(
		actual_zoom != null
		and absf(actual_zoom.get_string(1).to_float() - 120.0) <= 0.05,
		"clamped actual zoom settles at the rig limit"
	)


func _run_profile(p_user_args: Array[String]) -> Dictionary:
	var project_path: String = ProjectSettings.globalize_path("res://")
	var args: Array[String] = [
		"--headless",
		"--path",
		project_path,
		"--script",
		"res://tools/run_frame_profile.gd",
	]
	if not p_user_args.is_empty():
		args.append("--")
		for argument: String in p_user_args:
			args.append(argument)

	var output: Array = []
	var exit_code: int = OS.execute(
		OS.get_executable_path(),
		args,
		output,
		true,
		false
	)
	return {
		"exit_code": exit_code,
		"output": _join_output(output),
	}


func _join_output(p_output: Array) -> String:
	var result: String = ""
	for item in p_output:
		if not result.is_empty():
			result += "\n"
		result += str(item)
	return result


func _has_runtime_error(p_output: String) -> bool:
	for marker: String in [
		"SCRIPT ERROR:",
		"SHADER ERROR:",
		"Parse Error:",
		"Failed to load resource:",
		"Failed loading resource:",
		"No loader found for resource:",
	]:
		if p_output.contains(marker):
			return true
	return false


func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		print("PASS: " + p_label)
	else:
		_failures += 1
		push_error("FAIL: " + p_label)
