extends SceneTree

const WorldGridScript = preload("res://src/world/world_grid.gd")
const WaterTraversalProfileScript = preload("res://src/navigation/water_traversal_profile.gd")
const NavigationGridScript = preload("res://src/navigation/navigation_grid.gd")
const NavigationFieldSystemScript = preload("res://src/navigation/navigation_field_system.gd")

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	print("EvoWorld navigation contract tests")
	var tests: Array[String] = [
		"_test_traversal_costs_and_reasons",
		"_test_water_access_resolution",
		"_test_shared_category_fields_and_invalidation",
		"_test_local_food_route",
		"_test_target_resolution",
		"_test_no_corner_cut_and_stuck_guard",
		"_test_capacity_specific_paths_share_cache",
		"_test_blocked_start_has_validated_escape",
		"_test_base_band_builds_capacity_route_on_demand",
		"_test_200_seed_path_safety",
		"_test_1000_query_smoke",
	]
	for test_name: String in tests:
		print("RUN: " + test_name)
		var completed: Variant = call(test_name)
		if completed != true:
			_failures += 1
			push_error("FAIL: %s did not complete" % test_name)
	print(
		"Navigation contracts: %d passed, %d failures"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		print("PASS: " + p_label)
	else:
		_failures += 1
		push_error("FAIL: " + p_label)

func _test_traversal_costs_and_reasons() -> bool:
	var world: WorldGridScript = _flat_world(12, 12, 701)
	_set_ocean(world, 1, 1)
	_set_fresh_water(world, 2, 2, 30.0)
	_set_fresh_water(world, 3, 2, 80.0)
	world.slope[world.index_at(5, 5)] = (
		WaterTraversalProfileScript.DEFAULT_SLOPE_BLOCK_THRESHOLD - 0.01
	)
	world.slope[world.index_at(6, 5)] = (
		WaterTraversalProfileScript.DEFAULT_SLOPE_BLOCK_THRESHOLD
	)
	var grid: NavigationGridScript = NavigationGridScript.new(world)

	_check(
		not grid.is_traversable(1, 1, 1.0)
		and grid.get_blocked_reason(1, 1, 1.0)
		== NavigationGridScript.BlockedReason.OCEAN_BLOCKED,
		"ocean is never traversable, including full swimming capacity"
	)
	_check(
		grid.is_traversable(2, 2, 0.0)
		and grid.normalized_water_depth(2, 2)
		<= WaterTraversalProfileScript.DEFAULT_SHALLOW_DEPTH_MAX,
		"normalized shallow fresh water is traversable without swimming"
	)
	_check(
		grid.movement_speed_factor(2, 2, 0.0)
		< grid.movement_speed_factor(7, 2, 0.0)
		and grid.movement_energy_cost_factor(2, 2, 0.0)
		> grid.movement_energy_cost_factor(7, 2, 0.0),
		"wading reduces speed and increases energetic movement cost"
	)
	_check(
		not grid.is_traversable(3, 2, 0.79)
		and grid.get_blocked_reason(3, 2, 0.79)
		== NavigationGridScript.BlockedReason.INSUFFICIENT_SWIMMING_CAPACITY
		and grid.is_traversable(3, 2, 0.80),
		"deep-water traversal follows the normalized swimming threshold"
	)
	_check(
		grid.is_traversable(5, 5, 0.0)
		and not grid.is_traversable(6, 5, 0.0)
		and grid.get_blocked_reason(6, 5, 1.0)
		== NavigationGridScript.BlockedReason.SLOPE_TOO_STEEP,
		"the world slope threshold is blocked exactly at the domain limit"
	)
	world.slope[world.index_at(7, 7)] = 0.25
	_check(
		grid.movement_speed_factor(7, 7, 0.0)
		< grid.movement_speed_factor(8, 7, 0.0)
		and grid.movement_energy_cost_factor(7, 7, 0.0)
		> grid.movement_energy_cost_factor(8, 7, 0.0),
		"slope applies a tunable cost penalty before the block threshold"
	)
	_check(
		grid.get_blocked_reason(-1, 0, 1.0)
		== NavigationGridScript.BlockedReason.OUT_OF_BOUNDS
		and not grid.is_traversable(-1, 0, 1.0),
		"out-of-bounds cells return an explicit blocked reason"
	)
	return true

func _test_water_access_resolution() -> bool:
	var world: WorldGridScript = _flat_world(11, 11, 702)
	_set_fresh_water(world, 5, 5, 100.0)
	var grid: NavigationGridScript = NavigationGridScript.new(world)
	_check(
		not grid.is_drinkable_access(5, 5, 1.0)
		and grid.is_drinkable_access(5, 4, 0.0),
		"deep center is not an access cell but an adjacent walkable shore is"
	)
	var expected: Vector2i = Vector2i(5, 4)
	var resolved: Vector2i = grid.find_water_access_cell(
		Vector2i(5, 5),
		0.0
	)
	_check(
		resolved == expected,
		"equal-distance lake access ties use deterministic row-major order"
	)
	_check(
		grid.is_drinkable_access(resolved.x, resolved.y, 0.0)
		and grid.is_traversable(resolved.x, resolved.y, 0.0),
		"resolved lake access remains drinkable and traversable"
	)

	for y in range(3, 8):
		for x in range(3, 8):
			_set_fresh_water(world, x, y, 100.0)
	grid = NavigationGridScript.new(world)
	var lake_access: Vector2i = grid.find_water_access_cell(
		Vector2i(5, 5),
		0.0,
		8
	)
	_check(
		lake_access != NavigationGridScript.INVALID_CELL
		and grid.is_drinkable_access(lake_access.x, lake_access.y, 0.0),
		"a deep lake resolves from its center to a nearby shore"
	)
	_check(
		grid.find_water_access_cell(Vector2i(5, 5), 0.0, 8)
		== lake_access
		and grid.find_water_access_cell(Vector2i(5, 5), 0.0, 8)
		== lake_access,
		"shore resolution repeats deterministically"
	)

	var corner: WorldGridScript = _flat_world(4, 4, 703)
	_set_fresh_water(corner, 0, 0, 100.0)
	var corner_grid: NavigationGridScript = NavigationGridScript.new(corner)
	_check(
		corner_grid.find_water_access_cell(Vector2i(0, 0), 0.0)
		== Vector2i(1, 0),
		"corner lake access is bounded and deterministically tie-broken"
	)

	var inaccessible: WorldGridScript = _flat_world(5, 5, 704)
	for y in range(5):
		for x in range(5):
			_set_fresh_water(inaccessible, x, y, 100.0)
	var inaccessible_grid: NavigationGridScript = NavigationGridScript.new(
		inaccessible
	)
	_check(
		inaccessible_grid.find_water_access_cell(Vector2i(2, 2), 0.0, 3)
		== NavigationGridScript.INVALID_CELL,
		"no-access deep water has no fabricated shore"
	)

	var shallow: WorldGridScript = _flat_world(3, 3, 705)
	_set_fresh_water(shallow, 1, 1, 25.0)
	_check(
		NavigationGridScript.new(shallow).find_water_access_cell(
			Vector2i(1, 1),
			0.0
		) == Vector2i(1, 1),
		"an accessible shallow target resolves to itself"
	)
	return true

func _test_shared_category_fields_and_invalidation() -> bool:
	var world: WorldGridScript = _flat_world(15, 15, 706)
	_set_fresh_water(world, 11, 3, 100.0)
	_set_food(world, 12, 12, 2.0)
	_set_shelter(world, 2, 12)
	world.resource_revision += 1

	var system: NavigationFieldSystemScript = (
		NavigationFieldSystemScript.new(world)
	)
	_check(
		system.rebuild(),
		"one rebuild constructs all three shared destination fields"
	)
	var profile_before: Dictionary = system.get_cache_profile()
	_check(
		int(profile_before.get("fields_built", 0))
		== NavigationFieldSystemScript.DESTINATION_KIND_COUNT
		and int(profile_before.get("target_counts", {}).get("water", 0)) > 0
		and int(profile_before.get("target_counts", {}).get("food", 0)) > 0
		and int(profile_before.get("target_counts", {}).get("shelter", 0)) > 0,
		"water, food and shelter use separate targets in one cache"
	)

	var start: Vector2i = Vector2i(7, 7)
	for destination_kind: int in [
		NavigationFieldSystemScript.DestinationKind.WATER,
		NavigationFieldSystemScript.DestinationKind.FOOD,
		NavigationFieldSystemScript.DestinationKind.SHELTER,
	]:
		var result: Dictionary = system.query_next_step(
			destination_kind,
			start,
			0.0
		)
		_check(
			not bool(result.get("blocked", true))
			and is_finite(float(result.get("distance", INF)))
			and result.get("next_cell", Vector2i(-1, -1))
			!= NavigationFieldSystemScript.INVALID_CELL,
			"%s category returns a finite next step"
			% system.destination_kind_name(destination_kind)
		)

	var first_cache: Dictionary = system.get_cache_profile()
	var first_rebuilds: int = int(first_cache.get("rebuild_count", 0))
	_set_food(world, 8, 7, 3.0)
	world.resource_revision += 1
	world.food_revision += 1
	var refreshed: Dictionary = system.query_next_step(
		NavigationFieldSystemScript.DestinationKind.FOOD,
		Vector2i(6, 7),
		0.0
	)
	_check(
		not bool(refreshed.get("blocked", true))
		and int(system.get_cache_profile().get("rebuild_count", 0))
		== first_rebuilds + 1,
		"food-domain revision invalidates only the affected field once on next query"
	)

	var water_revision_rebuilds: int = int(
		system.get_cache_profile().get("rebuild_count", 0)
	)
	_set_fresh_water(world, 11, 3, 25.0)
	world.water_revision += 1
	var shelter_after_depth_change: Dictionary = system.query_next_step(
		NavigationFieldSystemScript.DestinationKind.SHELTER,
		Vector2i(7, 7),
		0.0
	)
	_check(
		not bool(shelter_after_depth_change.get("blocked", true))
		and int(system.get_cache_profile().get("rebuild_count", 0))
		== water_revision_rebuilds + 1,
		"water-depth revisions invalidate non-water connectivity fields too"
	)

	var signature_before: int = system.get_world_signature()
	var slope_index: int = world.index_at(5, 5)
	world.slope[slope_index] += 0.01
	_check(
		system.get_world_signature() != signature_before
		and not system.is_cache_signature_current(),
		"terrain/resource signature detects direct slope changes"
	)
	var signature_rebuilds: int = int(
		system.get_cache_profile().get("rebuild_count", 0)
	)
	_check(
		system.rebuild_if_stale(true)
		and int(system.get_cache_profile().get("rebuild_count", 0))
		== signature_rebuilds + 1,
		"signature-aware refresh performs one bounded rebuild"
	)

	var no_food_world: WorldGridScript = _flat_world(8, 8, 707)
	var no_food_system: NavigationFieldSystemScript = (
		NavigationFieldSystemScript.new(no_food_world)
	)
	var no_food: Dictionary = no_food_system.query_next_step(
		NavigationFieldSystemScript.DestinationKind.FOOD,
		Vector2i(4, 4),
		0.0
	)
	_check(
		bool(no_food.get("blocked", false))
		and int(no_food.get("blocked_reason_id", -1))
		== NavigationGridScript.BlockedReason.NO_DESTINATIONS,
		"missing category destinations return a typed reason"
	)
	return true

func _test_local_food_route() -> bool:
	var world := _flat_world(12, 12, 722)
	_set_food(world, 5, 5, 2.0)
	_set_food(world, 6, 4, 2.0)
	var system := NavigationFieldSystemScript.new(world)
	for cell: Vector2i in [Vector2i(5, 5), Vector2i(5, 4), Vector2i(2, 2)]:
		var local := system.query_food_step(cell, 0.0)
		var shared := system.query_next_step(NavigationFieldSystemScript.FOOD, cell)
		_check(local.next_cell == shared.next_cell and local.at_destination == shared.at_destination,
			"local food and shared field agree on arrival, ties and distant routes")
	world.consume_food_at_position(Vector2(5.5, 5.5), 2.0)
	_check(not system.query_food_step(Vector2i(5, 5), 0.0).at_destination,
		"consumed food immediately ceases to be a destination")
	return true

func _test_target_resolution() -> bool:
	var world: WorldGridScript = _flat_world(12, 12, 708)
	_set_fresh_water(world, 7, 7, 100.0)
	var system: NavigationFieldSystemScript = (
		NavigationFieldSystemScript.new(world)
	)
	var result: Dictionary = system.query_next_step_to_target(
		Vector2i(2, 2),
		Vector2i(7, 7),
		0.0
	)
	_check(
		not bool(result.get("blocked", true))
		and result.get("resolved_target", Vector2i(-1, -1))
		!= Vector2i(7, 7)
		and result.get("resolved_target", Vector2i(-1, -1))
		!= NavigationFieldSystemScript.INVALID_CELL,
		"targeted water navigation resolves deep centers to shore access"
	)
	_check(
		int(result.get("neighbor_visits", 9))
		<= NavigationGridScript.EIGHT_NEIGHBOR_LIMIT,
		"target fallback also keeps local neighbor inspection bounded"
	)
	_check(
		system.get_last_target_search_expansions()
		<= world.width * world.height,
		"request-level target fallback has a finite expansion bound"
	)

	var inaccessible: WorldGridScript = _flat_world(3, 3, 709)
	_set_ocean(inaccessible, 1, 1)
	var ocean_result: Dictionary = NavigationFieldSystemScript.new(
		inaccessible
	).query_next_step_to_target(
		Vector2i(0, 0),
		Vector2i(1, 1),
		1.0
	)
	_check(
		bool(ocean_result.get("blocked", false))
		and int(ocean_result.get("blocked_reason_id", -1))
		== NavigationGridScript.BlockedReason.INVALID_TARGET,
		"ocean targets remain invalid even for a swimmer"
	)
	return true

func _test_no_corner_cut_and_stuck_guard() -> bool:
	var world: WorldGridScript = _flat_world(11, 11, 710)
	for y in range(10):
		_set_ocean(world, 5, y)
	_set_food(world, 8, 5, 2.0)
	var system: NavigationFieldSystemScript = (
		NavigationFieldSystemScript.new(world)
	)
	system.rebuild_category(
		NavigationFieldSystemScript.DestinationKind.FOOD
	)
	var grid: NavigationGridScript = system.get_navigation_grid()
	var current: Vector2i = Vector2i(2, 5)
	var reached: bool = false
	var path_safe: bool = true
	var decreasing: bool = true
	var steps: int = 0
	for step_index in range(world.width * world.height):
		var before: float = system.get_distance(
			NavigationFieldSystemScript.DestinationKind.FOOD,
			current,
			0.0
		)
		var result: Dictionary = system.query_next_step(
			NavigationFieldSystemScript.DestinationKind.FOOD,
			current,
			0.0
		)
		if bool(result.get("at_destination", false)):
			reached = true
			break
		if bool(result.get("blocked", true)):
			path_safe = false
			break
		var next_cell: Vector2i = (
			result.get("next_cell", NavigationFieldSystemScript.INVALID_CELL)
			as Vector2i
		)
		var after: float = system.get_distance(
			NavigationFieldSystemScript.DestinationKind.FOOD,
			next_cell,
			0.0
		)
		if (
			next_cell == NavigationFieldSystemScript.INVALID_CELL
			or not grid.is_traversable(next_cell.x, next_cell.y, 0.0)
			or not grid.is_step_traversable(current, next_cell, 0.0)
		):
			path_safe = false
			break
		if after >= before - NavigationFieldSystemScript.DISTANCE_EPSILON:
			decreasing = false
			break
		current = next_cell
		steps += 1
	_check(
		reached and path_safe and decreasing and steps > 0,
		"flow path backtracks around a wall without cycles or invalid cells"
	)
	_check(
		steps <= world.width * world.height,
		"wall path terminates within a bounded cell count"
	)

	var corner_world: WorldGridScript = _flat_world(5, 5, 711)
	_set_ocean(corner_world, 2, 1)
	_set_ocean(corner_world, 1, 2)
	_set_food(corner_world, 2, 2, 2.0)
	var corner_system: NavigationFieldSystemScript = (
		NavigationFieldSystemScript.new(corner_world)
	)
	corner_system.rebuild_category(
		NavigationFieldSystemScript.DestinationKind.FOOD
	)
	var corner_result: Dictionary = corner_system.query_next_step(
		NavigationFieldSystemScript.DestinationKind.FOOD,
		Vector2i(1, 1),
		0.0
	)
	var corner_next: Vector2i = (
		corner_result.get(
			"next_cell",
			NavigationFieldSystemScript.INVALID_CELL
		) as Vector2i
	)
	_check(
		Vector2i(1, 1) != corner_next
		and Vector2i(2, 2) != corner_next
		or bool(corner_result.get("blocked", false)),
		"a diagonal through two blocked orthogonal neighbors is never returned"
	)
	return true

func _test_capacity_specific_paths_share_cache() -> bool:
	var world: WorldGridScript = _flat_world(10, 10, 712)
	for y in range(1, 9):
		_set_fresh_water(world, 4, y, 60.0)
	_set_food(world, 6, 4, 2.0)
	var system: NavigationFieldSystemScript = (
		NavigationFieldSystemScript.new(world)
	)
	system.rebuild_category(
		NavigationFieldSystemScript.DestinationKind.FOOD
	)
	var start: Vector2i = Vector2i(3, 4)
	var non_swimmer: Dictionary = system.query_next_step(
		NavigationFieldSystemScript.DestinationKind.FOOD,
		start,
		0.0
	)
	var swimmer: Dictionary = system.query_next_step(
		NavigationFieldSystemScript.DestinationKind.FOOD,
		start,
		0.60
	)
	_check(
		not bool(non_swimmer.get("blocked", true))
		and not bool(swimmer.get("blocked", true))
		and (
			swimmer.get("next_direction", Vector2i.ZERO)
			== Vector2i.RIGHT
		)
		and (
			non_swimmer.get("next_direction", Vector2i.ZERO)
			!= Vector2i.RIGHT
		),
		"a sufficient swimmer uses deep water while a non-swimmer detours"
	)
	_check(
		int(system.get_cache_profile().get("rebuild_count", 0)) == 1
		and int(system.get_cache_profile().get("capacity_band_count", 0)) == 2,
		"capacity-specific paths reuse shared dry and deep-water bands"
	)
	_check(
		system.get_distance(
			NavigationFieldSystemScript.DestinationKind.FOOD,
			start,
			0.60
		)
		< system.get_distance(
			NavigationFieldSystemScript.DestinationKind.FOOD,
			start,
			0.0
		),
		"deep-water capability changes flow distance without a creature field"
	)
	return true

func _test_blocked_start_has_validated_escape() -> bool:
	var world: WorldGridScript = _flat_world(12, 12, 7021)
	_set_food(world, 9, 5, 4.0)
	var start: Vector2i = Vector2i(3, 5)
	world.slope[world.index_at(start.x, start.y)] = (
		WaterTraversalProfileScript.DEFAULT_SLOPE_BLOCK_THRESHOLD
	)
	world.resource_revision += 1
	world.terrain_revision += 1
	var system: NavigationFieldSystemScript = (
		NavigationFieldSystemScript.new(world)
	)
	system.set_base_capacity_band_only(true)
	_check(
		system.rebuild_category(
			NavigationFieldSystemScript.DestinationKind.FOOD
		),
		"blocked-start field builds before recovery"
	)
	var result: Dictionary = system.query_next_step(
		NavigationFieldSystemScript.DestinationKind.FOOD,
		start,
		0.0
	)
	var next_cell: Vector2i = (
		result.get("next_cell", NavigationFieldSystemScript.INVALID_CELL)
		as Vector2i
	)
	_check(
		not bool(result.get("blocked", true))
		and next_cell != NavigationFieldSystemScript.INVALID_CELL
		and system.get_navigation_grid().is_escape_step_traversable(
			start,
			next_cell,
			0.0
		),
		"blocked start resolves to one adjacent traversable escape"
	)
	_check(
		int(system.get_cache_profile().get("max_query_neighbor_visits", 9))
		<= 8,
		"blocked-start escape still visits at most eight neighbors"
	)
	return true

func _test_base_band_builds_capacity_route_on_demand() -> bool:
	var world: WorldGridScript = _flat_world(12, 12, 7022)
	for y in range(world.height):
		_set_fresh_water(world, 6, y, 100.0)
	_set_food(world, 9, 6, 4.0)
	var system: NavigationFieldSystemScript = (
		NavigationFieldSystemScript.new(world)
	)
	system.set_base_capacity_band_only(true)
	system.rebuild_category(NavigationFieldSystemScript.DestinationKind.FOOD)
	var start: Vector2i = Vector2i(3, 6)
	var dry_result: Dictionary = system.query_next_step(
		NavigationFieldSystemScript.DestinationKind.FOOD,
		start,
		0.0
	)
	var swimmer_result: Dictionary = system.query_next_step(
		NavigationFieldSystemScript.DestinationKind.FOOD,
		start,
		1.0
	)
	_check(
		bool(dry_result.get("blocked", false))
		and not bool(swimmer_result.get("blocked", true)),
		"base-only shared cache builds a capacity route when the land field is unreachable"
	)
	_check(
		int(
			system.get_cache_profile().get(
				"auxiliary_fields_built",
				0
			)
		) == 1,
		"capacity route is cached once instead of once per swimmer"
	)
	return true

func _test_200_seed_path_safety() -> bool:
	var invalid_paths: int = 0
	var valid_goals: int = 0
	var seeds_checked: int = 0
	for seed in range(10000, 10200):
		seeds_checked += 1
		var world: WorldGridScript = WorldGridScript.new(
			20,
			20,
			seed,
			"temperate"
		)
		var system: NavigationFieldSystemScript = (
			NavigationFieldSystemScript.new(world)
		)
		if not system.rebuild_category(
			NavigationFieldSystemScript.DestinationKind.FOOD
		):
			invalid_paths += 1
			continue
		var grid: NavigationGridScript = system.get_navigation_grid()
		var capacity: float = [0.0, 0.55, 1.0][seed % 3]
		var valid_start: Vector2i = _first_valid_start(
			system,
			NavigationFieldSystemScript.DestinationKind.FOOD,
			capacity
		)
		if valid_start == NavigationFieldSystemScript.INVALID_CELL:
			invalid_paths += 1
			continue
		valid_goals += 1
		var current: Vector2i = valid_start
		var completed: bool = false
		for step_index in range(world.width * world.height):
			var before: float = system.get_distance(
				NavigationFieldSystemScript.DestinationKind.FOOD,
				current,
				capacity
			)
			var result: Dictionary = system.query_next_step(
				NavigationFieldSystemScript.DestinationKind.FOOD,
				current,
				capacity
			)
			if bool(result.get("at_destination", false)):
				completed = true
				break
			if bool(result.get("blocked", true)):
				break
			var next_cell: Vector2i = (
				result.get(
					"next_cell",
					NavigationFieldSystemScript.INVALID_CELL
				) as Vector2i
			)
			var after: float = system.get_distance(
				NavigationFieldSystemScript.DestinationKind.FOOD,
				next_cell,
				capacity
			)
			if (
				not grid.is_traversable(
					next_cell.x,
					next_cell.y,
					capacity
				)
				or not grid.is_step_traversable(
					current,
					next_cell,
					capacity
				)
				or not is_finite(after)
				or after >= before - NavigationFieldSystemScript.DISTANCE_EPSILON
			):
				invalid_paths += 1
				break
			current = next_cell
		if not completed:
			invalid_paths += 1
	_check(seeds_checked == 200, "random safety sweep visits exactly 200 seeds")
	_check(valid_goals == 200, "all 200 seeds expose a valid reachable goal")
	_check(invalid_paths == 0, "200-seed paths contain no invalid or non-decreasing cell")
	print(
		"NAVIGATION_200_SEED_SWEEP seeds=%d valid_goals=%d invalid_paths=%d"
		% [seeds_checked, valid_goals, invalid_paths]
	)
	return true

func _test_1000_query_smoke() -> bool:
	var world: WorldGridScript = _flat_world(48, 48, 713)
	_set_food(world, 47, 47, 4.0)
	var system: NavigationFieldSystemScript = (
		NavigationFieldSystemScript.new(world)
	)
	system.rebuild_category(
		NavigationFieldSystemScript.DestinationKind.FOOD
	)
	system.reset_query_counters()
	var started_at: int = Time.get_ticks_usec()
	var blocked_queries: int = 0
	for creature_index in range(1000):
		var x: int = (creature_index * 17 + 3) % 48
		var y: int = (creature_index * 29 + 5) % 48
		var result: Dictionary = system.query_next_step(
			NavigationFieldSystemScript.DestinationKind.FOOD,
			Vector2i(x, y),
			0.0
		)
		if bool(result.get("blocked", true)):
			if blocked_queries < 3:
				print(
					"NAVIGATION_QUERY_BLOCKED ",
					Vector2i(x, y),
					" ",
					result
				)
			blocked_queries += 1
	var elapsed_usec: int = maxi(Time.get_ticks_usec() - started_at, 0)
	var profile: Dictionary = system.get_cache_profile()
	_check(blocked_queries == 0, "1000-creature smoke reaches every start")
	_check(
		int(profile.get("last_query_count", 0)) == 1000,
		"cache profile records all 1000 local queries"
	)
	_check(
		int(profile.get("rebuild_count", 0)) == 1,
		"1000 queries do not rebuild the one-category shared field"
	)
	_check(
		int(profile.get("max_query_neighbor_visits", 9))
		<= NavigationGridScript.EIGHT_NEIGHBOR_LIMIT
		and int(profile.get("last_query_neighbor_visits", 9))
		<= NavigationGridScript.EIGHT_NEIGHBOR_LIMIT,
		"query neighbor visits stay bounded by the eight-neighbor policy"
	)
	_check(
		int(profile.get("last_query_world_scan_delta", 1)) == 0,
		"steady-state queries perform no full-world scan"
	)
	print(
		"NAVIGATION_1000_QUERY_SMOKE queries=1000 elapsed_usec=%d average_usec=%.3f max_neighbor_visits=%d blocked=%d"
		% [
			elapsed_usec,
			float(elapsed_usec) / 1000.0,
			int(profile.get("max_query_neighbor_visits", 0)),
			blocked_queries,
		]
	)
	return true

func _flat_world(
	p_width: int,
	p_height: int,
	p_seed: int
) -> WorldGridScript:
	var world: WorldGridScript = WorldGridScript.new(
		p_width,
		p_height,
		p_seed,
		"temperate"
	)
	for index in range(world.terrain.size()):
		world.terrain[index] = WorldGridScript.TerrainType.GRASS
		world.previous_land_terrain[index] = (
			WorldGridScript.TerrainType.GRASS
		)
		world.water[index] = 0.0
		world.food[index] = 0.0
		world.base_capacity[index] = 5.0
		world.capacity[index] = 5.0
		world.height_field[index] = 0.0
		world.slope[index] = 0.0
		world.shelter_capacity[index] = 0.65
	world.recompute_biome_fields()
	world.habitat_layout.clear_blocks()
	return world

func _set_ocean(p_world: WorldGridScript, p_x: int, p_y: int) -> void:
	var index: int = p_world.index_at(p_x, p_y)
	p_world.terrain[index] = WorldGridScript.TerrainType.OCEAN
	p_world.water[index] = 0.0
	p_world.food[index] = 0.0
	p_world.capacity[index] = 0.0
	p_world.slope[index] = 0.0

func _set_fresh_water(
	p_world: WorldGridScript,
	p_x: int,
	p_y: int,
	p_amount: float
) -> void:
	var index: int = p_world.index_at(p_x, p_y)
	p_world.terrain[index] = WorldGridScript.TerrainType.FRESH_WATER
	p_world.previous_land_terrain[index] = WorldGridScript.TerrainType.GRASS
	p_world.water[index] = clampf(p_amount, 0.0, 100.0)
	p_world.food[index] = 0.0
	p_world.capacity[index] = 0.0
	p_world.slope[index] = 0.0

func _set_food(
	p_world: WorldGridScript,
	p_x: int,
	p_y: int,
	p_amount: float
) -> void:
	var index: int = p_world.index_at(p_x, p_y)
	p_world.terrain[index] = WorldGridScript.TerrainType.GRASS
	p_world.water[index] = 0.0
	p_world.base_capacity[index] = 5.0
	p_world.capacity[index] = 5.0
	p_world.food[index] = clampf(p_amount, 0.0, 5.0)

func _set_shelter(
	p_world: WorldGridScript,
	p_x: int,
	p_y: int
) -> void:
	var index: int = p_world.index_at(p_x, p_y)
	p_world.terrain[index] = WorldGridScript.TerrainType.FOREST
	p_world.water[index] = 0.0
	p_world.shelter_capacity[index] = 1.0

func _first_valid_start(
	p_system: NavigationFieldSystemScript,
	p_destination_kind: int,
	p_capacity: float
) -> Vector2i:
	for y in range(p_system.world.height):
		for x in range(p_system.world.width):
			if not p_system.navigation_grid.is_traversable(
				x,
				y,
				p_capacity
			):
				continue
			var result: Dictionary = p_system.query_next_step(
				p_destination_kind,
				Vector2i(x, y),
				p_capacity
			)
			if (
				not bool(result.get("blocked", true))
				or bool(result.get("at_destination", false))
			):
				return Vector2i(x, y)
	return NavigationFieldSystemScript.INVALID_CELL
