class_name SimulationCore
extends RefCounted

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const FixedStepClockScript = preload("res://src/core/fixed_step_clock.gd")
const SimulationMetricsScript = preload("res://src/metrics/simulation_metrics.gd")
const DayCycleScript = preload("res://src/environment/day_cycle.gd")
const LifeFormScript = preload("res://src/creatures/life_form.gd")
const MACRO_STEP_SIZE: float = 0.1
const CREATURE_BATCH_COUNT: int = 6

var seed: int = 42
var world: WorldGridScript = null
var creatures: CreatureSystemScript = null
var clock: FixedStepClockScript = null
var metrics: SimulationMetricsScript = null
var day_cycle: DayCycleScript = null
var step_count: int = 0
var creature_batch_index: int = 0
var life_form: int = LifeFormScript.Kind.MAMMAL:
	set(value):
		life_form = LifeFormScript.normalize(value)
		if creatures != null:
			creatures.set_life_form(life_form)

func _init(
	p_seed: int = 42,
	p_width: int = 48,
	p_height: int = 48,
	p_initial_population: int = 45,
	p_max_population: int = 180,
	p_preset: String = "temperate",
	p_day_duration: float = 180.0,
	p_life_form: int = LifeFormScript.Kind.MAMMAL
) -> void:
	seed = p_seed
	life_form = LifeFormScript.normalize(p_life_form)
	world = WorldGridScript.new(p_width, p_height, p_seed, p_preset)
	creatures = CreatureSystemScript.new(p_seed, p_initial_population, p_max_population)
	creatures.set_life_form(life_form)
	creatures.spawn_initial_population(world, p_initial_population)
	clock = FixedStepClockScript.new()
	clock.step_size = MACRO_STEP_SIZE / float(CREATURE_BATCH_COUNT)
	metrics = SimulationMetricsScript.new()
	day_cycle = DayCycleScript.new(p_seed, p_day_duration)

func advance(real_delta: float) -> int:
	var micro_steps: int = clock.advance(real_delta)
	return advance_microsteps(micro_steps)

func advance_microsteps(p_count: int) -> int:
	var completed_macro_steps: int = 0
	for i in range(maxi(p_count, 0)):
		var macro_step_started: bool = creature_batch_index == 0
		if macro_step_started:
			day_cycle.step(MACRO_STEP_SIZE)
			world.rainfall = day_cycle.get_rainfall()
			world.ambient_temperature = day_cycle.get_temperature()
			world.step(MACRO_STEP_SIZE)
		creatures.simulation_step = step_count + 1
		creatures.step_batch(
			world,
			MACRO_STEP_SIZE,
			creature_batch_index,
			CREATURE_BATCH_COUNT
		)
		creature_batch_index += 1
		if creature_batch_index < CREATURE_BATCH_COUNT:
			continue
		creature_batch_index = 0
		completed_macro_steps += 1
		step_count += 1
		creatures.lineages.advance(creatures.creatures, step_count)
		if step_count % 10 == 0:
			metrics.record(step_count, get_population_snapshot())
	return completed_macro_steps

func get_lineage_snapshot() -> Dictionary:
	return creatures.lineages.snapshot(creatures.creatures, world, step_count)

func set_running(p_running: bool) -> void:
	clock.set_running(p_running)

func set_time_scale(p_time_scale: float) -> void:
	clock.set_time_scale(p_time_scale)

func is_running() -> bool:
	return clock.running

func get_time_scale() -> float:
	return clock.time_scale

func get_population_snapshot() -> Dictionary:
	var population: Dictionary = creatures.get_population_averages()
	return {
		"population": int(population.get("population", 0)),
		"average_energy": float(population.get("average_energy", 0.0)),
		"average_thirst": float(population.get("average_thirst", 0.0)),
		"average_hunger": float(population.get("average_hunger", 0.0)),
		"average_tiredness": float(population.get("average_tiredness", 0.0)),
		"average_mood": float(population.get("average_mood", 0.0)),
		"average_anxiety": float(population.get("average_anxiety", 0.0)),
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
