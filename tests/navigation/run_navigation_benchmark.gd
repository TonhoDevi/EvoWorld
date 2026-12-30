extends SceneTree

const WorldGridScript = preload("res://src/world/world_grid.gd")
const NavigationFieldSystemScript = preload("res://src/navigation/navigation_field_system.gd")

func _initialize() -> void:
	var world: WorldGridScript = _flat_world()
	var system: NavigationFieldSystemScript = (
		NavigationFieldSystemScript.new(world)
	)
	var build_started_at: int = Time.get_ticks_usec()
	var rebuilt: bool = system.rebuild_category(
		NavigationFieldSystemScript.DestinationKind.FOOD
	)
	var external_build_usec: int = Time.get_ticks_usec() - build_started_at
	if not rebuilt:
		push_error("FAIL: navigation benchmark could not build its food field")
		quit(1)
		return

	system.reset_query_counters()
	var started_at: int = Time.get_ticks_usec()
	var blocked_queries: int = 0
	var reason_counts: Dictionary = {}
	for creature_index in range(1000):
		var x: int = (creature_index * 17 + 3) % world.width
		var y: int = (creature_index * 29 + 5) % world.height
		var result: Dictionary = system.query_next_step(
			NavigationFieldSystemScript.DestinationKind.FOOD,
			Vector2i(x, y),
			0.0
		)
		if bool(result.get("blocked", true)):
			blocked_queries += 1
			var reason: String = String(
				result.get("blocked_reason", &"unknown")
			)
			reason_counts[reason] = int(reason_counts.get(reason, 0)) + 1
			if blocked_queries <= 3:
				print(
					"NAVIGATION_BENCHMARK_BLOCKED cell=%s result=%s"
					% [Vector2i(x, y), JSON.stringify(result)]
				)

	var elapsed_usec: int = maxi(Time.get_ticks_usec() - started_at, 0)
	var profile: Dictionary = system.get_cache_profile()
	var valid: bool = (
		blocked_queries == 0
		and int(profile.get("last_query_count", 0)) == 1000
		and int(profile.get("rebuild_count", 0)) == 1
		and int(profile.get("max_query_neighbor_visits", 9))
		<= 8
		and int(profile.get("last_query_world_scan_delta", 1)) == 0
	)
	print(
		(
			"NAVIGATION_BENCHMARK queries=1000 elapsed_usec=%d average_usec=%.3f "
			+ "build_usec=%d build_cells=%d fields=%d bands=%d rebuilds=%d "
			+ "max_neighbor_visits=%d world_scans=%d blocked=%d reasons=%s result=%s"
		)
		% [
			elapsed_usec,
			float(elapsed_usec) / 1000.0,
			external_build_usec,
			int(profile.get("build_cells", 0)),
			int(profile.get("fields_built", 0)),
			int(profile.get("capacity_band_count", 0)),
			int(profile.get("rebuild_count", 0)),
			int(profile.get("max_query_neighbor_visits", 0)),
			int(profile.get("last_query_world_scan_delta", 0)),
			blocked_queries,
			JSON.stringify(reason_counts),
			"PASS" if valid else "FAIL",
		]
	)
	quit(0 if valid else 1)

func _flat_world() -> WorldGridScript:
	var world: WorldGridScript = WorldGridScript.new(
		48,
		48,
		713,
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
	var target: int = world.index_at(47, 47)
	world.food[target] = 4.0
	world.resource_revision += 1
	return world
