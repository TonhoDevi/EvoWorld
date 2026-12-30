extends SceneTree

var _main: Node3D = null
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

func _initialize() -> void:
	_parse_arguments()
	print(
		"EVOWORLD_FRAME_PROFILE population=%d warmup=%d samples=%d budget_ms=%.2f"
		% [_population, _warmup_frames, _sample_frames, _budget_ms]
	)

	var packed: PackedScene = load("res://main.tscn") as PackedScene
	_main = packed.instantiate() as Node3D
	if _main == null:
		push_error("FAIL: main scene is not a Node3D")
		quit(2)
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
	var hud: Node = _main.get("hud") as Node
	if hud != null:
		hud.call("close_world_setup")
		hud.visible = not _hide_hud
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
	var snapshot: Dictionary = _main.call("get_population_snapshot") as Dictionary
	var population: int = int(snapshot.get("population", 0))
	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var primitives: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var objects: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	var static_memory: int = int(Performance.get_monitor(Performance.MEMORY_STATIC))
	var over_budget: int = 0
	var over_double_budget: int = 0
	for value: float in sorted:
		if value > _budget_ms:
			over_budget += 1
		if value > _budget_ms * 2.0:
			over_double_budget += 1

	print(
		(
			"FRAME_STATS population=%d samples=%d avg_ms=%.3f fps=%.2f "
			+ "p50_ms=%.3f p95_ms=%.3f p99_ms=%.3f max_ms=%.3f "
			+ "draw_calls=%d primitives=%d objects=%d memory_static_bytes=%d "
			+ "over_budget=%d over_double_budget=%d"
		)
		% [
			population,
			sorted.size(),
			average,
			fps,
			p50,
			p95,
			p99,
			maximum,
			draw_calls,
			primitives,
			objects,
			static_memory,
			over_budget,
			over_double_budget,
		]
	)

	var failed: bool = p95 > _budget_ms
	print(
		"FRAME_GATE result=%s p95_ms=%.3f budget_ms=%.3f"
		% ["FAIL" if failed else "PASS", p95, _budget_ms]
	)
	quit(1 if _gate and failed else 0)

func _percentile(p_sorted: Array[float], p_ratio: float) -> float:
	if p_sorted.is_empty():
		return 0.0
	var index: int = clampi(
		ceili(float(p_sorted.size()) * p_ratio) - 1,
		0,
		p_sorted.size() - 1
	)
	return p_sorted[index]

func _parse_arguments() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i in range(args.size()):
		match args[i]:
			"--population":
				if i + 1 < args.size():
					_population = clampi(args[i + 1].to_int(), 1, 1000)
			"--warmup":
				if i + 1 < args.size():
					_warmup_frames = clampi(args[i + 1].to_int(), 0, 600)
			"--frames":
				if i + 1 < args.size():
					_sample_frames = clampi(args[i + 1].to_int(), 10, 5000)
			"--budget-ms":
				if i + 1 < args.size():
					_budget_ms = clampf(args[i + 1].to_float(), 1.0, 1000.0)
			"--gate":
				_gate = true
			"--hide-hud":
				_hide_hud = true
