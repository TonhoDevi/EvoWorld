extends SceneTree

const SimulationCoreScript = preload("res://src/core/simulation_core.gd")
const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const GenomeScript = preload("res://src/evolution/genome.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")
const LifeFormScript = preload("res://src/creatures/life_form.gd")
const InstinctProfileScript = preload("res://src/creatures/behavior/instincts/instinct_profile.gd")
const InstinctCatalogScript = preload("res://src/creatures/behavior/instincts/instinct_catalog.gd")
const LifeFormScenarioScript = preload("res://tests/behavior/life_form_scenario.gd")
const SaveStateScript = preload("res://src/save/save_state.gd")

const FORMS: Array[int] = [
	LifeFormScript.Kind.MAMMAL,
	LifeFormScript.Kind.REPTILE,
	LifeFormScript.Kind.BIRD,
]
const SEEDS: Array[int] = [4242, 777, 90210]

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	_test_coefficient_ranges_and_trade_offs()
	_test_critical_need_interrupts_for_every_form()
	_test_core_and_save_sync_life_form()
	var results: Dictionary = _run_scenarios()
	_test_scenarios_survive(results)
	_test_no_form_dominates(results)
	_test_form_changes_result_and_is_deterministic(results)
	print("Life form ecology: %d passed, %d failures" % [_passed, _failures])
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		print("PASS: " + p_label)
		return
	_failures += 1
	push_error("FAIL: " + p_label)

func _form_name(p_kind: int) -> String:
	return LifeFormScript.key(p_kind)

# (d) Coeficientes em faixas seguras e todo ganho acompanhado de custo.
func _test_coefficient_ranges_and_trade_offs() -> void:
	var neutral: InstinctProfileScript = InstinctCatalogScript.neutral()
	var neutral_is_one: bool = true
	for name: String in InstinctProfileScript.coefficient_names():
		neutral_is_one = neutral_is_one and is_equal_approx(neutral.get_coefficient(name), 1.0)
	_check(neutral_is_one, "neutral profile keeps every coefficient at 1.0")
	_check(
		is_equal_approx(neutral.thermal_stress(5.0), (12.0 - 5.0) / 12.0)
		and is_equal_approx(neutral.thermal_stress(40.0), (40.0 - 34.0) / 12.0)
		and neutral.thermal_stress(22.0) == 0.0,
		"neutral thermal stress reproduces the 12-34 C comfort band"
	)
	for kind: int in FORMS:
		var profile: InstinctProfileScript = InstinctCatalogScript.for_kind(kind)
		var in_range: bool = profile.kind == kind
		for name: String in InstinctProfileScript.coefficient_names():
			var value: float = profile.get_coefficient(name)
			if value < InstinctProfileScript.MIN_COEFFICIENT or value > InstinctProfileScript.MAX_COEFFICIENT:
				in_range = false
				push_error("coefficient %s of %s is %f" % [name, _form_name(kind), value])
		_check(in_range, "%s coefficients stay inside [0.5, 1.6]" % _form_name(kind))
		var trade_offs: Dictionary = InstinctCatalogScript.trade_offs(kind)
		_check(
			not (trade_offs["gains"] as Array).is_empty()
			and not (trade_offs["costs"] as Array).is_empty(),
			"%s pays a cost for every gain" % _form_name(kind)
		)
		_check(
			InstinctCatalogScript.describe(kind).size()
			== (trade_offs["gains"] as Array).size() + (trade_offs["costs"] as Array).size(),
			"%s describe lists gains and costs" % _form_name(kind)
		)
	var mammal: InstinctProfileScript = InstinctCatalogScript.for_kind(LifeFormScript.Kind.MAMMAL)
	var reptile: InstinctProfileScript = InstinctCatalogScript.for_kind(LifeFormScript.Kind.REPTILE)
	var bird: InstinctProfileScript = InstinctCatalogScript.for_kind(LifeFormScript.Kind.BIRD)
	_check(
		mammal.familiarity_pull > 1.0 and mammal.sociability > 1.0
		and mammal.basal_metabolism > 1.0 and mammal.fatigue_rate > 1.0,
		"mammal trades higher bond for basal cost and rest need"
	)
	_check(
		reptile.basal_metabolism < 1.0 and reptile.heat_limit_scale > 1.0
		and reptile.cold_limit_scale > 1.0 and reptile.rest_recovery < 1.0,
		"reptile trades efficiency and heat tolerance for cold and slow recovery"
	)
	_check(
		bird.perception_range > 1.0 and bird.exploration_pace > 1.0
		and bird.basal_metabolism > 1.0 and bird.water_consumption > 1.0
		and bird.shelter_seeking > 1.0,
		"bird trades perception and exploration for energy, water and shelter cost"
	)
	_check(
		InstinctCatalogScript.for_kind("unknown") == mammal,
		"unknown life form falls back to the default profile"
	)

# (a) A necessidade crítica continua dominando metas menos importantes.
func _test_critical_need_interrupts_for_every_form() -> void:
	for kind: int in FORMS:
		var label: String = _form_name(kind)
		var world: WorldGridScript = _plain_world(5000 + kind)
		world.set_water_at(22, 16, 100.0)
		world.add_food_at(16, 22, 5.0)
		var system: CreatureSystemScript = CreatureSystemScript.new(5000 + kind, 0, 20)
		system.set_life_form(kind)
		var creature: CreatureStateScript = _spawn_creature(system, Vector2(16.5, 16.5))
		creature.hunger = 55.0
		system.step(world, 0.1)
		system.step(world, 0.1)
		_check(
			creature.current_goal == BehaviorTypesScript.GoalId.SEEK_FOOD,
			"%s follows moderate hunger when nothing is critical" % label
		)
		creature.thirst = 97.0
		system.step(world, 0.1)
		_check(
			creature.current_goal == BehaviorTypesScript.GoalId.SEEK_WATER,
			"%s critical thirst interrupts the food search" % label
		)

		var other_world: WorldGridScript = _plain_world(6000 + kind)
		other_world.set_water_at(22, 16, 100.0)
		other_world.add_food_at(16, 22, 5.0)
		var other_system: CreatureSystemScript = CreatureSystemScript.new(6000 + kind, 0, 20)
		other_system.set_life_form(kind)
		var other: CreatureStateScript = _spawn_creature(other_system, Vector2(16.5, 16.5))
		other.thirst = 55.0
		other_system.step(other_world, 0.1)
		other_system.step(other_world, 0.1)
		_check(
			other.current_goal == BehaviorTypesScript.GoalId.SEEK_WATER,
			"%s follows moderate thirst when nothing is critical" % label
		)
		other.hunger = 97.0
		other_system.step(other_world, 0.1)
		_check(
			other.current_goal == BehaviorTypesScript.GoalId.SEEK_FOOD,
			"%s critical hunger interrupts the water search" % label
		)

# A Forma de vida do núcleo, ao mudar ou carregar um save, chega ao CreatureSystem.
func _test_core_and_save_sync_life_form() -> void:
	var core: SimulationCoreScript = SimulationCoreScript.new(
		31, 32, 32, 4, 20, "temperate", 180.0, LifeFormScript.Kind.REPTILE
	)
	_check(
		core.creatures.ecology == InstinctCatalogScript.for_kind(LifeFormScript.Kind.REPTILE),
		"new core starts with its life form profile"
	)
	core.life_form = LifeFormScript.Kind.BIRD
	_check(
		core.creatures.ecology.kind == LifeFormScript.Kind.BIRD
		and is_equal_approx(core.creatures.get("_sensor_system").perception_scale, 1.3),
		"changing core.life_form propagates to creatures and sensors"
	)
	var save: SaveStateScript = SaveStateScript.new()
	var data: Dictionary = save.capture(core)
	var restored: SimulationCoreScript = save.create_core(data)
	_check(
		restored != null and restored.creatures.ecology.kind == LifeFormScript.Kind.BIRD,
		"loading a save recreates the saved life form ecology"
	)
	var target: SimulationCoreScript = SimulationCoreScript.new(
		31, 32, 32, 4, 20, "temperate", 180.0, LifeFormScript.Kind.MAMMAL
	)
	_check(save.apply_state(target, data), "apply_state accepts the saved core")
	_check(
		target.life_form == LifeFormScript.Kind.BIRD
		and target.creatures.ecology.kind == LifeFormScript.Kind.BIRD,
		"applying a save over a core keeps life form and ecology in sync"
	)

# (b) Oito criaturas, três formas, várias seeds.
func _run_scenarios() -> Dictionary:
	var results: Dictionary = {}
	for kind: int in FORMS:
		results[kind] = []
		for seed_value: int in SEEDS:
			(results[kind] as Array).append(LifeFormScenarioScript.run(kind, seed_value))
	return results

func _test_scenarios_survive(p_results: Dictionary) -> void:
	for kind: int in FORMS:
		var hashes_line: String = "hash %s" % _form_name(kind)
		for run: Dictionary in p_results[kind]:
			hashes_line += " %d" % int(run["hash"])
		print(hashes_line)
		var placed: bool = true
		var survived: bool = true
		for run: Dictionary in p_results[kind]:
			placed = placed and bool(run["ok"])
			survived = survived and float(run["survivors"]) > 0.0 and int(run["population"]) > 0
		_check(placed, "%s eight-creature scenario is placed in every seed" % _form_name(kind))
		_check(survived, "%s does not go extinct in %d steps" % [_form_name(kind), LifeFormScenarioScript.MACRO_STEPS])

func _test_no_form_dominates(p_results: Dictionary) -> void:
	var means: Dictionary = {}
	for kind: int in FORMS:
		means[kind] = {}
		for measure: Array in LifeFormScenarioScript.MEASURES:
			means[kind][measure[0]] = LifeFormScenarioScript.aggregate(p_results[kind], str(measure[0]))
	print("")
	print("Tabela ecologica: media de %d seeds, %d passos macro, %d fundadores" % [SEEDS.size(), LifeFormScenarioScript.MACRO_STEPS, LifeFormScenarioScript.FOUNDER_COUNT])
	var header: String = "%-26s" % "medida"
	for kind: int in FORMS:
		header += "%12s" % _form_name(kind)
	print(header)
	for measure: Array in LifeFormScenarioScript.MEASURES:
		var row: String = "%-26s" % ("%s (%s)" % [measure[1], "+" if bool(measure[2]) else "-"])
		for kind: int in FORMS:
			row += "%12.2f" % float(means[kind][measure[0]])
		print(row)
	print("")
	for kind: int in FORMS:
		var best_in_all: bool = true
		var worst_in_all: bool = true
		for measure: Array in LifeFormScenarioScript.MEASURES:
			var sign: float = 1.0 if bool(measure[2]) else -1.0
			var mine: float = sign * float(means[kind][measure[0]])
			for other: int in FORMS:
				if other == kind:
					continue
				var theirs: float = sign * float(means[other][measure[0]])
				if mine < theirs - 0.000001:
					best_in_all = false
				if mine > theirs + 0.000001:
					worst_in_all = false
		_check(not best_in_all, "%s is not the best form in every measure" % _form_name(kind))
		_check(not worst_in_all, "%s is not the worst form in every measure" % _form_name(kind))

# (c) A forma altera o resultado; a mesma forma e seed repete o hash.
func _test_form_changes_result_and_is_deterministic(p_results: Dictionary) -> void:
	var seed_value: int = SEEDS[0]
	for kind: int in FORMS:
		var repeated: Dictionary = LifeFormScenarioScript.run(kind, seed_value)
		_check(
			int(repeated["hash"]) == int((p_results[kind] as Array)[0]["hash"]),
			"%s repeats the same state hash for seed %d" % [_form_name(kind), seed_value]
		)
	var hashes: Dictionary = {}
	for kind: int in FORMS:
		hashes[int((p_results[kind] as Array)[0]["hash"])] = true
	_check(hashes.size() == FORMS.size(), "each life form produces a different state for the same seed")

func _plain_world(p_seed: int) -> WorldGridScript:
	var world: WorldGridScript = WorldGridScript.new(32, 32, p_seed, "temperate")
	world.terrain.fill(WorldGridScript.TerrainType.GRASS)
	world.water.fill(0.0)
	world.food.fill(0.0)
	world.capacity.fill(10.0)
	for y in range(world.height):
		for x in range(world.width):
			if (
				x < world.ocean_margin
				or x >= world.width - world.ocean_margin
				or y < world.ocean_margin
				or y >= world.height - world.ocean_margin
			):
				world.terrain[world.index_at(x, y)] = WorldGridScript.TerrainType.OCEAN
	world.resource_revision += 1
	world.recompute_biome_fields()
	world.habitat_layout.clear_blocks()
	return world

func _spawn_creature(p_system: CreatureSystemScript, p_position: Vector2) -> CreatureStateScript:
	var genome: GenomeScript = GenomeScript.new(null, false)
	genome.sex = 0.0
	genome.speed = 1.0
	genome.metabolism = 1.0
	genome.perception = 1.0
	genome.lifespan = 90.0
	genome.rest_efficiency = 1.0
	genome.disease_resistance = 1.0
	var creature: CreatureStateScript = p_system.spawn_creature(p_position, 0, genome)
	creature.energy = 90.0
	creature.thirst = 0.0
	creature.hunger = 0.0
	creature.tiredness = 0.0
	creature.age = 5.0
	creature.mood = 0.90
	creature.anxiety = 0.05
	creature.body_temperature = 22.0
	creature.reproduction_cooldown = 0.0
	creature.disease_remaining = 0.0
	creature.immunity_remaining = 0.0
	creature.health = 1.0
	return creature
