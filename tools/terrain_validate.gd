extends SceneTree

const WorldGridScript = preload("res://src/world/world_grid.gd")
const DayCycleScript = preload("res://src/environment/day_cycle.gd")
const TerrainChunkScript = preload("res://src/world3d/terrain_chunk.gd")
const WorldTerrain3DScript = preload("res://src/world3d/world_terrain_3d.gd")

var failures: int = 0
var passes: int = 0
var distinct_maps: Dictionary = {}

func _initialize() -> void:
	_run()

func _run() -> void:
	print("EVOWORLD_TERRAIN_VALIDATION")
	_sweep_seeds(1, 201)
	_validate_chunks()
	_validate_day_cycle()
	print(
		"EVOWORLD_TERRAIN_VALIDATION_RESULT passes=%d failures=%d distinct_maps=%d"
		% [passes, failures, distinct_maps.size()]
	)
	quit(1 if failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		passes += 1
	else:
		push_error("FAIL: " + p_label)
		failures += 1

func _sweep_seeds(p_first_seed: int, p_last_seed_exclusive: int) -> void:
	for seed in range(p_first_seed, p_last_seed_exclusive):
		var world_one: WorldGridScript = WorldGridScript.new(32, 32, seed, "temperate")
		var world_two: WorldGridScript = WorldGridScript.new(32, 32, seed, "temperate")

		_check(_packed_bytes_equal(world_one.terrain, world_two.terrain), "seed %d terrain determinism" % seed)
		_check(_packed_float_equal(world_one.height_field, world_two.height_field), "seed %d height determinism" % seed)
		_check(_packed_float_equal(world_one.moisture, world_two.moisture), "seed %d moisture determinism" % seed)
		_check(_packed_float_equal(world_one.temperature, world_two.temperature), "seed %d temperature determinism" % seed)
		_check(_packed_float_equal(world_one.capacity, world_two.capacity), "seed %d capacity determinism" % seed)
		_check(_packed_float_equal(world_one.food, world_two.food), "seed %d food determinism" % seed)
		_check(_packed_float_equal(world_one.water, world_two.water), "seed %d water determinism" % seed)

		var counts: Dictionary = {
			"ocean": 0,
			"beach": 0,
			"grass": 0,
			"forest": 0,
			"dryland": 0,
			"freshwater": 0,
		}
		var forest_capacity: float = 0.0
		var grass_capacity: float = 0.0
		var forest_count: int = 0
		var grass_count: int = 0

		var border_valid: bool = true
		var finite_fields: bool = true
		var resource_bounds: bool = true

		for i in range(world_one.terrain.size()):
			var terrain_value: int = world_one.get_terrain(i)
			match terrain_value:
				WorldGridScript.TerrainType.OCEAN:
					counts["ocean"] = int(counts["ocean"]) + 1
				WorldGridScript.TerrainType.BEACH:
					counts["beach"] = int(counts["beach"]) + 1
				WorldGridScript.TerrainType.GRASS:
					counts["grass"] = int(counts["grass"]) + 1
					grass_capacity += world_one.capacity[i]
					grass_count += 1
				WorldGridScript.TerrainType.FOREST:
					counts["forest"] = int(counts["forest"]) + 1
					forest_capacity += world_one.capacity[i]
					forest_count += 1
				WorldGridScript.TerrainType.DRYLAND:
					counts["dryland"] = int(counts["dryland"]) + 1
				WorldGridScript.TerrainType.FRESH_WATER:
					counts["freshwater"] = int(counts["freshwater"]) + 1

			if not is_finite(world_one.height_field[i]) or not is_finite(world_one.moisture[i]) or not is_finite(world_one.temperature[i]):
				finite_fields = false
			if world_one.height_field[i] < -1.0 or world_one.height_field[i] > 1.0:
				finite_fields = false
			if world_one.capacity[i] < 0.0 or world_one.food[i] < -0.0001 or world_one.food[i] > world_one.capacity[i] + 0.0001:
				resource_bounds = false
			if terrain_value == WorldGridScript.TerrainType.OCEAN or terrain_value == WorldGridScript.TerrainType.FRESH_WATER:
				if world_one.capacity[i] != 0.0 or world_one.food[i] != 0.0:
					resource_bounds = false

		for y in range(world_one.height):
			for x in [0, world_one.width - 1]:
				if world_one.get_terrain_at(x, y) != WorldGridScript.TerrainType.OCEAN:
					border_valid = false
			for x in range(world_one.width):
				if y == 0 or y == world_one.height - 1:
					if world_one.get_terrain_at(x, y) != WorldGridScript.TerrainType.OCEAN:
						border_valid = false

		_check(border_valid, "seed %d ocean borders" % seed)
		_check(finite_fields, "seed %d finite terrain fields" % seed)
		_check(resource_bounds, "seed %d resource bounds" % seed)
		_check(int(counts["ocean"]) > 0, "seed %d has ocean" % seed)
		_check(int(counts["beach"]) > 0, "seed %d has beach" % seed)
		_check(int(counts["grass"]) > 0, "seed %d has grass" % seed)
		_check(int(counts["forest"]) > 0, "seed %d has forest" % seed)
		_check(int(counts["dryland"]) > 0, "seed %d has dryland" % seed)
		_check(int(counts["freshwater"]) > 0, "seed %d has freshwater" % seed)

		if forest_count > 0 and grass_count > 0:
			var forest_average: float = forest_capacity / float(forest_count)
			var grass_average: float = grass_capacity / float(grass_count)
			_check(forest_average > grass_average, "seed %d forest capacity exceeds grass" % seed)

		var digest: int = _world_digest(world_one)
		distinct_maps[digest] = true

func _validate_chunks() -> void:
	var world_one: WorldGridScript = WorldGridScript.new(32, 32, 4242, "temperate")
	var world_two: WorldGridScript = WorldGridScript.new(32, 32, 4242, "temperate")
	var chunk_one: TerrainChunkScript = TerrainChunkScript.new()
	var chunk_two: TerrainChunkScript = TerrainChunkScript.new()

	chunk_one.build(world_one, 0, 0, 8, 8, 1.0, 1.0)
	chunk_two.build(world_two, 0, 0, 8, 8, 1.0, 1.0)

	_check(chunk_one.get_triangle_count() == 128, "chunk builds 128 triangles")
	_check(chunk_one.get_vertex_count() == 384, "chunk builds explicit low-poly vertices")
	_check(chunk_one.is_valid(world_one), "chunk triangles are non-degenerate")
	_check(_packed_vector_equal(chunk_one.vertices, chunk_two.vertices), "chunk vertices are deterministic")
	_check(_packed_vector_equal(chunk_one.normals, chunk_two.normals), "chunk normals are deterministic")
	_check(_packed_color_equal(chunk_one.colors, chunk_two.colors), "chunk colors are deterministic")
	_check(_packed_int_equal(chunk_one.indices, chunk_two.indices), "chunk indices are deterministic")

	var mesh: ArrayMesh = chunk_one.build_mesh()
	_check(mesh.get_surface_count() == 1, "chunk creates one mesh surface")

	var cycle: DayCycleScript = DayCycleScript.new(4242, 180.0)
	var terrain_3d: WorldTerrain3DScript = WorldTerrain3DScript.new(8, 1.0, 1.0)
	terrain_3d.build(world_one, cycle)
	_check(terrain_3d.get_chunk_count() == 16, "32x32 world uses 16 chunks")
	_check(terrain_3d.get_surface_triangle_count() == 2048, "chunked world has 2048 triangles")
	var mapped_position: Vector2 = terrain_3d.world_to_map(terrain_3d.map_to_world(Vector2(0.5, 0.5)))
	_check(
		absf(mapped_position.x - 0.5) < 0.001 and absf(mapped_position.y - 0.5) < 0.001,
		"world-to-map grid mapping is reversible"
	)
	terrain_3d.free()

	var terrain_shader: Shader = load("res://src/world3d/ps1_terrain.gdshader") as Shader
	_check(terrain_shader != null, "PS1 terrain shader loads")
	if terrain_shader != null:
		var uniforms: Array = terrain_shader.get_shader_uniform_list()
		_check(uniforms.size() >= 5, "PS1 terrain shader exposes runtime uniforms")

func _validate_day_cycle() -> void:
	var cycle: DayCycleScript = DayCycleScript.new(4242, 180.0)
	cycle.elapsed_seconds = 179.9
	cycle.step(0.2)
	_check(cycle.phase >= 0.0 and cycle.phase < 1.0, "day cycle wraps")
	_check(cycle.get_daylight() >= 0.12, "day cycle keeps minimum night light")

func _world_digest(p_world: WorldGridScript) -> int:
	var digest: int = p_world.seed & 0x7FFFFFFF
	for i in range(p_world.terrain.size()):
		digest = (digest * 1103515245 + int(p_world.terrain[i]) * 12345 + i * 1013) & 0x7FFFFFFF
		digest = (digest + floori(p_world.height_field[i] * 1000.0) * 97) & 0x7FFFFFFF
		digest = (digest + floori(p_world.capacity[i] * 100.0) * 193) & 0x7FFFFFFF
	return digest

func _packed_bytes_equal(p_a: PackedByteArray, p_b: PackedByteArray) -> bool:
	if p_a.size() != p_b.size():
		return false
	for i in range(p_a.size()):
		if p_a[i] != p_b[i]:
			return false
	return true

func _packed_float_equal(p_a: PackedFloat32Array, p_b: PackedFloat32Array) -> bool:
	if p_a.size() != p_b.size():
		return false
	for i in range(p_a.size()):
		if p_a[i] != p_b[i]:
			return false
	return true

func _packed_vector_equal(p_a: PackedVector3Array, p_b: PackedVector3Array) -> bool:
	if p_a.size() != p_b.size():
		return false
	for i in range(p_a.size()):
		if p_a[i] != p_b[i]:
			return false
	return true

func _packed_color_equal(p_a: PackedColorArray, p_b: PackedColorArray) -> bool:
	if p_a.size() != p_b.size():
		return false
	for i in range(p_a.size()):
		if p_a[i] != p_b[i]:
			return false
	return true

func _packed_int_equal(p_a: PackedInt32Array, p_b: PackedInt32Array) -> bool:
	if p_a.size() != p_b.size():
		return false
	for i in range(p_a.size()):
		if p_a[i] != p_b[i]:
			return false
	return true
