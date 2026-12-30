extends SceneTree

const DEFAULT_ZOOM: float = 76.0
const MAX_ZOOM_SETTLE_FRAMES: int = 1200
const MAX_ZOOM_SETTLE_USEC: int = 5_000_000
const ZOOM_SETTLE_TOLERANCE: float = 0.02

var _main: Node3D = null
var _camera_rig: Node = null
var _last_usec: int = 0
var _frame_index: int = 0
var _samples: Array[float] = []
var _population: int = 1000
var _warmup_frames: int = 60
var _sample_frames: int = 300
var _budget_ms: float = 16.67
var _gate: bool = false
var _finished: bool = false
var _hide_hud: bool = false
var _hud_visible: bool = true
var _hud_visibility_available: bool = false
var _requested_zoom: float = DEFAULT_ZOOM
var _zoom_explicit: bool = false
var _configured_zoom: float = 0.0
var _actual_zoom: float = 0.0
var _zoom_available: bool = false
var _zoom_applied: bool = false
var _zoom_settled: bool = false
var _zoom_settle_frames: int = 0
var _render_profile_available: bool = false
var _render_profile_valid: bool = false
var _render_profile_error: String = "unavailable"
var _render_profile_flat: Dictionary = {}
var _render_profile_expected_population: int = 0
var _render_backend_available: bool = false


func _initialize() -> void:
	if not _parse_arguments():
		quit(2)
		return

	print(
		(
			"EVOWORLD_FRAME_PROFILE population=%d warmup=%d samples=%d budget_ms=%.2f "
			+ "zoom_mode=%s zoom_requested=%.3f hide_hud=%s "
			+ "runs=1 repeat_policy=external_three_run_powershell"
		)
		% [
			_population,
			_warmup_frames,
			_sample_frames,
			_budget_ms,
			"explicit" if _zoom_explicit else "default",
			_requested_zoom,
			str(_hide_hud).to_lower(),
		]
	)

	var packed: PackedScene = load("res://main.tscn") as PackedScene
	if packed == null:
		_fail_setup("main_scene_unavailable")
		return

	_main = packed.instantiate() as Node3D
	if _main == null:
		_fail_setup("main_scene_is_not_node3d")
		return

	root.add_child(_main)
	await process_frame
	await process_frame

	_main.call(
		"start_world",
		4242,
		_population,
		48,
		48,
		"temperate"
	)
	var start_snapshot: Dictionary = _main.call("get_population_snapshot") as Dictionary
	var applied_population: int = int(start_snapshot.get("population", -1))
	if applied_population != _population:
		_fail_setup(
			"requested_population_not_applied expected=%d actual=%d"
			% [_population, applied_population]
		)
		return

	var hud: Node = _main.get("hud") as Node
	if hud != null:
		hud.call("close_world_setup")
		hud.visible = not _hide_hud
		_hud_visible = hud.visible
		_hud_visibility_available = true
	_main.set_process_input(false)
	_main.set_process_unhandled_input(false)

	var zoom_ready: bool = await _configure_profile_zoom()
	if not zoom_ready:
		_fail_setup("requested_zoom_not_applied")
		return
	_print_zoom_profile()

	await process_frame
	await process_frame
	_last_usec = Time.get_ticks_usec()
	_finished = false


func _process(_delta: float) -> bool:
	if _finished or _main == null or _last_usec == 0:
		return false

	var now: int = Time.get_ticks_usec()
	var frame_ms: float = float(now - _last_usec) / 1000.0
	_last_usec = now
	_frame_index += 1

	if _frame_index > _warmup_frames:
		_samples.append(frame_ms)

	if _samples.size() < _sample_frames:
		return false

	_finish_profile()
	return false


func _finish_profile() -> void:
	_finished = true
	_refresh_camera_zoom()
	var snapshot: Dictionary = _main.call("get_population_snapshot") as Dictionary
	var population: int = int(snapshot.get("population", 0))
	_collect_render_profile(population)

	var sorted: Array[float] = _samples.duplicate()
	sorted.sort()
	var average: float = 0.0
	for value: float in sorted:
		average += value
	average /= float(maxi(sorted.size(), 1))
	var p50: float = _percentile(sorted, 0.50)
	var p95: float = _percentile(sorted, 0.95)
	var p99: float = _percentile(sorted, 0.99)
	var maximum: float = sorted[-1] if not sorted.is_empty() else 0.0
	var fps: float = 1000.0 / maxf(average, 0.001)
	var draw_calls: int = int(
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	)
	var primitives: int = int(
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	)
	var objects: int = int(
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	)
	var static_memory: int = int(
		Performance.get_monitor(Performance.MEMORY_STATIC)
	)
	_render_backend_available = (
		DisplayServer.get_name().to_lower() != "headless"
		and draw_calls > 0
		and primitives > 0
	)
	var over_budget: int = 0
	var over_double_budget: int = 0
	for value: float in sorted:
		if value > _budget_ms:
			over_budget += 1
		if value > _budget_ms * 2.0:
			over_double_budget += 1

	var fields: Array[String] = [
		"population=%d" % population,
		"samples=%d" % sorted.size(),
		"avg_ms=%.3f" % average,
		"fps=%.2f" % fps,
		"p50_ms=%.3f" % p50,
		"p95_ms=%.3f" % p95,
		"p99_ms=%.3f" % p99,
		"max_ms=%.3f" % maximum,
		"draw_calls=%d" % draw_calls,
		"primitives=%d" % primitives,
		"objects=%d" % objects,
		"memory_static_bytes=%d" % static_memory,
		"render_backend=%s" % (
			"active" if _render_backend_available else "unavailable"
		),
		"over_budget=%d" % over_budget,
		"over_double_budget=%d" % over_double_budget,
		"zoom_mode=%s" % ("explicit" if _zoom_explicit else "default"),
		"zoom_requested=%.3f" % _requested_zoom,
		"zoom_applied=%s" % _bool_text(_zoom_applied),
		"zoom_settled=%s" % _bool_text(_zoom_settled),
		"zoom_settle_frames=%d" % _zoom_settle_frames,
		"hud_visible=%s" % _bool_text(
			_hud_visible if _hud_visibility_available else not _hide_hud
		),
	]
	_append_zoom_fields(fields)
	_append_render_profile_fields(fields)

	print("FRAME_STATS " + _join_fields(fields))

	var over_frame_budget: bool = p95 > _budget_ms
	var unavailable_render_profile: bool = (
		_gate and not _render_profile_available
	)
	var invalid_render_profile: bool = (
		_render_profile_available and not _render_profile_valid
	)
	var unavailable_render_backend: bool = (
		_gate
		and not _render_backend_available
		and int(_render_profile_flat.get("submitted_instances", 0)) > 0
	)
	var failed: bool = (
		over_frame_budget
		or unavailable_render_profile
		or invalid_render_profile
		or unavailable_render_backend
	)
	var reasons: Array[String] = []
	if over_frame_budget:
		reasons.append("p95_over_budget")
	if unavailable_render_profile:
		reasons.append("render_profile_unavailable")
	if invalid_render_profile:
		reasons.append("render_profile_invalid")
	if unavailable_render_backend:
		reasons.append("render_backend_unavailable")
	var failure_reason: String = (
		_join_strings(reasons, "+") if not reasons.is_empty() else "none"
	)
	print(
		(
			"FRAME_GATE result=%s p95_ms=%.3f budget_ms=%.3f "
			+ "render_profile=%s render_backend=%s reason=%s"
		)
		% [
			"FAIL" if failed else "PASS",
			p95,
			_budget_ms,
			_render_profile_status(),
			"active" if _render_backend_available else "unavailable",
			failure_reason,
		]
	)
	quit(1 if _gate and failed else 0)


func _configure_profile_zoom() -> bool:
	_camera_rig = _main.get("camera_rig") as Node
	if _camera_rig == null:
		if _zoom_explicit:
			_print_setup_error("camera_rig=unavailable")
		return not _zoom_explicit

	if not _camera_rig.has_method("get_camera_state"):
		if _zoom_explicit:
			_print_setup_error("camera_rig_api=get_camera_state_missing")
		return not _zoom_explicit

	if _zoom_explicit:
		if not _camera_rig.has_method("set_camera_size"):
			_print_setup_error("camera_rig_api=set_camera_size_missing")
			return false
		_camera_rig.call("set_camera_size", _requested_zoom)

	_refresh_camera_zoom()
	if not _zoom_explicit:
		_zoom_applied = _zoom_available
		_zoom_settled = _zoom_available
		return true
	if not _zoom_available:
		_print_setup_error("camera_state=unavailable")
		return false

	var min_zoom: float = float(_camera_rig.get("min_orthographic_size"))
	var max_zoom: float = float(_camera_rig.get("max_orthographic_size"))
	if min_zoom <= 0.0 or max_zoom < min_zoom:
		_print_setup_error("camera_zoom_limits=invalid")
		return false
	var expected_zoom: float = clampf(_requested_zoom, min_zoom, max_zoom)
	if not is_equal_approx(_configured_zoom, expected_zoom):
		_print_setup_error(
			"camera_target_mismatch expected=%.3f actual=%.3f"
			% [expected_zoom, _configured_zoom]
		)
		return false

	_zoom_applied = true
	_zoom_settled = false
	_zoom_settle_frames = 0
	var start_usec: int = Time.get_ticks_usec()
	while _zoom_settle_frames < MAX_ZOOM_SETTLE_FRAMES:
		await process_frame
		_zoom_settle_frames += 1
		_refresh_camera_zoom()
		if (
			_zoom_available
			and absf(_actual_zoom - _configured_zoom) <= ZOOM_SETTLE_TOLERANCE
		):
			_zoom_settled = true
			break
		if Time.get_ticks_usec() - start_usec > MAX_ZOOM_SETTLE_USEC:
			break

	if not _zoom_settled:
		_print_setup_error(
			"camera_zoom_unsettled configured=%.3f actual=%.3f frames=%d"
			% [_configured_zoom, _actual_zoom, _zoom_settle_frames]
		)
		return false
	return true


func _refresh_camera_zoom() -> void:
	if _camera_rig == null or not _camera_rig.has_method("get_camera_state"):
		_zoom_available = false
		return

	var state_result: Variant = _camera_rig.call("get_camera_state")
	if typeof(state_result) != TYPE_DICTIONARY:
		_zoom_available = false
		return
	var state: Dictionary = state_result
	if not state.has("zoom") or not state.has("actual_zoom"):
		_zoom_available = false
		return

	_configured_zoom = float(state.get("zoom", 0.0))
	_actual_zoom = float(state.get("actual_zoom", 0.0))
	_zoom_available = (
		is_finite(_configured_zoom)
		and is_finite(_actual_zoom)
		and _configured_zoom > 0.0
		and _actual_zoom > 0.0
	)


func _print_zoom_profile() -> void:
	var fields: Array[String] = [
		"mode=%s" % ("explicit" if _zoom_explicit else "default"),
		"requested=%.3f" % _requested_zoom,
		"applied=%s" % _bool_text(_zoom_applied),
		"settled=%s" % _bool_text(_zoom_settled),
		"settle_frames=%d" % _zoom_settle_frames,
	]
	_append_zoom_fields(fields)
	print("FRAME_PROFILE_ZOOM " + _join_fields(fields))


func _append_zoom_fields(p_fields: Array[String]) -> void:
	if _zoom_available:
		p_fields.append("zoom_configured=%.3f" % _configured_zoom)
		p_fields.append("zoom_actual=%.3f" % _actual_zoom)
	else:
		p_fields.append("zoom_configured=unavailable")
		p_fields.append("zoom_actual=unavailable")


func _collect_render_profile(p_expected_population: int) -> void:
	_render_profile_available = false
	_render_profile_valid = false
	_render_profile_error = "unavailable"
	_render_profile_flat = {}
	_render_profile_expected_population = p_expected_population

	var world: Node = _main.get("world_3d") as Node
	if world == null or not world.has_method("get_render_profile"):
		return

	_render_profile_available = true
	_render_profile_error = "invalid"
	var profile_result: Variant = world.call("get_render_profile")
	if typeof(profile_result) != TYPE_DICTIONARY:
		_render_profile_error = "not_a_dictionary"
		return

	var profile: Dictionary = profile_result
	_flatten_variant(profile, "", _render_profile_flat)
	_validate_render_profile()


func _append_render_profile_fields(p_fields: Array[String]) -> void:
	p_fields.append("render_profile=%s" % _render_profile_status())
	p_fields.append(
		"render_profile_validation=%s"
		% (
			"pass"
			if _render_profile_available and _render_profile_valid
			else (
				"fail"
				if _render_profile_available
				else "not_applicable"
			)
		)
	)
	if _render_profile_available and not _render_profile_valid:
		p_fields.append("render_profile_error=" + _render_profile_error)

	var keys: Array[String] = []
	for raw_key in _render_profile_flat.keys():
		keys.append(str(raw_key))
	keys.sort()
	for key: String in keys:
		p_fields.append(
			"render_%s=%s"
			% [key, _variant_token(_render_profile_flat[key])]
		)


func _validate_render_profile() -> void:
	var primary_total_key: String = _first_metric_key([
		"total_creatures",
	], "total", ["lod"])
	var alias_total_key: String = _first_metric_key([
		"total_count",
	], "total", ["lod"])
	var total_key: String = _first_metric_key([
		"creatures_total",
		"creature_total",
		"total_creatures",
		"creature_count",
		"total_count",
		"total",
	], "total", ["lod"])
	var primary_visible_key: String = _first_metric_key([
		"visible_creatures",
	], "visible", ["lod"])
	var alias_visible_key: String = _first_metric_key([
		"visible_count",
	], "visible", ["lod"])
	var visible_key: String = _first_metric_key([
		"creatures_visible",
		"creature_visible",
		"visible_creatures",
		"visible_count",
		"visible_full_count",
		"full_detail_count",
		"full_detail_creatures",
		"visible",
	], "visible", ["lod"])
	var primary_culled_key: String = _first_metric_key([
		"culled_creatures",
	], "culled", [])
	var alias_culled_key: String = _first_metric_key([
		"culled_count",
	], "culled", [])
	var culled_key: String = _first_metric_key([
		"creatures_culled",
		"creature_culled",
		"culled_creatures",
		"culled_count",
		"culled",
	], "culled", [])

	var missing: Array[String] = []
	for required_pair: Array in [
		[primary_total_key, "total_creatures"],
		[alias_total_key, "total_count"],
		[primary_visible_key, "visible_creatures"],
		[alias_visible_key, "visible_count"],
		[primary_culled_key, "culled_creatures"],
		[alias_culled_key, "culled_count"],
	]:
		if str(required_pair[0]).is_empty():
			missing.append(str(required_pair[1]))
	if visible_key.is_empty():
		missing.append("visible")
	if culled_key.is_empty():
		missing.append("culled")
	var lod_keys: Array[String] = _lod_metric_keys()
	if lod_keys.is_empty():
		missing.append("lod")
	if not _render_profile_flat.has("lod_creatures"):
		missing.append("lod_creatures")
	if not _render_profile_flat.has("lod_count"):
		missing.append("lod_count")
	for level_names: Array in [
		["lod0_count", "lod_0_count"],
		["lod1_count", "lod_1_count"],
		["lod2_count", "lod_2_count"],
	]:
		var has_level: bool = false
		for level_name: String in level_names:
			if _render_profile_flat.has(level_name):
				has_level = true
				break
		if not has_level:
			missing.append(str(level_names[0]))
	if not _render_profile_flat.has("submitted_instances"):
		missing.append("submitted_instances")
	if not missing.is_empty():
		_render_profile_error = "missing_" + _join_strings(missing, "_")
		return

	var total: int = _render_profile_expected_population
	if not total_key.is_empty():
		total = int(_render_profile_flat[total_key])
	var visible: int = int(_render_profile_flat[visible_key])
	var culled: int = int(_render_profile_flat[culled_key])
	var lod: int = 0
	for key: String in lod_keys:
		lod += int(_render_profile_flat[key])
	var lod_creatures: int = int(_render_profile_flat["lod_creatures"])
	var lod_count: int = int(_render_profile_flat["lod_count"])
	var submitted: int = int(_render_profile_flat["submitted_instances"])

	if (
		total < 0
		or visible < 0
		or culled < 0
		or lod < 0
		or lod_creatures < 0
		or lod_count < 0
		or submitted < 0
	):
		_render_profile_error = "negative_count"
		return
	if int(_render_profile_flat[primary_total_key]) != int(
		_render_profile_flat[alias_total_key]
	):
		_render_profile_error = "total_alias_misaligned"
		return
	if int(_render_profile_flat[primary_visible_key]) != int(
		_render_profile_flat[alias_visible_key]
	):
		_render_profile_error = "visible_alias_misaligned"
		return
	if int(_render_profile_flat[primary_culled_key]) != int(
		_render_profile_flat[alias_culled_key]
	):
		_render_profile_error = "culled_alias_misaligned"
		return
	if (
		visible != lod
		or visible != lod_creatures
		or visible != lod_count
		or visible != submitted
	):
		_render_profile_error = (
			"visible_lod_misaligned_visible_%d_levels_%d_lod_creatures_%d_"
			+ "lod_count_%d_submitted_%d"
		) % [visible, lod, lod_creatures, lod_count, submitted]
		return

	var aggregate_visible_alignment: bool = (
		total == visible + culled
		and lod <= visible
	)
	var disjoint_alignment: bool = total == visible + lod + culled
	var bucket_alignment: bool = (
		lod_keys.size() > 1
		and visible == lod
		and total == visible + culled
	)
	if not (aggregate_visible_alignment or disjoint_alignment or bucket_alignment):
		_render_profile_error = (
			"count_misaligned_total_%d_visible_%d_lod_%d_culled_%d"
			% [total, visible, lod, culled]
		)
		return
	if total != _render_profile_expected_population:
		_render_profile_error = (
			"population_misaligned_expected_%d_actual_%d"
			% [_render_profile_expected_population, total]
		)
		return

	var zoom_key: String = ""
	for candidate: String in [
		"camera_zoom",
		"camera_actual_zoom",
		"actual_zoom",
		"zoom_actual",
		"zoom",
	]:
		if _render_profile_flat.has(candidate):
			zoom_key = candidate
			break
	if (
		not zoom_key.is_empty()
		and _zoom_available
		and absf(
			float(_render_profile_flat[zoom_key]) - _actual_zoom
		) > maxf(0.05, absf(_actual_zoom) * 0.005)
	):
		_render_profile_error = "camera_zoom_misaligned"
		return

	_render_profile_error = "none"
	_render_profile_valid = true


func _first_metric_key(
	p_candidates: Array[String],
	p_token: String,
	p_excluded_tokens: Array[String]
) -> String:
	for candidate: String in p_candidates:
		if _render_profile_flat.has(candidate):
			return candidate

	var keys: Array[String] = []
	for raw_key in _render_profile_flat.keys():
		keys.append(str(raw_key))
	keys.sort()
	for key: String in keys:
		var lower_key: String = key.to_lower()
		if not lower_key.contains(p_token):
			continue
		var excluded: bool = false
		for excluded_token: String in p_excluded_tokens:
			if lower_key.contains(excluded_token):
				excluded = true
				break
		if excluded:
			continue
		var value: Variant = _render_profile_flat[key]
		if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
			return key
	return ""


func _lod_metric_keys() -> Array[String]:
	var level_keys: Array[String] = []
	for candidate: String in [
		"lod0_count",
		"lod1_count",
		"lod2_count",
		"lod_0_count",
		"lod_1_count",
		"lod_2_count",
	]:
		if _render_profile_flat.has(candidate):
			level_keys.append(candidate)
	if not level_keys.is_empty():
		return level_keys

	for candidate: String in ["lod_count", "lod_creatures"]:
		if _render_profile_flat.has(candidate):
			return [candidate]

	var keys: Array[String] = []
	var all_keys: Array[String] = []
	for raw_key in _render_profile_flat.keys():
		all_keys.append(str(raw_key))
	all_keys.sort()

	for key: String in all_keys:
		var lower_key: String = key.to_lower()
		if not lower_key.contains("lod"):
			continue
		if (
			lower_key.contains("threshold")
			or lower_key.contains("distance")
			or lower_key.contains("zoom")
			or lower_key.contains("camera")
			or lower_key.contains("enabled")
			or lower_key.contains("triangle")
			or lower_key.contains("primitive")
			or lower_key.contains("estimated")
		):
			continue
		var value: Variant = _render_profile_flat[key]
		if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
			continue
		if (
			lower_key.contains("count")
			or lower_key.contains("creature")
			or lower_key == "lod"
			or lower_key.ends_with("_lod")
			or lower_key.begins_with("lod_")
			or lower_key.contains("_lod_")
		):
			keys.append(key)

	var aggregate_keys: Array[String] = []
	var leaf_keys: Array[String] = []
	for key: String in keys:
		var aggregate_key: String = key.to_lower()
		aggregate_key = aggregate_key.trim_prefix("creatures_")
		aggregate_key = aggregate_key.trim_prefix("creature_")
		if aggregate_key in [
			"lod",
			"lod_count",
			"lod_creatures",
			"lod_instances",
			"lod_total",
		] or aggregate_key.ends_with("_lod_count"):
			aggregate_keys.append(key)
		else:
			leaf_keys.append(key)
	return leaf_keys if not leaf_keys.is_empty() else aggregate_keys


func _flatten_variant(
	p_value: Variant,
	p_parent: String,
	p_flat: Dictionary
) -> void:
	match typeof(p_value):
		TYPE_DICTIONARY:
			var dictionary: Dictionary = p_value
			if dictionary.is_empty():
				_store_flat_value(p_flat, p_parent, "{}")
				return
			var keys: Array[String] = []
			for raw_key in dictionary.keys():
				keys.append(str(raw_key))
			keys.sort()
			for raw_key: String in keys:
				var key: String = _stable_metric_key(raw_key)
				var child: String = key if p_parent.is_empty() else p_parent + "_" + key
				_flatten_variant(dictionary[raw_key], child, p_flat)
		TYPE_ARRAY:
			var array: Array = p_value
			if array.is_empty():
				_store_flat_value(p_flat, p_parent, "[]")
				return
			for index in range(array.size()):
				_flatten_variant(
					array[index],
					p_parent + "_" + str(index),
					p_flat
				)
		_:
			_store_flat_value(p_flat, p_parent, p_value)


func _store_flat_value(p_flat: Dictionary, p_key: String, p_value: Variant) -> void:
	var key: String = _stable_metric_key(p_key)
	if not p_flat.has(key):
		p_flat[key] = p_value
		return
	var duplicate_index: int = 2
	while p_flat.has(key + "_" + str(duplicate_index)):
		duplicate_index += 1
	p_flat[key + "_" + str(duplicate_index)] = p_value


func _stable_metric_key(p_key: String) -> String:
	var source: String = p_key.strip_edges().to_snake_case()
	var result: String = ""
	for index in range(source.length()):
		var code: int = source.unicode_at(index)
		var character: String = source.substr(index, 1)
		var is_lowercase: bool = code >= 97 and code <= 122
		var is_digit: bool = code >= 48 and code <= 57
		if is_lowercase or is_digit or character == "_":
			result += character
		else:
			result += "_"
	while result.contains("__"):
		result = result.replace("__", "_")
	return result.trim_prefix("_").trim_suffix("_") if not result.is_empty() else "metric"


func _variant_token(p_value: Variant) -> String:
	match typeof(p_value):
		TYPE_BOOL:
			return _bool_text(bool(p_value))
		TYPE_INT:
			return str(int(p_value))
		TYPE_FLOAT:
			return "%.6f" % float(p_value)
		TYPE_NIL:
			return "null"
		_:
			return _token_text(JSON.stringify(p_value))


func _token_text(p_value: String) -> String:
	var value: String = p_value.strip_edges()
	value = value.replace(" ", "_")
	value = value.replace("\n", "_").replace("\r", "_").replace("\t", "_")
	return value if not value.is_empty() else "empty"


func _render_profile_status() -> String:
	return "available" if _render_profile_available else "unavailable"


func _percentile(p_sorted: Array[float], p_ratio: float) -> float:
	if p_sorted.is_empty():
		return 0.0
	var index: int = clampi(
		ceili(float(p_sorted.size()) * p_ratio) - 1,
		0,
		p_sorted.size() - 1
	)
	return p_sorted[index]


func _parse_arguments() -> bool:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var errors: Array[String] = []
	var index: int = 0
	while index < args.size():
		var argument: String = args[index]
		match argument:
			"--population":
				if index + 1 >= args.size():
					errors.append("population=missing_value")
					index += 1
					continue
				index += 1
				var raw_population: String = args[index]
				if not raw_population.is_valid_int():
					errors.append("population=not_integer:%s" % _token_text(raw_population))
				else:
					var parsed_population: int = raw_population.to_int()
					if parsed_population < 1 or parsed_population > 1000:
						errors.append(
							"population=out_of_range:%d"
							% parsed_population
						)
					else:
						_population = parsed_population
			"--warmup":
				if index + 1 >= args.size():
					errors.append("warmup=missing_value")
					index += 1
					continue
				index += 1
				var raw_warmup: String = args[index]
				if not raw_warmup.is_valid_int():
					errors.append("warmup=not_integer:%s" % _token_text(raw_warmup))
				else:
					_warmup_frames = clampi(raw_warmup.to_int(), 0, 600)
			"--frames":
				if index + 1 >= args.size():
					errors.append("frames=missing_value")
					index += 1
					continue
				index += 1
				var raw_frames: String = args[index]
				if not raw_frames.is_valid_int():
					errors.append("frames=not_integer:%s" % _token_text(raw_frames))
				else:
					_sample_frames = clampi(raw_frames.to_int(), 10, 5000)
			"--budget-ms":
				if index + 1 >= args.size():
					errors.append("budget_ms=missing_value")
					index += 1
					continue
				index += 1
				var raw_budget: String = args[index]
				if not raw_budget.is_valid_float():
					errors.append("budget_ms=not_number:%s" % _token_text(raw_budget))
				else:
					var parsed_budget: float = raw_budget.to_float()
					if not is_finite(parsed_budget):
						errors.append("budget_ms=not_finite")
					else:
						_budget_ms = clampf(parsed_budget, 1.0, 1000.0)
			"--gate":
				_gate = true
			"--hide-hud":
				_hide_hud = true
			"--zoom":
				if index + 1 >= args.size():
					errors.append("zoom=missing_value")
					index += 1
					continue
				index += 1
				var raw_zoom: String = args[index]
				if not raw_zoom.is_valid_float():
					errors.append("zoom=not_number:%s" % _token_text(raw_zoom))
				else:
					var parsed_zoom: float = raw_zoom.to_float()
					if not is_finite(parsed_zoom) or parsed_zoom <= 0.0:
						errors.append("zoom=not_positive_finite:%s" % _token_text(raw_zoom))
					else:
						_requested_zoom = parsed_zoom
						_zoom_explicit = true
			_:
				errors.append("unknown_argument:%s" % _token_text(argument))
		index += 1

	if not errors.is_empty():
		_print_setup_error(_join_strings(errors, ","))
		return false
	return true


func _fail_setup(p_reason: String) -> void:
	_print_setup_error(p_reason)
	_finished = true
	quit(2)


func _print_setup_error(p_reason: String) -> void:
	printerr("EVOWORLD_FRAME_PROFILE_ERROR " + _token_text(p_reason))


func _join_fields(p_fields: Array[String]) -> String:
	return _join_strings(p_fields, " ")


func _join_strings(p_values: Array[String], p_separator: String) -> String:
	var result: String = ""
	for value: String in p_values:
		if not result.is_empty():
			result += p_separator
		result += value
	return result


func _bool_text(p_value: bool) -> String:
	return "true" if p_value else "false"
