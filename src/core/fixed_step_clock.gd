class_name FixedStepClock
extends RefCounted

var step_size: float = 0.1
var accumulator: float = 0.0
var time_scale: float = 1.0
var running: bool = true
var max_steps_per_frame: int = 120

func set_running(p_running: bool) -> void:
	running = p_running

func set_time_scale(p_time_scale: float) -> void:
	time_scale = clampf(p_time_scale, 0.25, 4.0)
	accumulator = 0.0

func advance(real_delta: float) -> int:
	if not running:
		return 0

	accumulator += maxf(real_delta, 0.0) * time_scale
	var steps: int = 0

	while accumulator >= step_size and steps < max_steps_per_frame:
		accumulator -= step_size
		steps += 1

	if steps >= max_steps_per_frame:
		accumulator = 0.0

	return steps
