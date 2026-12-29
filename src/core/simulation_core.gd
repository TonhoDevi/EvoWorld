class_name SimulationCore
extends RefCounted

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const FixedStepClockScript = preload("res://src/core/fixed_step_clock.gd")
const SimulationMetricsScript = preload("res://src/metrics/simulation_metrics.gd")
const DayCycleScript = preload("res://src/environment/day_cycle.gd")

var seed: int = 42
var world: WorldGridScript = null
var creatures: CreatureSystemScript = null
var clock: FixedStepClockScript = null
var metrics: SimulationMetricsScript = null
var day_cycle: DayCycleScript = null
var step_count: int = 0

func _init(
	p_seed: int = 42,
	p_width: int = 48,
	p_height: int = 48,
	p_initial_population: int = 45,
	p_max_population: int = 180,
	p_preset: String = "temperate",
	p_day_duration: float = 180.0
) -> void:
	seed = p_seed
	world = WorldGridScript.new(p_width, p_height, p_seed, p_preset)
	creatures = CreatureSystemScript.new(p_seed, p_initial_population, p_max_population)
	creatures.spawn_initial_population(world, p_initial_population)
	clock = FixedStepClockScript.new()
	metrics = SimulationMetricsScript.new()
	day_cycle = DayCycleScript.new(p_seed, p_day_duration)

func advance(real_delta: float) -> int:
	var steps: int = clock.advance(real_delta)
	for i in range(steps):
		day_cycle.step(clock.step_size)
		world.rainfall = day_cycle.get_rainfall()
		world.ambient_temperature = day_cycle.get_temperature()
		world.step(clock.step_size)
		creatures.step(world, clock.step_size)
		step_count += 1
		if step_count % 10 == 0:
			metrics.record(step_count, get_population_snapshot())
	return steps

func set_running(p_running: bool) -> void:
	clock.set_running(p_running)

func set_time_scale(p_time_scale: float) -> void:
	clock.set_time_scale(p_time_scale)

func is_running() -> bool:
	return clock.running

func get_time_scale() -> float:
	return clock.time_scale

func get_population_snapshot() -> Dictionary:
	return {
		"population": creatures.get_population(),
		"average_energy": creatures.get_average_energy(),
		"average_thirst": creatures.get_average_thirst(),
		"average_hunger": creatures.get_average_hunger(),
		"average_tiredness": creatures.get_average_tiredness(),
		"average_mood": creatures.get_average_mood(),
		"average_anxiety": creatures.get_average_anxiety(),
		"births": creatures.birth_count,
		"deaths": creatures.death_count,
		"food_obtained": creatures.food_obtained_total,
		"step_count": step_count,
		"day_phase": day_cycle.phase,
		"daylight": day_cycle.get_daylight(),
		"temperature": day_cycle.get_temperature(),
		"rainfall": day_cycle.get_rainfall(),
		"weather": day_cycle.weather,
	}
