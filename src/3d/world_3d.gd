extends Node3D

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const TerrainShader = preload("res://src/shaders/water.gdshader")
const VegetationShader = preload("res://src/shaders/vegetation.gdshader")
const CreatureShader = preload("res://src/shaders/creature.gdshader")

const HABITAT_NONE: int = -1
const HABITAT_GRASS: int = 0
const HABITAT_BUSH: int = 1
const HABITAT_TREE: int = 2
const HABITAT_FOOD: int = 3
const HABITAT_DRY: int = 4

@export var cell_size: float = 2.0
@export var max_creature_instances: int = 1000
@export var max_habitat_instances: int = 560
@export var creature_update_interval: float = 0.10
@export var resource_update_interval: float = 1.00

var _world: WorldGridScript = null
var _creatures: CreatureSystemScript = null
var _seed: int = 4242
var _environment_built: bool = false
var _creature_update_timer: float = 0.0
var _resource_update_timer: float = 0.0
var _terrain_mesh_instance: MeshInstance3D = null
var _creature_multimesh_instance: MultiMeshInstance3D = null
var _resource_multimesh_instance: MultiMeshInstance3D = null
var _selection_marker: MeshInstance3D = null
var _selected_creature_id: int = -1
var _visual_cell_height: PackedFloat32Array = PackedFloat32Array()


func configure(
	p_world: WorldGridScript,
	p_creatures: CreatureSystemScript,
	p_seed: int = 4242,
	p_cell_size: float = 2.0
) -> void:
	if p_world == null or p_creatures == null:
		return

	_world = p_world
	_creatures = p_creatures
	_seed = p_seed
	cell_size = maxf(p_cell_size, 0.001)

	if not _environment_built:
		_build_environment()

	_build_terrain()
	_build_resources()
	_build_creatures()
	update_resources()
	update_creatures()


func dispose() -> void:
	_world = null
	_creatures = null
	_terrain_mesh_instance = null
	_creature_multimesh_instance = null
	_resource_multimesh_instance = null
	_selection_marker = null
	_visual_cell_height = PackedFloat32Array()
	for child in get_children():
		child.free()
	_environment_built = false


func _process(delta: float) -> void:
	if _world == null or _creatures == null:
		return

	_creature_update_timer -= delta
	if _creature_update_timer <= 0.0:
		_creature_update_timer = creature_update_interval
		update_creatures()

	_resource_update_timer -= delta
	if _resource_update_timer <= 0.0:
		_resource_update_timer = resource_update_interval
		update_resources()


func world_to_3d(p_grid_position: Vector2) -> Vector3:
	if _world == null:
		return Vector3.ZERO

	var grid_x: float = clampf(p_grid_position.x, 0.0, float(_world.width))
	var grid_z: float = clampf(p_grid_position.y, 0.0, float(_world.height))
	var cell_x: int = clampi(floori(grid_x), 0, maxi(_world.width - 1, 0))
	var cell_z: int = clampi(floori(grid_z), 0, maxi(_world.height - 1, 0))
	var world_y: float = _cached_height_for_cell(cell_x, cell_z) + 0.55
	return Vector3(grid_x * cell_size, world_y, grid_z * cell_size)


func screen_to_grid(p_camera: Camera3D, p_screen_position: Vector2) -> Vector2i:
	if p_camera == null or not p_camera.is_inside_tree():
		return Vector2i(-1, -1)

	var origin: Vector3 = p_camera.project_ray_origin(p_screen_position)
	var direction: Vector3 = p_camera.project_ray_normal(p_screen_position)
	return ray_to_grid(origin, direction, p_camera.far)

func ray_to_grid(
	p_origin: Vector3,
	p_direction: Vector3,
	p_far: float = 500.0
) -> Vector2i:
	var origin: Vector3 = p_origin
	var direction: Vector3 = p_direction.normalized()
	if absf(direction.y) < 0.0001:
		return Vector2i(-1, -1)

	var low_distance: float = 0.0
	var high_distance: float = (-2.0 - origin.y) / direction.y
	if high_distance < 0.0:
		high_distance = p_far
	high_distance = clampf(high_distance, 0.001, maxf(p_far, 0.001))

	var low_height_error: float = _ray_height_error(origin, direction, low_distance)
	var high_height_error: float = _ray_height_error(origin, direction, high_distance)
	if low_height_error < 0.0 and high_height_error < 0.0:
		return Vector2i(-1, -1)
	if low_height_error > 0.0 and high_height_error > 0.0:
		return Vector2i(-1, -1)

	var distance: float = high_distance
	for i in range(18):
		var middle: float = (low_distance + high_distance) * 0.5
		var middle_error: float = _ray_height_error(origin, direction, middle)
		if middle_error > 0.0:
			low_distance = middle
		else:
			high_distance = middle
		distance = (low_distance + high_distance) * 0.5

	var hit: Vector3 = origin + direction * distance
	var grid: Vector2i = Vector2i(
		floori(hit.x / cell_size),
		floori(hit.z / cell_size)
	)
	if _world == null or not _world.in_bounds(grid.x, grid.y):
		return Vector2i(-1, -1)
	return grid

func _ray_height_error(
	p_origin: Vector3,
	p_direction: Vector3,
	p_distance: float
) -> float:
	var hit: Vector3 = p_origin + p_direction * p_distance
	var grid_position: Vector2 = Vector2(hit.x / cell_size, hit.z / cell_size)
	return hit.y - _height_at_grid_position(grid_position)


func set_selected_id(p_creature_id: int) -> void:
	_selected_creature_id = p_creature_id
	_update_selection_marker()


func refresh_terrain() -> void:
	if _world != null:
		_build_terrain()


func update_resources() -> void:
	if _world == null or _resource_multimesh_instance == null:
		return

	var multimesh: MultiMesh = _resource_multimesh_instance.multimesh
	if multimesh == null:
		return

	var eligible_count: int = 0
	for y in range(_world.height):
		for x in range(_world.width):
			if _habitat_kind(x, y) >= 0:
				eligible_count += 1

	var keep_ratio: float = 1.0
	if eligible_count > max_habitat_instances:
		keep_ratio = float(max_habitat_instances) / float(maxi(eligible_count, 1))

	var count: int = 0
	for y in range(_world.height):
		for x in range(_world.width):
			if count >= max_habitat_instances:
				break
			if _habitat_kind(x, y) < 0:
				continue
			if _hash_unit(x, y, 0x42F58D7B) <= keep_ratio:
				count += 1
		if count >= max_habitat_instances:
			break

	multimesh.instance_count = count
	multimesh.visible_instance_count = count

	var instance_index: int = 0
	for y in range(_world.height):
		for x in range(_world.width):
			if instance_index >= count:
				break

			var kind: int = _habitat_kind(x, y)
			if kind < 0 or _hash_unit(x, y, 0x42F58D7B) > keep_ratio:
				continue

			var jitter_x: float = (_hash_unit(x, y, 0x18B73D4F) - 0.5) * 0.48
			var jitter_z: float = (_hash_unit(x, y, 0x62A95B31) - 0.5) * 0.48
			var grid_position: Vector2 = Vector2(
				float(x) + 0.5 + jitter_x,
				float(y) + 0.5 + jitter_z
			)
			var ground_height: float = _height_at_grid_position(grid_position)
			var yaw: float = _hash_unit(x, y, 0x3C6EF372) * TAU
			var scale: Vector3 = _habitat_scale(kind, x, y)
			var basis: Basis = (
				Basis.IDENTITY
				.rotated(Vector3.UP, yaw)
				.scaled(scale)
			)
			multimesh.set_instance_transform(
				instance_index,
				Transform3D(
					basis,
					Vector3(
						grid_position.x * cell_size,
						ground_height + 0.035,
						grid_position.y * cell_size
					)
				)
			)
			multimesh.set_instance_color(
				instance_index,
				_habitat_color(kind, x, y)
			)
			instance_index += 1


func update_creatures() -> void:
	if _world == null or _creatures == null or _creature_multimesh_instance == null:
		return

	var multimesh: MultiMesh = _creature_multimesh_instance.multimesh
	if multimesh == null:
		return

	var count: int = 0
	for creature in _creatures.creatures:
		if creature.alive:
			count += 1
			if count >= max_creature_instances:
				break

	multimesh.instance_count = count
	multimesh.visible_instance_count = count

	var instance_index: int = 0
	for creature: CreatureStateScript in _creatures.creatures:
		if instance_index >= count:
			break
		if not creature.alive:
			continue

		var grid_x: float = clampf(creature.position.x, 0.0, float(_world.width))
		var grid_z: float = clampf(creature.position.y, 0.0, float(_world.height))
		var ground_height: float = _cached_height_for_cell(
			floori(grid_x),
			floori(grid_z)
		)
		var world_position: Vector3 = Vector3(
			grid_x * cell_size,
			ground_height + 0.045,
			grid_z * cell_size
		)

		var yaw: float = 0.0
		if creature.last_movement.length_squared() > 0.0001:
			yaw = atan2(creature.last_movement.x, creature.last_movement.y)

		var size_variation: float = 0.72 + _hash_unit(creature.id, creature.generation, 0x71C0FFEE) * 0.10
		var basis: Basis = (
			Basis.IDENTITY
			.rotated(Vector3.UP, yaw)
			.scaled(Vector3(size_variation, size_variation, size_variation))
		)
		multimesh.set_instance_transform(
			instance_index,
			Transform3D(basis, world_position)
		)
		multimesh.set_instance_color(instance_index, _creature_color(creature))
		instance_index += 1
	_update_selection_marker()


func _build_environment() -> void:
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.name = "LowPolyEnvironment"

	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.60, 0.80, 0.86)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.42, 0.58, 0.66)
	environment.ambient_light_energy = 0.48
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color(0.58, 0.76, 0.82)
	environment.fog_light_energy = 0.38
	environment.fog_depth_begin = 154.0
	environment.fog_depth_end = 310.0
	environment.fog_depth_curve = 1.75
	environment.fog_sky_affect = 0.0
	world_environment.environment = environment
	add_child(world_environment)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "LowPolySun"
	sun.light_color = Color(1.0, 0.92, 0.76)
	sun.light_energy = 1.78
	sun.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	sun.shadow_enabled = false
	add_child(sun)

	var marker_mesh: TorusMesh = TorusMesh.new()
	marker_mesh.inner_radius = 0.46
	marker_mesh.outer_radius = 0.58
	marker_mesh.rings = 12
	marker_mesh.ring_segments = 4

	var marker_material: StandardMaterial3D = StandardMaterial3D.new()
	marker_material.albedo_color = Color(0.54, 0.98, 0.84)
	marker_material.emission_enabled = true
	marker_material.emission = Color(0.30, 0.96, 0.77)
	marker_material.emission_energy_multiplier = 0.72
	marker_material.roughness = 0.55
	marker_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_selection_marker = MeshInstance3D.new()
	_selection_marker.name = "SelectedCreatureMarker"
	_selection_marker.mesh = marker_mesh
	_selection_marker.material_override = marker_material
	_selection_marker.visible = false
	add_child(_selection_marker)

	_environment_built = true


func _update_selection_marker() -> void:
	if _selection_marker == null or _world == null or _creatures == null:
		return

	if _selected_creature_id < 0:
		_selection_marker.visible = false
		return

	for creature in _creatures.creatures:
		if not creature.alive or creature.id != _selected_creature_id:
			continue
		var selected_position: Vector3 = world_to_3d(creature.position)
		_selection_marker.position = selected_position - Vector3(0.0, 0.52, 0.0)
		_selection_marker.visible = true
		return

	_selected_creature_id = -1
	_selection_marker.visible = false


func _build_terrain() -> void:
	if _world == null:
		return
	_rebuild_height_cache()

	if is_instance_valid(_terrain_mesh_instance):
		_terrain_mesh_instance.free()

	var corner_width: int = _world.width + 1
	var corner_height: int = _world.height + 1
	var corner_positions: PackedVector3Array = PackedVector3Array()
	var corner_normals: PackedVector3Array = PackedVector3Array()
	var corner_colors: PackedColorArray = PackedColorArray()
	var corner_uvs: PackedVector2Array = PackedVector2Array()
	corner_positions.resize(corner_width * corner_height)
	corner_normals.resize(corner_width * corner_height)
	corner_colors.resize(corner_width * corner_height)
	corner_uvs.resize(corner_width * corner_height)

	for y in range(corner_height):
		for x in range(corner_width):
			var corner_index: int = y * corner_width + x
			corner_positions[corner_index] = _terrain_corner_position(x, y)
			corner_colors[corner_index] = _terrain_corner_color(x, y)
			corner_uvs[corner_index] = Vector2(
				float(x) / float(maxi(_world.width, 1)),
				float(y) / float(maxi(_world.height, 1))
			)

	for y in range(corner_height):
		for x in range(corner_width):
			var corner_index: int = y * corner_width + x
			var left_index: int = y * corner_width + maxi(x - 1, 0)
			var right_index: int = y * corner_width + mini(x + 1, _world.width)
			var top_index: int = maxi(y - 1, 0) * corner_width + x
			var bottom_index: int = mini(y + 1, _world.height) * corner_width + x
			var tangent_x: Vector3 = corner_positions[right_index] - corner_positions[left_index]
			var tangent_z: Vector3 = corner_positions[bottom_index] - corner_positions[top_index]
			var normal: Vector3 = tangent_z.cross(tangent_x).normalized()
			if normal.y < 0.0:
				normal = -normal
			corner_normals[corner_index] = normal

	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var uvs: PackedVector2Array = PackedVector2Array()

	for y in range(_world.height):
		for x in range(_world.width):
			var top_left_index: int = y * corner_width + x
			var bottom_left_index: int = (y + 1) * corner_width + x
			var bottom_right_index: int = (y + 1) * corner_width + x + 1
			var top_right_index: int = y * corner_width + x + 1

			_add_smooth_terrain_triangle(
				corner_positions[top_left_index],
				corner_positions[bottom_left_index],
				corner_positions[bottom_right_index],
				corner_normals[top_left_index],
				corner_normals[bottom_left_index],
				corner_normals[bottom_right_index],
				corner_colors[top_left_index],
				corner_colors[bottom_left_index],
				corner_colors[bottom_right_index],
				corner_uvs[top_left_index],
				corner_uvs[bottom_left_index],
				corner_uvs[bottom_right_index],
				vertices,
				normals,
				colors,
				uvs
			)
			_add_smooth_terrain_triangle(
				corner_positions[top_left_index],
				corner_positions[bottom_right_index],
				corner_positions[top_right_index],
				corner_normals[top_left_index],
				corner_normals[bottom_right_index],
				corner_normals[top_right_index],
				corner_colors[top_left_index],
				corner_colors[bottom_right_index],
				corner_colors[top_right_index],
				corner_uvs[top_left_index],
				corner_uvs[bottom_right_index],
				corner_uvs[top_right_index],
				vertices,
				normals,
				colors,
				uvs
			)

	_add_terrain_skirt(
		corner_positions,
		corner_uvs,
		corner_width,
		vertices,
		normals,
		colors,
		uvs
	)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs

	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = TerrainShader
	material.set_shader_parameter("deep_color", Color(0.018, 0.16, 0.30, 1.0))
	material.set_shader_parameter("shallow_color", Color(0.08, 0.58, 0.72, 1.0))
	material.set_shader_parameter("foam_color", Color(0.80, 0.95, 0.88, 1.0))

	_terrain_mesh_instance = MeshInstance3D.new()
	_terrain_mesh_instance.name = "ContinuousEcologicalGrid"
	_terrain_mesh_instance.mesh = mesh
	_terrain_mesh_instance.material_override = material
	_terrain_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_terrain_mesh_instance)

func _rebuild_height_cache() -> void:
	if _world == null:
		return
	_visual_cell_height.resize(_world.width * _world.height)
	for y in range(_world.height):
		for x in range(_world.width):
			_visual_cell_height[y * _world.width + x] = _height_for_cell(x, y)

func _cached_height_for_cell(p_x: int, p_y: int) -> float:
	if _world == null:
		return 0.0
	var x: int = clampi(p_x, 0, maxi(_world.width - 1, 0))
	var y: int = clampi(p_y, 0, maxi(_world.height - 1, 0))
	var index: int = y * _world.width + x
	if index < 0 or index >= _visual_cell_height.size():
		return _height_for_cell(x, y)
	return _visual_cell_height[index]


func _build_resources() -> void:
	if is_instance_valid(_resource_multimesh_instance):
		_resource_multimesh_instance.free()

	var habitat_mesh: ArrayMesh = _create_habitat_mesh()
	var habitat_material: ShaderMaterial = ShaderMaterial.new()
	habitat_material.shader = VegetationShader
	habitat_material.set_shader_parameter("sway_strength", 0.042)
	habitat_material.set_shader_parameter("sway_speed", 1.15)

	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.instance_count = 0
	multimesh.visible_instance_count = 0
	multimesh.mesh = habitat_mesh

	_resource_multimesh_instance = MultiMeshInstance3D.new()
	_resource_multimesh_instance.name = "RenewableFoodInstances"
	_resource_multimesh_instance.multimesh = multimesh
	_resource_multimesh_instance.material_override = habitat_material
	_resource_multimesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_resource_multimesh_instance)


func _build_creatures() -> void:
	if is_instance_valid(_creature_multimesh_instance):
		_creature_multimesh_instance.free()

	var creature_material: ShaderMaterial = ShaderMaterial.new()
	creature_material.shader = CreatureShader

	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.instance_count = 0
	multimesh.visible_instance_count = 0
	multimesh.mesh = _create_creature_mesh()

	_creature_multimesh_instance = MultiMeshInstance3D.new()
	_creature_multimesh_instance.name = "CreatureInstances"
	_creature_multimesh_instance.multimesh = multimesh
	_creature_multimesh_instance.material_override = creature_material
	_creature_multimesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_creature_multimesh_instance)


func _terrain_corner_position(p_x: int, p_y: int) -> Vector3:
	var jitter_x: float = 0.0
	var jitter_z: float = 0.0
	if p_x > 0 and p_x < _world.width:
		jitter_x = (_hash_unit(p_x, p_y, 0x67D2B48B) - 0.5) * 0.18
	if p_y > 0 and p_y < _world.height:
		jitter_z = (_hash_unit(p_x, p_y, 0x2A4C91E7) - 0.5) * 0.18

	var grid_position: Vector2 = Vector2(
		float(p_x) + jitter_x,
		float(p_y) + jitter_z
	)
	var sample_offset: float = 0.24
	var sampled_height: float = 0.0
	sampled_height += _height_at_grid_position(grid_position + Vector2(-sample_offset, -sample_offset))
	sampled_height += _height_at_grid_position(grid_position + Vector2(sample_offset, -sample_offset))
	sampled_height += _height_at_grid_position(grid_position + Vector2(-sample_offset, sample_offset))
	sampled_height += _height_at_grid_position(grid_position + Vector2(sample_offset, sample_offset))
	return Vector3(
		grid_position.x * cell_size,
		sampled_height * 0.25,
		grid_position.y * cell_size
	)


func _terrain_corner_color(p_x: int, p_y: int) -> Color:
	var land_color: Color = Color.BLACK
	var water_color: Color = Color.BLACK
	var land_count: int = 0
	var water_count: int = 0

	for offset_y in range(-1, 1):
		for offset_x in range(-1, 1):
			var cell_x: int = p_x + offset_x
			var cell_y: int = p_y + offset_y
			if not _world.in_bounds(cell_x, cell_y):
				continue

			var terrain_type: int = _world.get_terrain_at(cell_x, cell_y)
			var terrain_color: Color = _terrain_color(terrain_type)
			if terrain_type == WorldGridScript.TerrainType.OCEAN or terrain_type == WorldGridScript.TerrainType.FRESH_WATER:
				water_color += terrain_color
				water_count += 1
			else:
				land_color += terrain_color
				land_count += 1

	var total_count: int = land_count + water_count
	if total_count == 0:
		return Color(0.08, 0.28, 0.42, 1.0)

	var wetness: float = float(water_count) / float(total_count)
	var blended_color: Color
	if land_count > 0:
		blended_color = land_color / float(land_count)
		if water_count > 0:
			blended_color = blended_color.lerp(_terrain_color(WorldGridScript.TerrainType.BEACH), 0.32)
	else:
		blended_color = water_color / float(maxi(water_count, 1))

	var broad_variation: float = (
		_smooth_noise2d(
			float(p_x) * 0.085,
			float(p_y) * 0.085,
			0x7A1C93E5
		)
		- 0.5
	)
	var variation: float = 0.97 + broad_variation * 0.20
	return Color(
		blended_color.r * variation,
		blended_color.g * variation,
		blended_color.b * variation,
		wetness
	)


func _add_terrain_skirt(
	p_corner_positions: PackedVector3Array,
	p_corner_uvs: PackedVector2Array,
	p_corner_width: int,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uvs: PackedVector2Array
) -> void:
	var bottom_drop: float = 0.52
	var side_color: Color = Color(0.04, 0.15, 0.23, 1.0)

	_add_skirt_segment_strip(
		0,
		1,
		_world.width,
		p_corner_positions,
		p_corner_uvs,
		p_corner_width,
		bottom_drop,
		side_color,
		p_vertices,
		p_normals,
		p_colors,
		p_uvs
	)
	_add_skirt_segment_strip(
		_world.height * p_corner_width,
		_world.height * p_corner_width + 1,
		_world.width,
		p_corner_positions,
		p_corner_uvs,
		p_corner_width,
		bottom_drop,
		side_color,
		p_vertices,
		p_normals,
		p_colors,
		p_uvs
	)

	_add_skirt_column_strip(
		0,
		p_corner_width,
		_world.height,
		p_corner_positions,
		p_corner_uvs,
		p_corner_width,
		bottom_drop,
		side_color,
		p_vertices,
		p_normals,
		p_colors,
		p_uvs
	)
	_add_skirt_column_strip(
		_world.width,
		p_corner_width + _world.width,
		_world.height,
		p_corner_positions,
		p_corner_uvs,
		p_corner_width,
		bottom_drop,
		side_color,
		p_vertices,
		p_normals,
		p_colors,
		p_uvs
	)


func _add_skirt_segment_strip(
	p_first_index: int,
	p_next_index: int,
	p_count: int,
	p_corner_positions: PackedVector3Array,
	p_corner_uvs: PackedVector2Array,
	p_corner_width: int,
	p_bottom_drop: float,
	p_side_color: Color,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uvs: PackedVector2Array
) -> void:
	for i in range(p_count):
		var index_a: int = p_first_index + i
		var index_b: int = p_next_index + i
		var top_a: Vector3 = p_corner_positions[index_a]
		var top_b: Vector3 = p_corner_positions[index_b]
		_add_terrain_quad(
			top_a,
			top_b,
			top_b - Vector3(0.0, p_bottom_drop, 0.0),
			top_a - Vector3(0.0, p_bottom_drop, 0.0),
			p_side_color,
			p_side_color,
			p_corner_uvs[index_a],
			p_corner_uvs[index_b],
			p_vertices,
			p_normals,
			p_colors,
			p_uvs
		)


func _add_skirt_column_strip(
	p_first_index: int,
	p_next_index: int,
	p_count: int,
	p_corner_positions: PackedVector3Array,
	p_corner_uvs: PackedVector2Array,
	p_corner_width: int,
	p_bottom_drop: float,
	p_side_color: Color,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uvs: PackedVector2Array
) -> void:
	for i in range(p_count):
		var index_a: int = p_first_index + i * p_corner_width
		var index_b: int = p_next_index + i * p_corner_width
		var top_a: Vector3 = p_corner_positions[index_a]
		var top_b: Vector3 = p_corner_positions[index_b]
		_add_terrain_quad(
			top_b,
			top_a,
			top_a - Vector3(0.0, p_bottom_drop, 0.0),
			top_b - Vector3(0.0, p_bottom_drop, 0.0),
			p_side_color,
			p_side_color,
			p_corner_uvs[index_b],
			p_corner_uvs[index_a],
			p_vertices,
			p_normals,
			p_colors,
			p_uvs
		)


func _create_habitat_mesh() -> ArrayMesh:
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var uv2s: PackedVector2Array = PackedVector2Array()

	_add_low_poly_disc(
		Vector3(0.0, 0.012, 0.08),
		0.62,
		0.43,
		5,
		3.0,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_tapered_column(
		Vector3.ZERO,
		0.92,
		0.15,
		0.09,
		5,
		1.0,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_low_poly_ellipsoid(
		Vector3(0.0, 1.08, 0.0),
		Vector3(0.56, 0.51, 0.50),
		5,
		0.0,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_low_poly_ellipsoid(
		Vector3(-0.38, 0.91, 0.09),
		Vector3(0.34, 0.34, 0.37),
		4,
		0.0,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_low_poly_ellipsoid(
		Vector3(0.36, 0.90, -0.07),
		Vector3(0.36, 0.35, 0.37),
		4,
		0.0,
		vertices,
		normals,
		colors,
		uv2s
	)

	_add_tagged_triangle(
		Vector3(-0.35, 0.04, 0.0),
		Vector3(-0.06, 0.88, -0.03),
		Vector3(-0.51, 0.84, 0.02),
		4.0,
		Vector3.UP,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_tagged_triangle(
		Vector3(0.36, 0.04, 0.0),
		Vector3(0.52, 0.83, 0.03),
		Vector3(0.07, 0.77, -0.02),
		4.0,
		Vector3.UP,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_tagged_triangle(
		Vector3(-0.03, 0.03, -0.35),
		Vector3(0.00, 0.78, -0.49),
		Vector3(0.31, 0.70, -0.19),
		4.0,
		Vector3.UP,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_tetrahedron(
		Vector3(-0.22, 1.18, 0.31),
		0.12,
		2.0,
		vertices,
		normals,
		colors,
		uv2s
	)
	return _mesh_from_buffers(vertices, normals, colors, uv2s)


func _create_creature_mesh() -> ArrayMesh:
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var uv2s: PackedVector2Array = PackedVector2Array()

	_add_low_poly_disc(
		Vector3(0.0, 0.015, -0.02),
		0.62,
		0.86,
		6,
		5.0,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_low_poly_ellipsoid(
		Vector3(0.0, 0.50, -0.20),
		Vector3(0.40, 0.31, 0.66),
		4,
		0.0,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_low_poly_ellipsoid(
		Vector3(0.0, 0.72, 0.43),
		Vector3(0.34, 0.36, 0.36),
		4,
		1.0,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_low_poly_ellipsoid(
		Vector3(0.0, 0.61, 0.73),
		Vector3(0.24, 0.19, 0.25),
		4,
		2.0,
		vertices,
		normals,
		colors,
		uv2s
	)

	_add_tagged_triangle(
		Vector3(-0.18, 0.92, 0.42),
		Vector3(-0.31, 1.30, 0.31),
		Vector3(-0.04, 1.05, 0.55),
		3.0,
		Vector3.UP,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_tagged_triangle(
		Vector3(0.18, 0.92, 0.42),
		Vector3(0.31, 1.30, 0.31),
		Vector3(0.04, 1.05, 0.55),
		3.0,
		Vector3.UP,
		vertices,
		normals,
		colors,
		uv2s
	)

	_add_creature_leg(-0.23, 0.23, 4.0, vertices, normals, colors, uv2s)
	_add_creature_leg(0.23, 0.23, 4.0, vertices, normals, colors, uv2s)
	_add_creature_leg(-0.23, -0.51, 4.0, vertices, normals, colors, uv2s)
	_add_creature_leg(0.23, -0.51, 4.0, vertices, normals, colors, uv2s)

	_add_tagged_triangle(
		Vector3(-0.09, 0.58, -0.77),
		Vector3(0.03, 0.79, -1.10),
		Vector3(0.12, 0.60, -0.76),
		4.0,
		Vector3.UP,
		vertices,
		normals,
		colors,
		uv2s
	)

	_add_tagged_triangle(
		Vector3(-0.20, 0.79, 0.76),
		Vector3(-0.10, 0.82, 0.83),
		Vector3(-0.16, 0.68, 0.81),
		3.0,
		Vector3.FORWARD,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_tagged_triangle(
		Vector3(0.20, 0.79, 0.76),
		Vector3(0.16, 0.68, 0.81),
		Vector3(0.10, 0.82, 0.83),
		3.0,
		Vector3.FORWARD,
		vertices,
		normals,
		colors,
		uv2s
	)

	_add_tagged_triangle(
		Vector3(-0.09, 0.60, 0.97),
		Vector3(0.09, 0.60, 0.97),
		Vector3(0.0, 0.52, 1.03),
		3.0,
		Vector3.FORWARD,
		vertices,
		normals,
		colors,
		uv2s
	)

	return _mesh_from_buffers(vertices, normals, colors, uv2s)


func _add_creature_leg(
	p_x: float,
	p_z: float,
	p_role: float,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uv2s: PackedVector2Array
) -> void:
	var normal_hint: Vector3 = Vector3(p_x, 0.0, 1.0).normalized()
	_add_tagged_quad(
		Vector3(p_x - 0.075, 0.05, p_z),
		Vector3(p_x + 0.075, 0.05, p_z),
		Vector3(p_x + 0.055, 0.46, p_z + 0.01),
		Vector3(p_x - 0.055, 0.45, p_z + 0.01),
		p_role,
		normal_hint,
		p_vertices,
		p_normals,
		p_colors,
		p_uv2s
	)


func _add_low_poly_ellipsoid(
	p_center: Vector3,
	p_radii: Vector3,
	p_segments: int,
	p_role: float,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uv2s: PackedVector2Array
) -> void:
	var top: Vector3 = p_center + Vector3(0.0, p_radii.y, 0.0)
	var bottom: Vector3 = p_center - Vector3(0.0, p_radii.y, 0.0)
	for i in range(p_segments):
		var angle_a: float = float(i) / float(p_segments) * TAU
		var angle_b: float = float(i + 1) / float(p_segments) * TAU
		var point_a: Vector3 = p_center + Vector3(
			sin(angle_a) * p_radii.x,
			0.0,
			cos(angle_a) * p_radii.z
		)
		var point_b: Vector3 = p_center + Vector3(
			sin(angle_b) * p_radii.x,
			0.0,
			cos(angle_b) * p_radii.z
		)
		_add_tagged_triangle_oriented_from_center(
			top,
			point_a,
			point_b,
			p_role,
			p_center,
			p_vertices,
			p_normals,
			p_colors,
			p_uv2s
		)
		_add_tagged_triangle_oriented_from_center(
			bottom,
			point_b,
			point_a,
			p_role,
			p_center,
			p_vertices,
			p_normals,
			p_colors,
			p_uv2s
		)


func _add_tapered_column(
	p_center: Vector3,
	p_height: float,
	p_bottom_radius: float,
	p_top_radius: float,
	p_segments: int,
	p_role: float,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uv2s: PackedVector2Array
) -> void:
	var shape_center: Vector3 = p_center + Vector3.UP * p_height * 0.5
	for i in range(p_segments):
		var angle_a: float = float(i) / float(p_segments) * TAU
		var angle_b: float = float(i + 1) / float(p_segments) * TAU
		var bottom_a: Vector3 = p_center + Vector3(
			sin(angle_a) * p_bottom_radius,
			0.0,
			cos(angle_a) * p_bottom_radius
		)
		var bottom_b: Vector3 = p_center + Vector3(
			sin(angle_b) * p_bottom_radius,
			0.0,
			cos(angle_b) * p_bottom_radius
		)
		var top_a: Vector3 = p_center + Vector3(
			sin(angle_a) * p_top_radius,
			p_height,
			cos(angle_a) * p_top_radius
		)
		var top_b: Vector3 = p_center + Vector3(
			sin(angle_b) * p_top_radius,
			p_height,
			cos(angle_b) * p_top_radius
		)
		_add_tagged_quad(
			bottom_a,
			bottom_b,
			top_b,
			top_a,
			p_role,
			(
				(bottom_a - shape_center)
				+ (bottom_b - shape_center)
				+ Vector3.UP * 0.1
			).normalized(),
			p_vertices,
			p_normals,
			p_colors,
			p_uv2s
		)


func _add_low_poly_disc(
	p_center: Vector3,
	p_radius_x: float,
	p_radius_z: float,
	p_segments: int,
	p_role: float,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uv2s: PackedVector2Array
) -> void:
	for i in range(p_segments):
		var angle_a: float = float(i) / float(p_segments) * TAU
		var angle_b: float = float(i + 1) / float(p_segments) * TAU
		var point_a: Vector3 = p_center + Vector3(
			sin(angle_a) * p_radius_x,
			0.0,
			cos(angle_a) * p_radius_z
		)
		var point_b: Vector3 = p_center + Vector3(
			sin(angle_b) * p_radius_x,
			0.0,
			cos(angle_b) * p_radius_z
		)
		_add_tagged_triangle(
			p_center,
			point_a,
			point_b,
			p_role,
			Vector3.UP,
			p_vertices,
			p_normals,
			p_colors,
			p_uv2s
		)


func _add_tetrahedron(
	p_center: Vector3,
	p_radius: float,
	p_role: float,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uv2s: PackedVector2Array
) -> void:
	var top: Vector3 = p_center + Vector3.UP * p_radius
	var left: Vector3 = p_center + Vector3(-p_radius, -p_radius * 0.4, 0.0)
	var right: Vector3 = p_center + Vector3(p_radius, -p_radius * 0.4, 0.0)
	var front: Vector3 = p_center + Vector3(0.0, -p_radius * 0.4, p_radius)
	_add_tagged_triangle_oriented_from_center(top, left, right, p_role, p_center, p_vertices, p_normals, p_colors, p_uv2s)
	_add_tagged_triangle_oriented_from_center(top, right, front, p_role, p_center, p_vertices, p_normals, p_colors, p_uv2s)
	_add_tagged_triangle_oriented_from_center(top, front, left, p_role, p_center, p_vertices, p_normals, p_colors, p_uv2s)
	_add_tagged_triangle_oriented_from_center(left, front, right, p_role, p_center, p_vertices, p_normals, p_colors, p_uv2s)


func _add_tagged_quad(
	p_a: Vector3,
	p_b: Vector3,
	p_c: Vector3,
	p_d: Vector3,
	p_role: float,
	p_normal_hint: Vector3,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uv2s: PackedVector2Array
) -> void:
	_add_tagged_triangle(
		p_a,
		p_b,
		p_c,
		p_role,
		p_normal_hint,
		p_vertices,
		p_normals,
		p_colors,
		p_uv2s
	)
	_add_tagged_triangle(
		p_a,
		p_c,
		p_d,
		p_role,
		p_normal_hint,
		p_vertices,
		p_normals,
		p_colors,
		p_uv2s
	)


func _add_tagged_triangle_oriented_from_center(
	p_a: Vector3,
	p_b: Vector3,
	p_c: Vector3,
	p_role: float,
	p_center: Vector3,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uv2s: PackedVector2Array
) -> void:
	var centroid: Vector3 = (p_a + p_b + p_c) / 3.0
	_add_tagged_triangle(
		p_a,
		p_b,
		p_c,
		p_role,
		centroid - p_center,
		p_vertices,
		p_normals,
		p_colors,
		p_uv2s
	)


func _add_tagged_triangle(
	p_a: Vector3,
	p_b: Vector3,
	p_c: Vector3,
	p_role: float,
	p_normal_hint: Vector3,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uv2s: PackedVector2Array
) -> void:
	var normal: Vector3 = (p_b - p_a).cross(p_c - p_a).normalized()
	if p_normal_hint.length_squared() > 0.0 and normal.dot(p_normal_hint) < 0.0:
		normal = -normal
	p_vertices.append(p_a)
	p_vertices.append(p_b)
	p_vertices.append(p_c)
	p_normals.append(normal)
	p_normals.append(normal)
	p_normals.append(normal)
	p_colors.append(Color.WHITE)
	p_colors.append(Color.WHITE)
	p_colors.append(Color.WHITE)
	p_uv2s.append(Vector2(0.0, p_role))
	p_uv2s.append(Vector2(0.0, p_role))
	p_uv2s.append(Vector2(0.0, p_role))


func _mesh_from_buffers(
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uv2s: PackedVector2Array
) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = p_vertices
	arrays[Mesh.ARRAY_NORMAL] = p_normals
	arrays[Mesh.ARRAY_COLOR] = p_colors
	arrays[Mesh.ARRAY_TEX_UV2] = p_uv2s

	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _add_terrain_quad(
	p_a: Vector3,
	p_b: Vector3,
	p_c: Vector3,
	p_d: Vector3,
	p_color_a: Color,
	p_color_b: Color,
	p_uv_a: Vector2,
	p_uv_b: Vector2,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uvs: PackedVector2Array
) -> void:
	_add_terrain_triangle(
		p_a,
		p_b,
		p_c,
		p_color_a,
		p_color_b,
		p_color_b,
		p_uv_a,
		p_uv_b,
		p_uv_b,
		p_vertices,
		p_normals,
		p_colors,
		p_uvs
	)
	_add_terrain_triangle(
		p_a,
		p_c,
		p_d,
		p_color_a,
		p_color_b,
		p_color_a,
		p_uv_a,
		p_uv_b,
		p_uv_a,
		p_vertices,
		p_normals,
		p_colors,
		p_uvs
	)


func _add_terrain_triangle(
	p_a: Vector3,
	p_b: Vector3,
	p_c: Vector3,
	p_color_a: Color,
	p_color_b: Color,
	p_color_c: Color,
	p_uv_a: Vector2,
	p_uv_b: Vector2,
	p_uv_c: Vector2,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uvs: PackedVector2Array
) -> void:
	var normal: Vector3 = (p_b - p_a).cross(p_c - p_a).normalized()
	if normal.y < 0.0 and absf(normal.y) > absf(normal.x) + absf(normal.z):
		normal = -normal

	p_vertices.append(p_a)
	p_vertices.append(p_b)
	p_vertices.append(p_c)
	p_normals.append(normal)
	p_normals.append(normal)
	p_normals.append(normal)
	p_colors.append(p_color_a)
	p_colors.append(p_color_b)
	p_colors.append(p_color_c)
	p_uvs.append(p_uv_a)
	p_uvs.append(p_uv_b)
	p_uvs.append(p_uv_c)


func _add_smooth_terrain_triangle(
	p_a: Vector3,
	p_b: Vector3,
	p_c: Vector3,
	p_normal_a: Vector3,
	p_normal_b: Vector3,
	p_normal_c: Vector3,
	p_color_a: Color,
	p_color_b: Color,
	p_color_c: Color,
	p_uv_a: Vector2,
	p_uv_b: Vector2,
	p_uv_c: Vector2,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uvs: PackedVector2Array
) -> void:
	p_vertices.append(p_a)
	p_vertices.append(p_b)
	p_vertices.append(p_c)
	p_normals.append(p_normal_a)
	p_normals.append(p_normal_b)
	p_normals.append(p_normal_c)
	p_colors.append(p_color_a)
	p_colors.append(p_color_b)
	p_colors.append(p_color_c)
	p_uvs.append(p_uv_a)
	p_uvs.append(p_uv_b)
	p_uvs.append(p_uv_c)


func _height_for_corner(p_x: int, p_y: int) -> float:
	return _height_at_grid_position(Vector2(float(p_x), float(p_y)))


func _height_for_cell(p_x: int, p_y: int) -> float:
	return _height_at_grid_position(
		Vector2(float(p_x) + 0.5, float(p_y) + 0.5)
	)


func _height_at_grid_position(p_grid_position: Vector2) -> float:
	if _world == null:
		return 0.0

	var cell_x: int = clampi(floori(p_grid_position.x), 0, maxi(_world.width - 1, 0))
	var cell_y: int = clampi(floori(p_grid_position.y), 0, maxi(_world.height - 1, 0))
	var terrain_type: int = _world.get_terrain_at(cell_x, cell_y)
	var raw_height: float = 0.0
	if _world.has_method("get_height_at_position"):
		raw_height = _world.get_height_at_position(p_grid_position)
	var macro_noise: float = (
		_smooth_noise2d(
			p_grid_position.x * 0.072,
			p_grid_position.y * 0.072,
			0x4F1BBCDC
		)
		- 0.5
	)
	var fine_noise: float = (
		_smooth_noise2d(
			p_grid_position.x * 0.23,
			p_grid_position.y * 0.23,
			0x18D4E57B
		)
		- 0.5
	)

	match terrain_type:
		WorldGridScript.TerrainType.OCEAN:
			return -0.46 + macro_noise * 0.035
		WorldGridScript.TerrainType.FRESH_WATER:
			return -0.17 + macro_noise * 0.045
		WorldGridScript.TerrainType.BEACH:
			return 0.035 + (raw_height - 0.02) * 1.25 + macro_noise * 0.13
		WorldGridScript.TerrainType.FOREST:
			return 0.58 + (raw_height - 0.24) * 1.70 + macro_noise * 0.66 + fine_noise * 0.10
		WorldGridScript.TerrainType.DRYLAND:
			return 0.30 + (raw_height - 0.13) * 1.55 + macro_noise * 0.44 + fine_noise * 0.07
		_:
			return 0.40 + (raw_height - 0.18) * 1.65 + macro_noise * 0.50 + fine_noise * 0.08


func _terrain_color(p_terrain_type: int) -> Color:
	match p_terrain_type:
		WorldGridScript.TerrainType.OCEAN:
			return Color(0.035, 0.20, 0.34)
		WorldGridScript.TerrainType.BEACH:
			return Color(0.86, 0.72, 0.40)
		WorldGridScript.TerrainType.FOREST:
			return Color(0.14, 0.43, 0.18)
		WorldGridScript.TerrainType.DRYLAND:
			return Color(0.70, 0.49, 0.22)
		WorldGridScript.TerrainType.FRESH_WATER:
			return Color(0.045, 0.43, 0.61)
		_:
			return Color(0.38, 0.66, 0.26)


func _habitat_kind(p_x: int, p_y: int) -> int:
	var terrain_type: int = _world.get_terrain_at(p_x, p_y)
	if terrain_type == WorldGridScript.TerrainType.OCEAN or terrain_type == WorldGridScript.TerrainType.FRESH_WATER:
		return HABITAT_NONE

	var roll: float = _hash_unit(p_x, p_y, 0x57D4A3B9)
	var index: int = _world.index_at(p_x, p_y)
	var food_ratio: float = clampf(
		_world.get_food(index) / maxf(_world.get_capacity(index), 0.001),
		0.0,
		1.0
	)

	match terrain_type:
		WorldGridScript.TerrainType.FOREST:
			if food_ratio > 0.14 and roll < 0.13:
				return HABITAT_FOOD
			if roll < 0.73:
				return HABITAT_TREE
			return HABITAT_BUSH if roll < 0.92 else HABITAT_NONE
		WorldGridScript.TerrainType.GRASS:
			if food_ratio > 0.12 and roll < 0.11:
				return HABITAT_FOOD
			if roll < 0.36:
				return HABITAT_GRASS
			if roll < 0.57:
				return HABITAT_BUSH
			return HABITAT_NONE
		WorldGridScript.TerrainType.DRYLAND:
			return HABITAT_DRY if roll < 0.34 else HABITAT_NONE
		WorldGridScript.TerrainType.BEACH:
			return HABITAT_DRY if roll < 0.10 else HABITAT_NONE
		_:
			return HABITAT_GRASS


func _habitat_scale(p_kind: int, p_x: int, p_y: int) -> Vector3:
	var variation: float = 0.88 + _hash_unit(p_x, p_y, 0x13EA5D71) * 0.24
	match p_kind:
		HABITAT_GRASS:
			return Vector3(1.10, 0.50, 1.10) * variation
		HABITAT_BUSH:
			return Vector3(1.05, 0.78, 1.05) * variation
		HABITAT_TREE:
			return Vector3(0.96, 1.60, 0.96) * variation
		HABITAT_FOOD:
			return Vector3(0.94, 0.82, 0.94) * variation
		_:
			return Vector3(0.88, 0.52, 0.88) * variation


func _habitat_color(p_kind: int, p_x: int, p_y: int) -> Color:
	var variation: float = 0.88 + _hash_unit(p_x, p_y, 0xA4F13B7D) * 0.20
	var tint: Color
	match p_kind:
		HABITAT_GRASS:
			tint = Color(0.50, 0.79, 0.24)
		HABITAT_BUSH:
			tint = Color(0.20, 0.57, 0.20)
		HABITAT_TREE:
			tint = Color(0.10, 0.43, 0.16)
		HABITAT_FOOD:
			tint = Color(0.27, 0.64, 0.21)
		_:
			tint = Color(0.68, 0.52, 0.24)
	return Color(
		tint.r * variation,
		tint.g * variation,
		tint.b * variation,
		float(p_kind) / 4.0
	)


func _creature_color(p_creature) -> Color:
	var variation: float = 0.96 + _hash_unit(p_creature.id, p_creature.generation, 0x5C7A19D3) * 0.12
	var base: Color = (
		Color(0.96, 0.42, 0.15)
		if p_creature.genome.sex < 0.5
		else Color(0.20, 0.62, 0.72)
	)
	return Color(
		base.r * variation,
		base.g * variation,
		base.b * variation,
		1.0
	)


func _smooth_noise2d(p_x: float, p_y: float, p_salt: int) -> float:
	var x0: int = floori(p_x)
	var y0: int = floori(p_y)
	var tx: float = p_x - float(x0)
	var ty: float = p_y - float(y0)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)

	var top_left: float = _hash_unit(x0, y0, p_salt)
	var top_right: float = _hash_unit(x0 + 1, y0, p_salt)
	var bottom_left: float = _hash_unit(x0, y0 + 1, p_salt)
	var bottom_right: float = _hash_unit(x0 + 1, y0 + 1, p_salt)
	var top: float = lerpf(top_left, top_right, tx)
	var bottom: float = lerpf(bottom_left, bottom_right, tx)
	return lerpf(top, bottom, ty)


func _hash_unit(p_x: int, p_y: int, p_salt: int) -> float:
	var value: int = (_seed & 0x7FFFFFFF) ^ p_salt
	value = (value ^ ((p_x * 374761393) & 0x7FFFFFFF)) & 0x7FFFFFFF
	value = (value ^ ((p_y * 668265263) & 0x7FFFFFFF)) & 0x7FFFFFFF
	value = ((value * 1274126177) + 0x5F356495) & 0x7FFFFFFF
	value = (value ^ (value >> 16)) & 0x7FFFFFFF
	return float(value) / 2147483647.0
