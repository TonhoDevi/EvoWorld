extends SceneTree

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	print("EvoWorld integration test runner")
	_run_suite("Project static check", "res://tools/check_project.gd", [])
	_run_suite("Shader compile check", "res://tools/check_shaders.gd", [])
	_run_suite("World and creature foundation", "res://tests/test_world_creature_foundation.gd", [])
	_run_suite("Microbatch determinism", "res://tests/test_microbatch_determinism.gd", [])
	_run_suite("Save round-trip", "res://tests/save_roundtrip_test.gd", [])
	_run_suite("Save migration", "res://tools/save_migration_test.gd", [])
	_run_suite("Behavior kernel", "res://tests/behavior/test_behavior_kernel.gd", [])
	_run_suite("Behavior integration", "res://tests/behavior/test_behavior_integration.gd", [])
	_run_suite("Creature presentation", "res://tests/behavior/test_creature_presentation.gd", [])
	_run_suite("Eight-creature observation scenario", "res://tests/behavior/test_observation_scenario.gd", [])
	_run_suite("Life form ecology", "res://tests/behavior/test_life_form_ecology.gd", [])
	_run_suite("Game contract", "res://tests/gameplay/test_game_contract.gd", [])
	_run_suite("Memory contract", "res://tests/memory/run_memory_tests.gd", [])
	_run_suite("Territory contract", "res://tests/territory/test_territory_contract.gd", [])
	_run_suite("Phenotype genetics", "res://tests/evolution/test_phenotype_genetics.gd", [])
	_run_suite("Swimming genetics", "res://tests/evolution/test_swimming_capacity.gd", [])
	_run_suite("Ancestry and body", "res://tests/evolution/test_ancestry_body.gd", [])
	_run_suite("Lineages and cohorts", "res://tests/evolution/test_lineages.gd", [])
	_run_suite("God Mode commands", "res://tests/godmode/test_god_mode_commands.gd", [])
	_run_suite("Phenotype rendering", "res://tests/rendering/test_creature_phenotype_rendering.gd", [])
	_run_suite("Creature LOD rendering", "res://tests/rendering/test_creature_lod_rendering.gd", [])
	_run_suite("Creature motion rendering", "res://tests/rendering/test_creature_motion_rendering.gd", [])
	_run_suite("Articulated creature rig", "res://tests/rendering/test_creature_rig_rendering.gd", [])
	_run_suite("Frame profile compatibility", "res://tests/performance/test_frame_profile_compat.gd", [])
	_run_suite("3D foundation", "res://tests/test_3d_foundation.gd", [])
	_run_suite("Camera 3D foundation", "res://src/3d/camera_rig_headless_check.gd", [])
	_run_suite("Terrain validation", "res://tools/terrain_validate.gd", [])
	_run_suite("Terrain domain", "res://tests/world/test_terrain_domain.gd", [])
	_run_suite("Biome classifier", "res://tests/world/test_biome_classifier.gd", [])
	_run_suite("Biome integration", "res://tests/world/test_biome_integration.gd", [])
	_run_suite("Navigation contracts", "res://tests/navigation/test_navigation_contracts.gd", [])
	_run_suite("Habitat obstacle contract", "res://tests/navigation/test_habitat_obstacles.gd", [])
	_run_suite("Transactional world editor", "res://tests/world/test_world_edit_session.gd", [])
	_run_suite("Physics-independent core", "res://tests/run_tests.gd", [])
	_run_suite("Environment suite", "res://tests/run_environment_tests.gd", [])
	_run_suite("Neural suite", "res://tests/run_neural_tests.gd", [])
	_run_suite("Physiology suite", "res://tests/run_physiology_tests.gd", [])
	_run_suite("Evolution experiment suite", "res://tests/run_experiment.gd", [])
	_run_suite("UI layout suite", "res://tests/test_ui_layout.gd", [])
	_run_suite("Menu and settings", "res://tests/ui/test_menu.gd", [])
	_run_suite("Evolution view", "res://tests/ui/test_evolution_view.gd", [])
	_run_suite("Audio routing", "res://tests/ui/test_audio.gd", [])
	_run_suite("Discovery playthrough", "res://tests/ui/test_discovery_flow.gd", [])
	_run_suite("Neural Lab suite", "res://tests/ui/neural_lab/test_neural_lab.gd", [])
	_run_suite("Main playability", "res://tests/test_main_playability.gd", [])
	_run_main_scene_smoke()

	if _benchmark_requested():
		if not FileAccess.file_exists("res://tests/performance_baseline.json"):
			_failures += 1
			push_error("FAIL: Performance benchmark requested but baseline is missing")
		else:
			_run_suite(
				"Performance benchmark gate",
				"res://tools/run_performance_benchmark.gd",
				["--gate"]
			)

	print(
		"Integration tests: %d passed, %d failures"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)

func _run_suite(p_label: String, p_script: String, p_extra_args: Array[String]) -> void:
	var project_path: String = ProjectSettings.globalize_path("res://")
	var args: Array[String] = [
		"--headless",
		"--path",
		project_path,
		"--script",
		p_script,
	]
	if not p_extra_args.is_empty():
		args.append("--")
		for extra_arg: String in p_extra_args:
			args.append(extra_arg)

	var output: Array = []
	var exit_code: int = OS.execute(
		OS.get_executable_path(),
		args,
		output,
		true,
		false
	)
	var text: String = _join_output(output)
	var has_runtime_error: bool = _has_runtime_error(text)
	var has_test_failure: bool = _has_test_failure(text)

	if exit_code == 0 and not has_runtime_error and not has_test_failure:
		_passed += 1
		print("PASS: " + p_label)
	else:
		_failures += 1
		push_error(
			"FAIL: %s (exit=%d%s%s)"
			% [
				p_label,
				exit_code,
				", runtime error in stderr" if has_runtime_error else "",
				", test failure marker" if has_test_failure else "",
			]
		)
		if not text.is_empty():
			push_error("FAIL_OUTPUT_BEGIN " + p_label)
			for line in text.split("\n"):
				if not str(line).is_empty():
					printerr(str(line))
			push_error("FAIL_OUTPUT_END " + p_label)

func _run_main_scene_smoke() -> void:
	var project_path: String = ProjectSettings.globalize_path("res://")
	var args: Array[String] = [
		"--headless",
		"--path",
		project_path,
		"--fixed-fps",
		"60",
		"--quit-after",
		"60",
		"res://main.tscn",
	]
	var output: Array = []
	var exit_code: int = OS.execute(
		OS.get_executable_path(),
		args,
		output,
		true,
		false
	)
	var text: String = _join_output(output)
	var has_runtime_error: bool = _has_runtime_error(text)
	var marker_ready: bool = (
		text.contains("EvoWorld 3D foundation ready")
		and text.contains("EvoWorld HUD ready")
	)

	if exit_code == 0 and not has_runtime_error and marker_ready:
		_passed += 1
		print("PASS: Main 3D scene smoke")
	else:
		_failures += 1
		push_error(
			"FAIL: Main 3D scene smoke "
			+ "(exit=%d, ready=%s, runtime_error=%s)"
			% [
				exit_code,
				str(marker_ready),
				str(has_runtime_error),
			]
		)
		if not text.is_empty():
			push_error("FAIL_OUTPUT_BEGIN Main 3D scene smoke")
			for line in text.split("\n"):
				if not str(line).is_empty():
					printerr(str(line))
			push_error("FAIL_OUTPUT_END Main 3D scene smoke")

func _benchmark_requested() -> bool:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--benchmark" or arg == "--gate-benchmark":
			return true
	return false

func _join_output(p_output: Array) -> String:
	var result: String = ""
	for item in p_output:
		if not result.is_empty():
			result += "\n"
		result += str(item)
	return result

func _has_runtime_error(p_text: String) -> bool:
	var patterns: Array[String] = [
		"SCRIPT ERROR:",
		"SHADER ERROR:",
		"Parse Error:",
		"ERROR:",
		"Failed to load resource:",
		"Failed loading resource:",
		"No loader found for resource:",
		"Identifier \"",
	]
	for pattern: String in patterns:
		if p_text.contains(pattern):
			return true
	return false

func _has_test_failure(p_text: String) -> bool:
	if p_text.contains("FAIL:"):
		return true
	if p_text.contains("FAILURE"):
		return true
	if p_text.contains("result=FAIL"):
		return true
	if p_text.contains("SAVE_ROUNDTRIP FAIL"):
		return true

	var equals_failure_count: RegEx = RegEx.new()
	equals_failure_count.compile("failures=(?:[1-9][0-9]*)")
	if equals_failure_count.search(p_text) != null:
		return true
	return false
