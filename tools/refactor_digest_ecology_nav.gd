extends SceneTree

# Digest determinístico temporário para provar que a divisão de TerritorySystem e
# NavigationFieldSystem não mudou comportamento nem consumo de RNG.

const TerritorySystemScript = preload("res://src/ecology/territory/territory_system.gd")
const NavigationFieldSystemScript = preload("res://src/navigation/navigation_field_system.gd")
const WorldGridScript = preload("res://src/world/world_grid.gd")
const SimulationCoreScript = preload("res://src/core/simulation_core.gd")

var _ctx: HashingContext = null
var _section_counts: int = 0
var _ok_results: int = 0


func _initialize() -> void:
	print("TERRITORY_DIGEST " + _territory_digest())
	print("NAVIGATION_DIGEST " + _navigation_digest() + " ok_steps=" + str(_ok_results))
	_ok_results = 0
	print("NAVIGATION_BASE_BAND_DIGEST " + _navigation_base_band_digest() + " ok_steps=" + str(_ok_results))
	print("SIMULATION_DIGEST " + _simulation_digest())
	quit(0)


func _begin() -> void:
	_ctx = HashingContext.new()
	_ctx.start(HashingContext.HASH_SHA256)
	_section_counts = 0


func _feed(p_value: Variant) -> void:
	_ctx.update(var_to_bytes(p_value))
	_section_counts += 1


func _end() -> String:
	return "%s (%d values)" % [_ctx.finish().hex_encode().substr(0, 24), _section_counts]


func _strip_time(p_profile: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: Variant in p_profile.keys():
		if str(key).contains("time"):
			continue
		result[key] = p_profile[key]
	return result


func _territory_digest() -> String:
	_begin()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 987654321
	var system: TerritorySystemScript = TerritorySystemScript.new(
		Rect2(0.0, 0.0, 96.0, 96.0), 8.0, 40, 0.5, 16, 12, 1.0, 12.0
	)
	_feed(system.is_valid())
	_feed(system.configure(Rect2(0.0, 0.0, 0.0, 10.0)))
	_feed(system.is_valid())
	_feed(system.configure(Rect2(0.0, 0.0, 96.0, 96.0), 8.0, 40, 0.5, 16, 12, 1.0, 12.0))
	for step in range(600):
		var owner_id: int = rng.randi_range(0, 49)
		var position: Vector2 = Vector2(rng.randf_range(-2.0, 98.0), rng.randf_range(-2.0, 98.0))
		var success: float = rng.randf_range(-0.2, 3.0)
		var family_id: int = rng.randi_range(-2, 5)
		var group_id: int = rng.randi_range(-2, 3)
		var mode: int = rng.randi_range(0, 5)
		match mode:
			0, 1, 2:
				_feed(system.queue_successful_visit(owner_id, position, success, family_id, group_id))
			3:
				_feed(system.apply_successful_visit_immediately(owner_id, position, success, family_id, group_id))
			4:
				_feed(system.register_owner(owner_id, family_id, group_id))
			5:
				if rng.randf() < 0.3:
					_feed(system.remove_owner(owner_id))
		if step % 3 == 0:
			_feed(system.advance(rng.randf_range(0.0, 0.9), rng.randi_range(0, 20)))
		if step % 50 == 0:
			_feed(system.flush_pending_updates(rng.randi_range(-1, 6)))
		var probe: Vector2 = Vector2(rng.randf_range(0.0, 96.0), rng.randf_range(0.0, 96.0))
		_feed(system.query_strongest_owner_at(probe))
		_feed(system.influence_at_position(probe, owner_id))
		_feed(system.get_home_state(owner_id, probe))
		_feed(system.distance_from_home(owner_id, probe))
		_feed(system.get_familiarity_at(owner_id, probe))
		_feed(system.is_inside(owner_id, probe))
		_feed(system.query_nearby_claims(probe, rng.randf_range(0.0, 30.0), rng.randi_range(0, 10)))
		_feed(system.nearby_claimed_positions(probe, 20.0, 5))
		if step % 100 == 99:
			var captured: Dictionary = system.capture_state()
			_feed(captured)
			var restored: TerritorySystemScript = TerritorySystemScript.new()
			_feed(restored.restore_state(captured))
			_feed(restored.capture_state() == captured)
			_feed(restored.get_instrumentation())
			var broken: Dictionary = captured.duplicate(true)
			broken["schema"] = 2
			_feed(restored.restore_state(broken))
			var broken_pending: Dictionary = captured.duplicate(true)
			if not (broken_pending["pending"] as Array).is_empty():
				((broken_pending["pending"] as Array)[0] as Dictionary)["success"] = -1.0
				_feed(restored.restore_state(broken_pending))
			var broken_places: Dictionary = captured.duplicate(true)
			if not (broken_places["pending"] as Array).is_empty():
				var first: Dictionary = (broken_places["pending"] as Array)[0] as Dictionary
				first["places"] = [{"cell": [1], "success": 1.0, "weighted_x": 1.0, "weighted_y": 1.0}]
				_feed(restored.restore_state(broken_places))
	_feed(system.get_owner_ids())
	_feed(system.get_instrumentation())
	print("territory stats: ", system.get_instrumentation(), " owners=", system.get_owner_count())
	_feed(system.get_bucket_count())
	_feed(system.capture_state())
	system.clear()
	_feed(system.capture_state())
	return _end()


func _poke_food(p_world: WorldGridScript, p_x: int, p_y: int, p_amount: float) -> void:
	var index: int = p_world.index_at(p_x, p_y)
	p_world.terrain[index] = WorldGridScript.TerrainType.GRASS
	p_world.water[index] = 0.0
	p_world.food[index] = p_amount
	p_world.food_revision += 1
	p_world.resource_revision += 1


func _poke_water(p_world: WorldGridScript, p_x: int, p_y: int, p_depth: float) -> void:
	var index: int = p_world.index_at(p_x, p_y)
	p_world.terrain[index] = WorldGridScript.TerrainType.FRESH_WATER
	p_world.water[index] = p_depth
	p_world.food[index] = 0.0
	p_world.water_revision += 1
	p_world.terrain_revision += 1
	p_world.resource_revision += 1


func _lake_world(p_seed: int) -> WorldGridScript:
	var world: WorldGridScript = WorldGridScript.new(40, 40, p_seed, "temperate")
	var lake_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	lake_rng.seed = p_seed
	for index in range(world.terrain.size()):
		var x: int = index % world.width
		var y: int = index / world.width
		var border: bool = x < 2 or y < 2 or x >= world.width - 2 or y >= world.height - 2
		world.terrain[index] = (
			WorldGridScript.TerrainType.OCEAN
			if border
			else WorldGridScript.TerrainType.GRASS
		)
		world.previous_land_terrain[index] = WorldGridScript.TerrainType.GRASS
		world.water[index] = 0.0
		world.food[index] = 0.0
		world.base_capacity[index] = 5.0
		world.capacity[index] = 0.0 if border else 5.0
		world.height_field[index] = 0.0
		world.slope[index] = 0.0 if lake_rng.randf() > 0.2 else lake_rng.randf_range(0.0, 0.35)
		world.shelter_capacity[index] = 0.65
		if not border:
			var roll: float = lake_rng.randf()
			if roll < 0.12:
				world.terrain[index] = WorldGridScript.TerrainType.FOREST
			elif roll < 0.2:
				world.food[index] = lake_rng.randf_range(0.0, 5.0)
	world.recompute_biome_fields()
	world.habitat_layout.clear_blocks()
	for lake in range(5):
		var cx: int = lake_rng.randi_range(6, 33)
		var cy: int = lake_rng.randi_range(6, 33)
		for y in range(cy - 2, cy + 3):
			for x in range(cx - 2, cx + 3):
				_poke_water(world, x, y, lake_rng.randf_range(10.0, 100.0))
	return world


func _drive_queries(p_fields: NavigationFieldSystemScript, p_world: WorldGridScript, p_rng: RandomNumberGenerator, p_count: int) -> void:
	var capacities: Array[float] = [0.0, 0.2, 0.5, 0.8, 1.0, 0.33]
	for query_index in range(p_count):
		var cell: Vector2i = Vector2i(p_rng.randi_range(-1, p_world.width), p_rng.randi_range(-1, p_world.height))
		var kind: int = p_rng.randi_range(-1, 3)
		var capacity: float = capacities[p_rng.randi_range(0, capacities.size() - 1)]
		_feed(p_fields.query_next_step(kind, cell, capacity))
		if bool(p_fields.query_next_step(kind, cell, capacity).get("ok", false)):
			_ok_results += 1
		_feed(p_fields.get_distance(kind, cell, capacity))
		if query_index % 4 == 0:
			_feed(p_fields.query_food_step(cell, capacity))
		if query_index % 5 == 0:
			var target: Vector2i = Vector2i(p_rng.randi_range(-1, p_world.width), p_rng.randi_range(-1, p_world.height))
			_feed(p_fields.query_next_step_to_target(cell, target, capacity, p_rng.randi_range(-1, 80)))
			_feed(p_fields.get_last_target_search_expansions())
		if query_index % 11 == 0:
			_feed(p_fields.trace_path(p_rng.randi_range(0, 2), cell, capacity, 60))
		_feed(p_fields.query_next_direction(kind, cell, capacity))
		_feed(p_fields.get_next_cell(kind, cell, capacity))
		_feed(p_fields.get_last_query_neighbor_visits())


func _navigation_digest() -> String:
	_begin()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 24681357
	for world_seed in [11, 303, 4242]:
		var world: WorldGridScript = _lake_world(world_seed)
		var fields: NavigationFieldSystemScript = NavigationFieldSystemScript.new(world)
		_feed(fields.is_invalidated())
		_feed(fields.rebuild())
		_feed(fields.get_capacity_bands())
		_feed(_strip_time(fields.get_cache_profile()))
		_feed(fields.is_cache_signature_current())
		_feed(fields.get_navigation_signature())
		_feed(fields.get_world_signature())
		_drive_queries(fields, world, rng, 260)
		_feed(_strip_time(fields.get_cache_profile()))
		_poke_food(world, rng.randi_range(5, 30), rng.randi_range(5, 30), 4.0)
		_feed(fields.rebuild_if_stale())
		_drive_queries(fields, world, rng, 60)
		_feed(fields.rebuild_if_stale(true))
		_poke_water(world, 20, 20, 90.0)
		_feed(fields.is_cache_signature_current())
		_feed(fields.rebuild_if_stale(true))
		_feed(fields.rebuild_category(1))
		_feed(fields.has_field(0))
		_feed(fields.has_field(3))
		_drive_queries(fields, world, rng, 60)
		_feed(_strip_time(fields.get_cache_profile()))
		fields.reset_query_counters()
		fields.invalidate()
		_feed(fields.is_invalidated())
		_feed(fields.query_next_step(1, Vector2i(10, 10), 0.0))
		_feed(_strip_time(fields.get_cache_profile()))
		for kind in range(-1, 4):
			_feed(fields.destination_kind_name(kind))
	var empty_fields: NavigationFieldSystemScript = NavigationFieldSystemScript.new()
	_feed(empty_fields.rebuild())
	_feed(empty_fields.query_next_step(0, Vector2i(1, 1), 0.0))
	_feed(empty_fields.query_next_step_to_target(Vector2i(1, 1), Vector2i(2, 2)))
	_feed(empty_fields.trace_path(0, Vector2i(1, 1)))
	return _end()


func _navigation_base_band_digest() -> String:
	_begin()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 13572468
	for world_seed in [11, 303]:
		var world: WorldGridScript = _lake_world(world_seed)
		var fields: NavigationFieldSystemScript = NavigationFieldSystemScript.new(world)
		fields.set_base_capacity_band_only(true)
		_feed(fields.rebuild())
		_feed(fields.get_capacity_bands())
		_drive_queries(fields, world, rng, 300)
		_feed(_strip_time(fields.get_cache_profile()))
		_poke_food(world, 12, 12, 4.0)
		_poke_water(world, 14, 14, 70.0)
		_drive_queries(fields, world, rng, 120)
		_feed(_strip_time(fields.get_cache_profile()))
	return _end()


func _simulation_digest() -> String:
	_begin()
	var core: SimulationCoreScript = SimulationCoreScript.new(4242, 48, 48, 80, 100, "temperate", 180.0)
	for batch in range(6):
		for _step in range(50):
			core.advance(core.clock.step_size)
		_feed(core.creatures.territory_system.capture_state())
		_feed(_strip_time(core.creatures.get_navigation_cache_profile()))
		var positions: Array = []
		for creature: CreatureState in core.creatures.creatures:
			positions.append([creature.id, creature.position, creature.energy])
		_feed(positions)
	return _end()
