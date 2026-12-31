extends SceneTree

const WorldGridScript = preload("res://src/world/world_grid.gd")
const GodCommandScript = preload("res://src/godmode/god_command.gd")
const GodCommandExecutorScript = preload("res://src/godmode/god_command_executor.gd")
const WaterCommandScript = preload("res://src/godmode/water_command.gd")
const FoodCommandScript = preload("res://src/godmode/food_command.gd")
const TerraformCommandScript = preload("res://src/godmode/terraform_command.gd")
const ClimateCommandScript = preload("res://src/godmode/climate_command.gd")
const RelocateCommand = preload("res://src/godmode/relocate_command.gd")
const ResourceCommandScript = preload("res://src/godmode/resource_command.gd")
const DiseaseCommandScript = preload("res://src/godmode/disease_command.gd")
const CureCommandScript = preload("res://src/godmode/cure_command.gd")
const MutationCommandScript = preload("res://src/godmode/mutation_command.gd")
const CatastropheCommandScript = preload("res://src/godmode/catastrophe_command.gd")

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	print("EvoWorld God Mode command tests")
	var tests: Array[String] = [
		"test_water_apply_clamps_and_describes_effect",
		"test_water_remove_describes_effect",
		"test_food_apply_clamps_to_cell_capacity",
		"test_invalid_food_area_is_atomic",
		"test_out_of_bounds_command_is_atomic",
		"test_invalid_intensity_is_atomic",
		"test_non_finite_input_has_safe_audit",
		"test_placeholders_are_typed_and_non_mutating",
		"test_climate_and_relocation",
		"test_invalid_placeholder_is_rejected",
		"test_terraform_raise_lower_and_flatten_apply",
		"test_terraform_default_and_explicit_flatten_targets",
		"test_terraform_mixed_ocean_area_is_atomic",
		"test_terraform_clamps_and_recomputes_locally",
		"test_terraform_audit_and_repeat_are_deterministic",
		"test_terraform_non_finite_target_is_atomic",
		"test_repeated_commands_are_deterministic",
		"test_core_compatible_context_invalidates_sensors",
	]
	for test_name: String in tests:
		var completed: Variant = call(test_name)
		if completed != true:
			_failures += 1
			push_error("FAIL: %s did not complete" % test_name)

	print(
		"God Mode tests: %d assertions passed, %d failures"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)

func test_water_apply_clamps_and_describes_effect() -> bool:
	var world: WorldGridScript = _flat_world()
	var executor: GodCommandExecutorScript = GodCommandExecutorScript.new()
	var command: WaterCommandScript = WaterCommandScript.new(
		11,
		Rect2i(2, 3, 1, 1),
		250.0
	)
	var result: Variant = executor.apply(command, world)

	_expect_true(result.is_applied(), "water command applies")
	_expect_equal(
		float(world.get_water(world.index_at(2, 3))),
		100.0,
		"water amount clamps to domain maximum"
	)
	_expect_true(
		world.is_fresh_water_at_position(Vector2(2.5, 3.5)),
		"water updates terrain"
	)
	_expect_equal(result.effects.size(), 1, "water result has one effect")
	var effect: Dictionary = result.effects[0]
	_expect_equal(effect.get("effect", ""), "water_added", "water effect name")
	_expect_equal(float(effect.get("water_after", -1.0)), 100.0, "water effect describes after")
	_expect_equal(float(effect.get("input_amount", -1.0)), 100.0, "water effect describes clamped input")
	_expect_true(result.events.size() >= 1, "water result describes an event")
	_expect_equal(result.normalizations.size(), 1, "water normalization is reported")

	var audit: Dictionary = executor.get_audit_payload()
	var entries: Array = audit.get("entries", [])
	_expect_equal(entries.size(), 1, "applied command is audited")
	_expect_equal(
		int(entries[0].get("sequence", -1)),
		1,
		"audit sequence is deterministic"
	)
	var command_payload: Dictionary = entries[0].get("command", {})
	var result_payload: Dictionary = entries[0].get("result", {})
	_expect_equal(int(command_payload.get("id", -1)), 11, "audit stores command id")
	_expect_equal(str(result_payload.get("status", "")), "applied", "audit stores result")
	_expect_true(bool(result_payload.get("atomic", false)), "audit declares atomic contract")
	return true

func test_water_remove_describes_effect() -> bool:
	var world: WorldGridScript = _flat_world()
	world.set_water_at(4, 2, 75.0)
	var command: WaterCommandScript = WaterCommandScript.remove_at(
		Vector2i(4, 2),
		12
	)
	var executor: GodCommandExecutorScript = GodCommandExecutorScript.new()
	var result: Variant = executor.apply(command, world)

	_expect_true(result.is_applied(), "water removal applies")
	_expect_equal(float(world.get_water(world.index_at(4, 2))), 0.0, "water removal clears amount")
	_expect_false(
		world.is_fresh_water_at_position(Vector2(4.5, 2.5)),
		"water removal clears terrain"
	)
	_expect_equal(result.effects.size(), 1, "removal has one effect")
	_expect_equal(
		str(result.effects[0].get("effect", "")),
		"water_removed",
		"removal effect name"
	)
	return true

func test_food_apply_clamps_to_cell_capacity() -> bool:
	var world: WorldGridScript = _flat_world()
	var index: int = world.index_at(3, 1)
	world.food[index] = 1.0
	world.capacity[index] = 2.5
	var command: FoodCommandScript = FoodCommandScript.add_at(
		Vector2i(3, 1),
		20.0,
		21
	)
	var executor: GodCommandExecutorScript = GodCommandExecutorScript.new()
	var result: Variant = executor.apply(command, world)

	_expect_true(result.is_applied(), "food command applies")
	_expect_equal(float(world.food[index]), 2.5, "food is capped by cell capacity")
	_expect_equal(result.effects.size(), 1, "food result has one effect")
	var effect: Dictionary = result.effects[0]
	_expect_equal(float(effect.get("food_delta", -1.0)), 1.5, "food effect reports actual delta")
	_expect_equal(float(effect.get("input_amount", -1.0)), 10.0, "food command clamps input")
	_expect_equal(result.normalizations.size(), 1, "food normalization is reported")
	return true

func test_invalid_food_area_is_atomic() -> bool:
	var world: WorldGridScript = _flat_world()
	world.food[world.index_at(1, 2)] = 1.25
	world.set_water_at(2, 2, 100.0)
	var before: Dictionary = _world_snapshot(world)
	var command: FoodCommandScript = FoodCommandScript.new(
		31,
		Rect2i(1, 2, 2, 1),
		4.0
	)
	var executor: GodCommandExecutorScript = GodCommandExecutorScript.new()
	var result: Variant = executor.apply(command, world)

	_expect_true(result.is_rejected(), "mixed valid/water area rejects")
	_expect_equal(_world_snapshot(world), before, "rejected area causes no partial world state")
	_expect_equal(result.effects.size(), 0, "rejected command has no effects")
	_expect_true(
		_error_contains(result.errors, "food_target_is_fresh_water"),
		"rejection explains invalid cell"
	)
	_expect_equal(executor.recorder.size(), 1, "rejected command is audited")
	return true

func test_out_of_bounds_command_is_atomic() -> bool:
	var world: WorldGridScript = _flat_world()
	var before: Dictionary = _world_snapshot(world)
	var command: WaterCommandScript = WaterCommandScript.new(
		32,
		Rect2i(world.width - 1, 1, 2, 1),
		100.0
	)
	var executor: GodCommandExecutorScript = GodCommandExecutorScript.new()
	var result: Variant = executor.apply(command, world)

	_expect_true(result.is_rejected(), "out-of-bounds command rejects")
	_expect_true(
		_error_contains(result.errors, "area_out_of_bounds"),
		"bounds rejection has stable code"
	)
	_expect_equal(_world_snapshot(world), before, "bounds rejection is atomic")
	return true

func test_invalid_intensity_is_atomic() -> bool:
	var world: WorldGridScript = _flat_world()
	var before: Dictionary = _world_snapshot(world)
	var command: FoodCommandScript = FoodCommandScript.new(
		33,
		Rect2i(2, 2, 1, 1),
		-1.0
	)
	var executor: GodCommandExecutorScript = GodCommandExecutorScript.new()
	var result: Variant = executor.apply(command, world)

	_expect_true(result.is_rejected(), "negative amount rejects")
	_expect_true(
		_error_contains(result.errors, "intensity_negative"),
		"negative amount has validation error"
	)
	_expect_equal(_world_snapshot(world), before, "invalid amount is atomic")
	return true

func test_non_finite_input_has_safe_audit() -> bool:
	var world: WorldGridScript = _flat_world()
	var before: Dictionary = _world_snapshot(world)
	var command: FoodCommandScript = FoodCommandScript.new(
		34,
		Rect2i(2, 2, 1, 1),
		NAN
	)
	var executor: GodCommandExecutorScript = GodCommandExecutorScript.new()
	var result: Variant = executor.apply(command, world)

	_expect_true(result.is_rejected(), "non-finite amount rejects")
	_expect_true(
		_error_contains(result.errors, "intensity_not_finite"),
		"non-finite validation is explicit"
	)
	_expect_equal(_world_snapshot(world), before, "non-finite input is atomic")
	var audit: Dictionary = executor.get_audit_payload()
	var json_text: String = JSON.stringify(audit)
	_expect_false(json_text.is_empty(), "audit remains JSON serializable")
	_expect_false(json_text.contains("nan"), "audit omits non-finite numeric values")
	return true

func test_climate_and_relocation() -> bool:
	var core := SimulationCore.new(42, 24, 24, 2)
	var executor := GodCommandExecutorScript.new()
	var rain := ClimateCommandScript.new(41, Rect2i(1, 1, 1, 1), 30.0)
	_expect_true(executor.apply(rain, core.world).is_rejected(), "climate requires a cycle")
	_expect_true(executor.apply(rain, core).is_applied(), "rain applied")
	core.advance_microsteps(6)
	_expect_true(core.world.rainfall > 1.0 and is_equal_approx(core.day_cycle.weather_timer, 29.9),
		"rain propagates on the next fixed step")
	var drought := ClimateCommandScript.new(44, Rect2i(1, 1, 1, 1), 30.0, 0.0, "drought")
	_expect_true(executor.apply(drought, core).is_applied(), "drought replaces rain")
	core.advance_microsteps(6)
	_expect_true(core.world.rainfall < 1.0, "drought reduces rainfall")
	var member: CreatureState = core.creatures.creatures[0]
	var before := member.position
	_expect_true(executor.apply(RelocateCommand.new(42, member.id, Vector2i.ZERO), core).is_rejected()
		and member.position == before, "invalid relocation is atomic")
	var destination := Vector2i(core.creatures.creatures[1].position)
	_expect_true(executor.apply(RelocateCommand.new(43, member.id, destination), core).is_applied()
		and member.position == Vector2(destination) + Vector2(0.5, 0.5)
		and core.creatures.birth_count == 0, "relocation never invents a descendant")
	return true

func test_placeholders_are_typed_and_non_mutating() -> bool:
	var world: WorldGridScript = _flat_world()
	var before: Dictionary = _world_snapshot(world)
	var executor: GodCommandExecutorScript = GodCommandExecutorScript.new()
	var commands: Array[GodCommandScript] = [
		ClimateCommandScript.new(41, Rect2i(2, 2, 1, 1), 2.0, 0.0, "temperature"),
		ResourceCommandScript.new(42, Rect2i(2, 2, 1, 1), 2.0),
		DiseaseCommandScript.new(43, Rect2i(2, 2, 1, 1), 2.0),
		CureCommandScript.new(44, Rect2i(2, 2, 1, 1), 2.0),
		MutationCommandScript.new(45, Rect2i(2, 2, 1, 1), 2.0),
		CatastropheCommandScript.new(46, Rect2i(2, 2, 1, 1), 2.0),
	]
	var expected_types: Array[String] = [
		"climate",
		"resource",
		"disease",
		"cure",
		"mutation",
		"catastrophe",
	]

	for i in range(commands.size()):
		var command: GodCommandScript = commands[i]
		var result: Variant = executor.apply(command, world)
		_expect_true(
			result.is_not_implemented(),
			expected_types[i] + " placeholder reports not implemented"
		)
		_expect_equal(
			result.command_type,
			expected_types[i],
			expected_types[i] + " keeps typed result identity"
		)
		_expect_equal(result.effects.size(), 0, expected_types[i] + " has no side effects")

	_expect_equal(
		_world_snapshot(world),
		before,
		"all placeholders are non-mutating"
	)
	_expect_equal(executor.recorder.size(), commands.size(), "all placeholders are audited")
	return true

func test_invalid_placeholder_is_rejected() -> bool:
	var world: WorldGridScript = _flat_world()
	var before: Dictionary = _world_snapshot(world)
	var command: ClimateCommandScript = ClimateCommandScript.new(
		50,
		Rect2i(-1, 1, 1, 1),
		1.0
	)
	var executor: GodCommandExecutorScript = GodCommandExecutorScript.new()
	var result: Variant = executor.apply(command, world)

	_expect_true(result.is_rejected(), "invalid placeholder validates before implementation")
	_expect_true(
		_error_contains(result.errors, "area_out_of_bounds"),
		"placeholder bounds are validated"
	)
	_expect_equal(_world_snapshot(world), before, "invalid placeholder is atomic")
	return true

func test_terraform_raise_lower_and_flatten_apply() -> bool:
	var raised: WorldGridScript = _flat_world()
	var raised_index: int = raised.index_at(3, 3)
	var raised_before: float = raised.get_height(raised_index)
	var raised_revision: int = raised.resource_revision
	var raise_terrain: Array = _byte_array(raised.terrain)
	var raise_water: Array = _float_array(raised.water)
	var raise_command: TerraformCommandScript = TerraformCommandScript.new(
		80,
		Rect2i(2, 2, 3, 3),
		0.25,
		0.0,
		TerraformCommandScript.OPERATION_RAISE
	)
	var raise_result: Variant = GodCommandExecutorScript.new().apply(
		raise_command,
		raised
	)
	_expect_true(raise_result.is_applied(), "raise command applies")
	_expect_true(raised.get_height(raised_index) > raised_before, "raise changes the center height")
	_expect_true(
		raised.get_slope(raised.index_at(2, 3)) > 0.0,
		"raise recomputes local slope"
	)
	_expect_equal(
		raised.resource_revision,
		raised_revision + 1,
		"raise increments the revision exactly once"
	)
	_expect_equal(_byte_array(raised.terrain), raise_terrain, "raise preserves terrain data")
	_expect_equal(_float_array(raised.water), raise_water, "raise preserves water data")

	var lowered: WorldGridScript = _flat_world()
	var lowered_index: int = lowered.index_at(3, 3)
	var lowered_before: float = lowered.get_height(lowered_index)
	var lower_result: Variant = GodCommandExecutorScript.new().apply(
		TerraformCommandScript.new(
			81,
			Rect2i(2, 2, 3, 3),
			0.20,
			0.0,
			TerraformCommandScript.OPERATION_LOWER
		),
		lowered
	)
	_expect_true(lower_result.is_applied(), "lower command applies")
	_expect_true(
		lowered.get_height(lowered_index) < lowered_before,
		"lower changes the center height"
	)

	var flattened: WorldGridScript = _flat_world()
	flattened.height_field[flattened.index_at(2, 2)] = -0.1
	flattened.height_field[flattened.index_at(3, 2)] = 0.0
	flattened.height_field[flattened.index_at(4, 2)] = 0.4
	flattened.recompute_biome_fields()
	var flatten_result: Variant = GodCommandExecutorScript.new().apply(
		TerraformCommandScript.new(
			82,
			Rect2i(2, 2, 3, 1),
			0.0,
			0.0,
			TerraformCommandScript.OPERATION_FLATTEN,
			{"target_height": 0.225}
		),
		flattened
	)
	_expect_true(flatten_result.is_applied(), "flatten command applies")
	for x in range(2, 5):
		_expect_true(
			is_equal_approx(flattened.get_height(flattened.index_at(x, 2)), 0.225),
			"flatten assigns the explicit target at x=%d" % x
		)
	_expect_equal(
		str(flatten_result.effects[0].get("effect", "")),
		"terrain_flattened",
		"flatten reports a plain effect name"
	)
	return true

func test_terraform_default_and_explicit_flatten_targets() -> bool:
	var world: WorldGridScript = _flat_world()
	world.height_field[world.index_at(2, 2)] = 0.1
	world.height_field[world.index_at(3, 2)] = 0.3
	world.height_field[world.index_at(4, 2)] = 0.5
	world.recompute_biome_fields()
	var default_command: TerraformCommandScript = TerraformCommandScript.new(
		83,
		Rect2i(2, 2, 3, 1),
		0.0,
		0.0,
		TerraformCommandScript.OPERATION_FLATTEN
	)
	var plan: Dictionary = default_command.prepare_plan(world)
	_expect_true(bool(plan.get("valid", false)), "default flatten plan is valid")
	_expect_equal(
		str(plan.get("target_height_source", "")),
		"weighted_area_mean",
		"default flatten records its weighted-mean source"
	)
	var default_target: float = float(plan.get("target_height", NAN))
	_expect_true(
		is_finite(default_target) and default_target >= 0.1 and default_target <= 0.5,
		"default flatten target stays within the edited heights"
	)

	var clamped: TerraformCommandScript = TerraformCommandScript.flatten_area(
		Rect2i(2, 2, 1, 1),
		4.0,
		84
	)
	var clamped_result: Variant = GodCommandExecutorScript.new().apply(
		clamped,
		world
	)
	_expect_true(clamped_result.is_applied(), "out-of-range finite target applies clamped")
	_expect_equal(
		world.get_height(world.index_at(2, 2)),
		1.0,
		"flatten target clamps to the domain maximum"
	)
	_expect_equal(
		clamped_result.normalizations[0].get("field", ""),
		"target_height",
		"target normalization is audited"
	)
	return true

func test_terraform_mixed_ocean_area_is_atomic() -> bool:
	var world: WorldGridScript = _flat_world()
	world.terrain[world.index_at(4, 3)] = WorldGridScript.TerrainType.OCEAN
	world.recompute_biome_fields()
	var before: Dictionary = _world_snapshot(world)
	var result: Variant = GodCommandExecutorScript.new().apply(
		TerraformCommandScript.new(
			85,
			Rect2i(3, 3, 2, 1),
			0.2,
			0.0,
			TerraformCommandScript.OPERATION_RAISE
		),
		world
	)
	_expect_true(result.is_rejected(), "mixed land/ocean brush rejects")
	_expect_equal(_world_snapshot(world), before, "mixed ocean rejection is atomic")
	_expect_true(
		_error_contains(result.errors, "terraform_target_is_ocean"),
		"mixed ocean rejection identifies the invalid cell"
	)
	_expect_equal(result.effects.size(), 0, "mixed rejection has no partial effects")
	return true

func test_terraform_clamps_and_recomputes_locally() -> bool:
	var world: WorldGridScript = _flat_world()
	var distant_index: int = world.index_at(7, 7)
	var distant_snapshot: Dictionary = _cell_domain_snapshot(world, distant_index)
	var before_terrain: Array = _byte_array(world.terrain)
	var before_water: Array = _float_array(world.water)
	var result: Variant = GodCommandExecutorScript.new().apply(
		TerraformCommandScript.new(
			86,
			Rect2i(2, 2, 3, 3),
			4.0,
			0.0,
			TerraformCommandScript.OPERATION_RAISE
		),
		world
	)
	_expect_true(result.is_applied(), "intense terraform command applies after clamping")
	_expect_equal(
		float(result.details.get("intensity", -1.0)),
		TerraformCommandScript.MAX_TERRAIN_INTENSITY,
		"normalized detail reports the clamped intensity"
	)
	_expect_equal(result.normalizations.size(), 1, "intensity clamp is audited once")
	_expect_equal(
		int(result.details.get("changed_cells", 0)),
		9,
		"all prepared brush cells receive an effect"
	)
	_expect_true(
		int(result.details.get("recomputed_cells", 0)) < world.width * world.height,
		"terraform recomputes only the dirty neighborhood"
	)
	_expect_equal(
		_cell_domain_snapshot(world, distant_index),
		distant_snapshot,
		"distant domain cell remains untouched"
	)
	_expect_equal(_byte_array(world.terrain), before_terrain, "terraform never paints terrain")
	_expect_equal(_float_array(world.water), before_water, "terraform never floods or drains")

	var dimension_world: WorldGridScript = _flat_world(24)
	var dimension_result: Variant = GodCommandExecutorScript.new().apply(
		TerraformCommandScript.new(
			89,
			Rect2i(3, 3, 20, 1),
			0.1,
			0.0,
			TerraformCommandScript.OPERATION_LOWER
		),
		dimension_world
	)
	_expect_true(dimension_result.is_applied(), "oversized brush width applies after clamping")
	_expect_equal(
		dimension_result.effects.size(),
		TerraformCommandScript.MAX_BRUSH_WIDTH,
		"brush width clamp limits prepared operations"
	)
	_expect_equal(
		dimension_result.normalizations[0].get("field", ""),
		"area_width",
		"brush dimension normalization is audited"
	)
	return true

func test_terraform_audit_and_repeat_are_deterministic() -> bool:
	var world_one: WorldGridScript = _flat_world()
	var world_two: WorldGridScript = _flat_world()
	var executor_one: GodCommandExecutorScript = GodCommandExecutorScript.new()
	var executor_two: GodCommandExecutorScript = GodCommandExecutorScript.new()
	var result_one: Variant = executor_one.apply(
		TerraformCommandScript.new(
			87,
			Rect2i(2, 3, 4, 2),
			0.18,
			0.0,
			TerraformCommandScript.OPERATION_RAISE
		),
		world_one
	)
	var result_two: Variant = executor_two.apply(
		TerraformCommandScript.new(
			87,
			Rect2i(2, 3, 4, 2),
			0.18,
			0.0,
			TerraformCommandScript.OPERATION_RAISE
		),
		world_two
	)
	_expect_equal(
		result_one.to_audit_payload(),
		result_two.to_audit_payload(),
		"equal terraform commands produce equal result audits"
	)
	_expect_equal(
		executor_one.get_audit_payload(),
		executor_two.get_audit_payload(),
		"equal terraform commands produce equal recorder audits"
	)
	_expect_equal(
		_world_snapshot(world_one),
		_world_snapshot(world_two),
		"equal terraform commands produce equal domain state"
	)
	return true

func test_terraform_non_finite_target_is_atomic() -> bool:
	var world: WorldGridScript = _flat_world()
	var before: Dictionary = _world_snapshot(world)
	var result: Variant = GodCommandExecutorScript.new().apply(
		TerraformCommandScript.new(
			88,
			Rect2i(2, 2, 2, 2),
			0.0,
			0.0,
			TerraformCommandScript.OPERATION_FLATTEN,
			{"target_height": INF}
		),
		world
	)
	_expect_true(result.is_rejected(), "non-finite flatten target rejects")
	_expect_true(
		_error_contains(result.errors, "parameters_not_plain"),
		"non-finite target has a plain-data validation error"
	)
	_expect_equal(_world_snapshot(world), before, "non-finite target rejection is atomic")
	return true

func test_repeated_commands_are_deterministic() -> bool:
	var world_one: WorldGridScript = _flat_world()
	var world_two: WorldGridScript = _flat_world()
	var executor_one: GodCommandExecutorScript = GodCommandExecutorScript.new()
	var executor_two: GodCommandExecutorScript = GodCommandExecutorScript.new()
	var command_one: FoodCommandScript = FoodCommandScript.new(
		60,
		Rect2i(2, 4, 2, 1),
		3.25
	)
	var command_two: FoodCommandScript = FoodCommandScript.new(
		60,
		Rect2i(2, 4, 2, 1),
		3.25
	)

	var result_one: Variant = executor_one.apply(command_one, world_one)
	var result_two: Variant = executor_two.apply(command_two, world_two)
	_expect_equal(
		result_one.to_audit_payload(),
		result_two.to_audit_payload(),
		"equal inputs produce equal result payloads"
	)
	_expect_equal(
		executor_one.get_audit_payload(),
		executor_two.get_audit_payload(),
		"equal inputs produce equal audit payloads"
	)
	_expect_equal(
		_world_snapshot(world_one),
		_world_snapshot(world_two),
		"equal inputs produce equal world state"
	)
	return true

func test_core_compatible_context_invalidates_sensors() -> bool:
	var world: WorldGridScript = _flat_world()
	var probe: _SensorProbe = _SensorProbe.new()
	var context: _CommandContext = _CommandContext.new(world, probe)
	var command: FoodCommandScript = FoodCommandScript.new(
		70,
		Rect2i(5, 4, 1, 1),
		2.0
	)
	var executor: GodCommandExecutorScript = GodCommandExecutorScript.new()
	var result: Variant = executor.apply(command, context)

	_expect_true(result.is_applied(), "core-shaped object context applies")
	_expect_equal(probe.invalidations, 1, "public sensor invalidation wrapper is called")
	_expect_true(
		bool(result.details.get("sensor_invalidated", false)),
		"result describes sensor invalidation"
	)
	_expect_true(
		_event_present(result.events, "sensor_index_invalidated"),
		"result includes invalidation event"
	)
	return true

func _flat_world(p_size: int = 8) -> WorldGridScript:
	var world: WorldGridScript = WorldGridScript.new(
		p_size,
		p_size,
		1234,
		"temperate"
	)
	var size: int = world.width * world.height
	for i in range(size):
		world.terrain[i] = WorldGridScript.TerrainType.GRASS
		world.water[i] = 0.0
		world.food[i] = 0.0
		world.base_capacity[i] = 5.0
		world.capacity[i] = 5.0
		world.height_field[i] = 0.10
		world.moisture[i] = 0.5
		world.temperature[i] = 22.0
	world.recompute_biome_fields()
	world.resource_revision = 1
	return world

func _world_snapshot(p_world: WorldGridScript) -> Dictionary:
	return {
		"terrain": _byte_array(p_world.terrain),
		"water": _float_array(p_world.water),
		"food": _float_array(p_world.food),
		"capacity": _float_array(p_world.capacity),
		"height_field": _float_array(p_world.height_field),
		"slope": _float_array(p_world.slope),
		"biome_ids": _int_array(p_world.biome_ids),
		"walkability": _float_array(p_world.walkability),
		"resource_revision": p_world.resource_revision,
	}

func _cell_domain_snapshot(p_world: WorldGridScript, p_index: int) -> Dictionary:
	return {
		"terrain": int(p_world.terrain[p_index]),
		"water": float(p_world.water[p_index]),
		"capacity": float(p_world.capacity[p_index]),
		"height": float(p_world.height_field[p_index]),
		"slope": float(p_world.slope[p_index]),
		"biome": int(p_world.biome_ids[p_index]),
		"walkability": float(p_world.walkability[p_index]),
	}

func _byte_array(p_values: PackedByteArray) -> Array:
	var result: Array = []
	for value: int in p_values:
		result.append(int(value))
	return result

func _float_array(p_values: PackedFloat32Array) -> Array:
	var result: Array = []
	for value: float in p_values:
		result.append(float(value))
	return result

func _int_array(p_values: PackedInt32Array) -> Array:
	var result: Array = []
	for value: int in p_values:
		result.append(int(value))
	return result

func _error_contains(p_errors: Array[String], p_fragment: String) -> bool:
	for error: String in p_errors:
		if error.contains(p_fragment):
			return true
	return false

func _event_present(p_events: Array[Dictionary], p_event_name: String) -> bool:
	for event: Dictionary in p_events:
		if str(event.get("event", "")) == p_event_name:
			return true
	return false

func _expect_equal(p_actual: Variant, p_expected: Variant, p_label: String) -> void:
	if p_actual == p_expected:
		_passed += 1
		return
	_failures += 1
	push_error(
		"FAIL: %s expected %s, got %s"
		% [p_label, str(p_expected), str(p_actual)]
	)

func _expect_true(p_value: bool, p_label: String) -> void:
	_expect_equal(p_value, true, p_label)

func _expect_false(p_value: bool, p_label: String) -> void:
	_expect_equal(p_value, false, p_label)

class _SensorProbe extends RefCounted:
	var invalidations: int = 0

	func invalidate_sensor_index() -> void:
		invalidations += 1

class _CommandContext extends RefCounted:
	var world: Object
	var creatures: Object

	func _init(p_world: Object, p_creatures: Object) -> void:
		world = p_world
		creatures = p_creatures
