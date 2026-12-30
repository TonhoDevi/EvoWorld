class_name WorldTerrain3D
extends Node3D

const WorldGridScript = preload("res://src/world/world_grid.gd")
const DayCycleScript = preload("res://src/environment/day_cycle.gd")
const TerrainChunkScript = preload("res://src/world3d/terrain_chunk.gd")

var chunk_size: int = 8
var cell_size: float = 1.0
var height_scale: float = 1.0
var _world: WorldGridScript = null
var _day_cycle: DayCycleScript = null
var _chunks: Dictionary[Vector2i, MeshInstance3D] = {}
var _chunk_data: Dictionary[Vector2i, TerrainChunkScript] = {}
var _terrain_material: ShaderMaterial = null

func _init(p_chunk_size: int = 8, p_cell_size: float = 1.0, p_height_scale: float = 1.0) -> void:
	chunk_size = clampi(p_chunk_size, 2, 64)
	cell_size = clampf(p_cell_size, 0.01, 100.0)
	height_scale = clampf(p_height_scale, 0.01, 100.0)

func build(p_world: WorldGridScript, p_day_cycle: DayCycleScript = null) -> void:
	_world = p_world
	_day_cycle = p_day_cycle
	_clear_chunks()
	_create_terrain_material()
	position = Vector3(
		-float(p_world.width) * cell_size * 0.5,
		0.0,
		-float(p_world.height) * cell_size * 0.5
	)

	for cy in range(ceili(float(p_world.height) / float(chunk_size))):
		for cx in range(ceili(float(p_world.width) / float(chunk_size))):
			var chunk_x0: int = cx * chunk_size
			var chunk_y0: int = cy * chunk_size
			var chunk_x1: int = mini(chunk_x0 + chunk_size, p_world.width)
			var chunk_y1: int = mini(chunk_y0 + chunk_size, p_world.height)

			var chunk_data: TerrainChunkScript = TerrainChunkScript.new()
			chunk_data.build(p_world, chunk_x0, chunk_y0, chunk_x1, chunk_y1, cell_size, height_scale)

			var chunk_mesh: MeshInstance3D = MeshInstance3D.new()
			chunk_mesh.name = "TerrainChunk_%d_%d" % [cx, cy]
			chunk_mesh.mesh = chunk_data.build_mesh()
			chunk_mesh.material_override = _terrain_material
			chunk_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(chunk_mesh)

			var key: Vector2i = Vector2i(cx, cy)
			_chunks[key] = chunk_mesh
			_chunk_data[key] = chunk_data

	if p_day_cycle != null:
		sync_day_cycle(p_day_cycle)

func sync_day_cycle(p_day_cycle: DayCycleScript) -> void:
	_day_cycle = p_day_cycle
	if _world != null:
		_world.rainfall = p_day_cycle.get_rainfall()
		_world.ambient_temperature = p_day_cycle.get_temperature()
	if _terrain_material == null:
		_create_terrain_material()
	_terrain_material.set_shader_parameter("daylight", p_day_cycle.get_daylight())
	_terrain_material.set_shader_parameter("rainfall", p_day_cycle.get_rainfall())
	_terrain_material.set_shader_parameter("temperature", p_day_cycle.get_temperature())

func get_chunk_count() -> int:
	return _chunks.size()

func get_chunk_data(p_chunk_x: int, p_chunk_y: int) -> TerrainChunkScript:
	var key: Vector2i = Vector2i(p_chunk_x, p_chunk_y)
	return _chunk_data.get(key, null)

func get_surface_triangle_count() -> int:
	var triangle_count: int = 0
	for chunk in _chunk_data.values():
		triangle_count += chunk.get_triangle_count()
	return triangle_count

func map_to_world(p_grid_position: Vector2) -> Vector3:
	if _world == null:
		return Vector3.ZERO
	var local_position: Vector3 = Vector3(
		(p_grid_position.x + 0.5) * cell_size - float(_world.width) * cell_size * 0.5,
		_world.get_height_at_position(p_grid_position) * height_scale,
		(p_grid_position.y + 0.5) * cell_size - float(_world.height) * cell_size * 0.5
	)
	return position + local_position

func world_to_map(p_world_position: Vector3) -> Vector2:
	if _world == null:
		return Vector2(-1.0, -1.0)
	var local_position: Vector3 = p_world_position - position
	var grid_x: float = (local_position.x + float(_world.width) * cell_size * 0.5) / cell_size - 0.5
	var grid_y: float = (local_position.z + float(_world.height) * cell_size * 0.5) / cell_size - 0.5
	return Vector2(grid_x, grid_y)

func get_resource_capacity_at_world_position(p_world_position: Vector3) -> float:
	var grid_position: Vector2 = world_to_map(p_world_position)
	return _world.get_resource_capacity_at_position(grid_position) if _world != null else 0.0

func _create_terrain_material() -> void:
	var shader: Shader = load("res://src/world3d/ps1_terrain.gdshader") as Shader
	if shader == null:
		push_error("PS1 terrain shader could not be loaded")
		return
	_terrain_material = ShaderMaterial.new()
	_terrain_material.shader = shader
	_terrain_material.set_shader_parameter("daylight", 1.0)
	_terrain_material.set_shader_parameter("rainfall", 1.0)
	_terrain_material.set_shader_parameter("temperature", 22.0)

func _clear_chunks() -> void:
	for child in get_children():
		if child is MeshInstance3D:
			remove_child(child)
			child.free()
	_chunks.clear()
	_chunk_data.clear()
