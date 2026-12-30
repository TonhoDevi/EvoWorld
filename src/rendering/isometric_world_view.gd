class_name IsometricWorldView
extends Node3D

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")

@export var orthographic_size: float = 68.0
@export var refresh_interval: float = 0.35
@export var lod_full_distance: float = 26.0
@export var lod_coarse_distance: float = 38.0

var _world: WorldGridScript = null
var _creatures: CreatureSystemScript = null
var _selected_id: int = -1
var daylight: float = 1.0
var _camera: Camera3D = null
var _environment: Environment = null
var _sun: DirectionalLight3D = null
var _world_root: Node3D = null
var _refresh_timer: float = 0.0
var _creature_refresh_timer: float = 0.0
var _world_hash: int = -1
var _scene_ready: bool = false
var _terrain_mesh: BoxMesh = null
var _water_plane_mesh: PlaneMesh = null
var _grass_mesh: ArrayMesh = null
var _trunk_mesh: CylinderMesh = null
var _canopy_mesh: CylinderMesh = null
var _low_canopy_mesh: CylinderMesh = null
var _food_mesh: CylinderMesh = null
var _rock_mesh: CylinderMesh = null
var _creature_body_mesh: SphereMesh = null
var _creature_head_mesh: SphereMesh = null
var _ring_mesh: ArrayMesh = null
var _terrain_materials: Dictionary = {}
var _water_ocean_material: ShaderMaterial = null
var _water_fresh_material: ShaderMaterial = null
var _grass_material: ShaderMaterial = null
var _trunk_material: StandardMaterial3D = null
var _low_canopy_material: StandardMaterial3D = null
var _food_material: StandardMaterial3D = null
var _rock_material: StandardMaterial3D = null
var _creature_material: StandardMaterial3D = null
var _selected_material: StandardMaterial3D = null
var _terrain_instances: Dictionary = {}
var _ocean_water_instance: MultiMeshInstance3D = null
var _fresh_water_instance: MultiMeshInstance3D = null
var _grass_high_instance: MultiMeshInstance3D = null
var _grass_low_instance: MultiMeshInstance3D = null
var _tree_trunk_instance: MultiMeshInstance3D = null
var _tree_canopy_instance: MultiMeshInstance3D = null
var _tree_low_instance: MultiMeshInstance3D = null
var _food_instance: MultiMeshInstance3D = null
var _rock_instance: MultiMeshInstance3D = null
var _creature_body_instance: MultiMeshInstance3D = null
var _creature_head_instance: MultiMeshInstance3D = null
var _selected_ring: MeshInstance3D = null

func _ready() -> void:
	_ensure_scene()
	if _world != null:
		_rebuild_static_instances()
		_update_creature_instances()
		_update_lighting()

func set_world(p_world: WorldGridScript, p_creatures: CreatureSystemScript) -> void:
	_world = p_world
	_creatures = p_creatures
	_world_hash = -1
	_ensure_scene()
	_rebuild_static_instances()
	_update_creature_instances()

func set_selected_id(p_id: int) -> void:
	_selected_id = p_id
	if _scene_ready:
		_update_selected_ring()

func set_daylight(p_daylight: float) -> void:
	daylight = clampf(p_daylight, 0.12, 1.0)
	if _scene_ready:
		_update_lighting()

func get_camera() -> Camera3D:
	return _camera

func screen_to_world_ground(p_viewport_position: Vector2) -> Vector3:
	if _camera == null:
		return Vector3.ZERO
	var origin: Vector3 = _camera.project_ray_origin(p_viewport_position)
	var normal: Vector3 = _camera.project_ray_normal(p_viewport_position)
	if absf(normal.y) < 0.0001:
		return origin
	var distance: float = -origin.y / normal.y
	if distance < 0.0:
		return origin
	return origin + normal * distance

func world_to_grid(p_world_position: Vector3) -> Vector2i:
	if _world == null:
		return Vector2i(-1, -1)
	var grid_x: int = floori(p_world_position.x)
	var grid_y: int = floori(p_world_position.z)
	if not _world.in_bounds(grid_x, grid_y):
		return Vector2i(-1, -1)
	return Vector2i(grid_x, grid_y)

func _ensure_scene() -> void:
	if _scene_ready:
		return

	_world_root = Node3D.new()
	_world_root.name = "ProceduralWorld"
	add_child(_world_root)

	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.54, 0.66, 0.70)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.86, 0.90, 0.82)
	environment.ambient_light_energy = 0.55
	_environment = environment
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.name = "WorldEnvironment"
	world_environment.environment = environment
	add_child(world_environment)

	_sun = DirectionalLight3D.new()
	_sun.name = "Sun"
	_sun.rotation_degrees = Vector3(-38.0, -35.0, 0.0)
	_sun.light_color = Color(1.0, 0.93, 0.76)
	_sun.light_energy = 1.05
	_sun.shadow_enabled = false
	add_child(_sun)

	_camera = Camera3D.new()
	_camera.name = "IsometricCamera"
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = orthographic_size
	_camera.near = 0.1
	_camera.far = 300.0
	add_child(_camera)

	_create_meshes()
	_create_materials()
	_create_instance_nodes()
	_scene_ready = true

	if _world != null:
		_position_camera()

	_update_lighting()

func _create_meshes() -> void:
	_terrain_mesh = BoxMesh.new()
	_terrain_mesh.size = Vector3(1.02, 0.20, 1.02)

	_water_plane_mesh = PlaneMesh.new()
	_water_plane_mesh.size = Vector2(1.02, 1.02)
	_water_plane_mesh.subdivide_width = 1
	_water_plane_mesh.subdivide_depth = 1

	_grass_mesh = _create_grass_mesh()

	_trunk_mesh = CylinderMesh.new()
	_trunk_mesh.top_radius = 0.10
	_trunk_mesh.bottom_radius = 0.13
	_trunk_mesh.height = 0.80
	_trunk_mesh.radial_segments = 6
	_trunk_mesh.rings = 1

	_canopy_mesh = CylinderMesh.new()
	_canopy_mesh.top_radius = 0.0
	_canopy_mesh.bottom_radius = 0.46
	_canopy_mesh.height = 0.90
	_canopy_mesh.radial_segments = 6
	_canopy_mesh.rings = 1

	_low_canopy_mesh = CylinderMesh.new()
	_low_canopy_mesh.top_radius = 0.0
	_low_canopy_mesh.bottom_radius = 0.38
	_low_canopy_mesh.height = 0.68
	_low_canopy_mesh.radial_segments = 5
	_low_canopy_mesh.rings = 1

	_food_mesh = CylinderMesh.new()
	_food_mesh.top_radius = 0.09
	_food_mesh.bottom_radius = 0.17
	_food_mesh.height = 0.18
	_food_mesh.radial_segments = 6
	_food_mesh.rings = 1

	_rock_mesh = CylinderMesh.new()
	_rock_mesh.top_radius = 0.12
	_rock_mesh.bottom_radius = 0.28
	_rock_mesh.height = 0.24
	_rock_mesh.radial_segments = 5
	_rock_mesh.rings = 1

	_creature_body_mesh = SphereMesh.new()
	_creature_body_mesh.radius = 0.40
	_creature_body_mesh.height = 0.54
	_creature_body_mesh.radial_segments = 6
	_creature_body_mesh.rings = 3

	_creature_head_mesh = SphereMesh.new()
	_creature_head_mesh.radius = 0.26
	_creature_head_mesh.height = 0.38
	_creature_head_mesh.radial_segments = 6
	_creature_head_mesh.rings = 2

	_ring_mesh = _create_ring_mesh(0.48, 0.58, 0.035, 16)

func _create_materials() -> void:
	_terrain_materials[WorldGridScript.TerrainType.OCEAN] = _make_standard_material(Color(0.055, 0.28, 0.46), 0.82)
	_terrain_materials[WorldGridScript.TerrainType.BEACH] = _make_standard_material(Color(0.78, 0.70, 0.48), 0.90)
	_terrain_materials[WorldGridScript.TerrainType.GRASS] = _make_standard_material(Color(0.43, 0.62, 0.31), 0.88)
	_terrain_materials[WorldGridScript.TerrainType.FOREST] = _make_standard_material(Color(0.20, 0.43, 0.23), 0.90)
	_terrain_materials[WorldGridScript.TerrainType.DRYLAND] = _make_standard_material(Color(0.62, 0.52, 0.34), 0.92)
	_terrain_materials[WorldGridScript.TerrainType.FRESH_WATER] = _make_standard_material(Color(0.12, 0.48, 0.62), 0.72)

	_water_ocean_material = ShaderMaterial.new()
	_water_ocean_material.shader = load("res://src/shaders/water.gdshader") as Shader
	_water_ocean_material.set_shader_parameter("deep_color", Color(0.035, 0.20, 0.36, 1.0))
	_water_ocean_material.set_shader_parameter("shallow_color", Color(0.22, 0.62, 0.72, 1.0))
	_water_ocean_material.set_shader_parameter("foam_color", Color(0.66, 0.86, 0.88, 1.0))
	_water_ocean_material.set_shader_parameter("wave_scale", 2.2)
	_water_ocean_material.set_shader_parameter("wave_speed", 0.75)

	_water_fresh_material = ShaderMaterial.new()
	_water_fresh_material.shader = load("res://src/shaders/water.gdshader") as Shader
	_water_fresh_material.set_shader_parameter("deep_color", Color(0.055, 0.38, 0.50, 1.0))
	_water_fresh_material.set_shader_parameter("shallow_color", Color(0.42, 0.78, 0.78, 1.0))
	_water_fresh_material.set_shader_parameter("foam_color", Color(0.78, 0.92, 0.88, 1.0))
	_water_fresh_material.set_shader_parameter("wave_scale", 2.8)
	_water_fresh_material.set_shader_parameter("wave_speed", 0.58)

	_grass_material = ShaderMaterial.new()
	_grass_material.shader = load("res://src/shaders/vegetation.gdshader") as Shader
	_grass_material.set_shader_parameter("bottom_color", Color(0.24, 0.44, 0.18, 1.0))
	_grass_material.set_shader_parameter("top_color", Color(0.58, 0.72, 0.36, 1.0))
	_grass_material.set_shader_parameter("sway_strength", 0.035)
	_grass_material.set_shader_parameter("sway_speed", 1.25)

	_trunk_material = _make_standard_material(Color(0.34, 0.25, 0.15), 0.92)
	_low_canopy_material = _make_standard_material(Color(0.24, 0.48, 0.24), 0.86)
	_food_material = _make_standard_material(Color(0.92, 0.58, 0.16), 0.74)
	_rock_material = _make_standard_material(Color(0.50, 0.48, 0.40), 0.95)

	_creature_material = _make_standard_material(Color.WHITE, 0.78)
	_creature_material.vertex_color_use_as_albedo = true

	_selected_material = _make_standard_material(Color(0.95, 0.98, 0.82), 0.35)
	_selected_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_selected_material.emission_enabled = true
	_selected_material.emission = Color(0.68, 0.90, 0.92)
	_selected_material.emission_energy_multiplier = 0.75

func _create_instance_nodes() -> void:
	for terrain_type in [
		WorldGridScript.TerrainType.OCEAN,
		WorldGridScript.TerrainType.BEACH,
		WorldGridScript.TerrainType.GRASS,
		WorldGridScript.TerrainType.FOREST,
		WorldGridScript.TerrainType.DRYLAND,
		WorldGridScript.TerrainType.FRESH_WATER,
	]:
		var material: StandardMaterial3D = _terrain_materials[terrain_type]
		var instance: MultiMeshInstance3D = _create_multimesh_instance(
			"Terrain_%d" % terrain_type,
			_terrain_mesh,
			material
		)
		_terrain_instances[terrain_type] = instance

	_ocean_water_instance = _create_multimesh_instance("OceanWater", _water_plane_mesh, _water_ocean_material)
	_fresh_water_instance = _create_multimesh_instance("FreshWater", _water_plane_mesh, _water_fresh_material)
	_grass_high_instance = _create_multimesh_instance("GrassHighLOD", _grass_mesh, _grass_material)
	_grass_low_instance = _create_multimesh_instance("GrassLowLOD", _grass_mesh, _grass_material)
	_grass_high_instance.visibility_range_end = lod_full_distance
	_grass_low_instance.visibility_range_begin = lod_full_distance

	_tree_trunk_instance = _create_multimesh_instance("TreeTrunks", _trunk_mesh, _trunk_material)
	_tree_canopy_instance = _create_multimesh_instance("TreeCanopiesHighLOD", _canopy_mesh, _grass_material)
	_tree_low_instance = _create_multimesh_instance("TreeCanopiesLowLOD", _low_canopy_mesh, _low_canopy_material)
	_tree_trunk_instance.visibility_range_end = lod_coarse_distance
	_tree_canopy_instance.visibility_range_end = lod_coarse_distance
	_tree_low_instance.visibility_range_begin = lod_full_distance

	_food_instance = _create_multimesh_instance("FoodClusters", _food_mesh, _food_material)
	_rock_instance = _create_multimesh_instance("DrylandRocks", _rock_mesh, _rock_material)
	_creature_body_instance = _create_multimesh_instance("CreatureBodies", _creature_body_mesh, _creature_material)
	_creature_head_instance = _create_multimesh_instance("CreatureHeads", _creature_head_mesh, _creature_material)

	_selected_ring = MeshInstance3D.new()
	_selected_ring.name = "SelectedCreatureRing"
	_selected_ring.mesh = _ring_mesh
	_selected_ring.material_override = _selected_material
	_selected_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_selected_ring.visible = false
	_world_root.add_child(_selected_ring)

func _create_multimesh_instance(p_name: String, p_mesh: Mesh, p_material: Material) -> MultiMeshInstance3D:
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.name = p_name
	instance.material_override = p_material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_world_root.add_child(instance)
	return instance

func _position_camera() -> void:
	if _world == null or _camera == null:
		return
	var center: Vector3 = Vector3(
		float(_world.width) * 0.5,
		0.0,
		float(_world.height) * 0.5
	)
	_camera.position = center + Vector3(44.0, 44.0, 44.0)
	_camera.look_at(center, Vector3.UP)
	_camera.make_current()

func _process(delta: float) -> void:
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = refresh_interval
		if _world != null:
			var next_hash: int = _calculate_world_hash()
			if next_hash != _world_hash:
				_world_hash = next_hash
				_rebuild_static_instances()

	_creature_refresh_timer -= delta
	if _creature_refresh_timer <= 0.0:
		_creature_refresh_timer = 0.08
		_update_creature_instances()
		_update_selected_ring()

func _calculate_world_hash() -> int:
	if _world == null:
		return -1
	var hash_value: int = 2166136261
	for i in range(_world.terrain.size()):
		hash_value = abs(hash_value * 31 + int(_world.terrain[i]) + int(_world.water[i]) + int(_world.food[i] * 4.0))
		if hash_value > 2147483647:
			hash_value %= 2147483647
	return hash_value

func _rebuild_static_instances() -> void:
	if _world == null or not _scene_ready:
		return
	_position_camera()
	_rebuild_terrain_instances()
	_rebuild_water_instances()
	_rebuild_vegetation_instances()
	_rebuild_food_and_rock_instances()

func _rebuild_terrain_instances() -> void:
	var transforms: Dictionary = {}
	for terrain_type in [
		WorldGridScript.TerrainType.OCEAN,
		WorldGridScript.TerrainType.BEACH,
		WorldGridScript.TerrainType.GRASS,
		WorldGridScript.TerrainType.FOREST,
		WorldGridScript.TerrainType.DRYLAND,
		WorldGridScript.TerrainType.FRESH_WATER,
	]:
		transforms[terrain_type] = Array()

	for y in range(_world.height):
		for x in range(_world.width):
			var index: int = _world.index_at(x, y)
			var terrain_type: int = _world.get_terrain(index)
			var terrain_array: Array = transforms.get(terrain_type, Array())
			terrain_array.append(Transform3D(
				Basis.IDENTITY,
				Vector3(float(x) + 0.5, -0.11, float(y) + 0.5)
			))
			transforms[terrain_type] = terrain_array

	for terrain_type in transforms:
		var instance: MultiMeshInstance3D = _terrain_instances[terrain_type]
		_set_multimesh_transforms(instance, _terrain_mesh, transforms[terrain_type], false)

func _rebuild_water_instances() -> void:
	var ocean_transforms: Array = []
	var fresh_transforms: Array = []
	for y in range(_world.height):
		for x in range(_world.width):
			var index: int = _world.index_at(x, y)
			var terrain_type: int = _world.get_terrain(index)
			if terrain_type == WorldGridScript.TerrainType.OCEAN:
				ocean_transforms.append(Transform3D(
					Basis.IDENTITY,
					Vector3(float(x) + 0.5, 0.015, float(y) + 0.5)
				))
			elif terrain_type == WorldGridScript.TerrainType.FRESH_WATER:
				fresh_transforms.append(Transform3D(
					Basis.IDENTITY,
					Vector3(float(x) + 0.5, 0.025, float(y) + 0.5)
				))
	_set_multimesh_transforms(_ocean_water_instance, _water_plane_mesh, ocean_transforms, false)
	_set_multimesh_transforms(_fresh_water_instance, _water_plane_mesh, fresh_transforms, false)

func _rebuild_vegetation_instances() -> void:
	var grass_high: Array = []
	var grass_low: Array = []
	var trunk_high: Array = []
	var canopy_high: Array = []
	var canopy_low: Array = []
	var world_center: Vector2 = Vector2(
		float(_world.width) * 0.5,
		float(_world.height) * 0.5
	)

	for y in range(_world.height):
		for x in range(_world.width):
			var index: int = _world.index_at(x, y)
			var terrain_type: int = _world.get_terrain(index)
			var hash_value: float = fposmod(sin(float(x) * 12.9898 + float(y) * 78.233) * 43758.5453, 1.0)
			var distance: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(world_center)
			var position: Vector3 = Vector3(float(x) + 0.5, 0.05, float(y) + 0.5)

			if terrain_type == WorldGridScript.TerrainType.GRASS or terrain_type == WorldGridScript.TerrainType.FOREST:
				if hash_value < 0.72:
					var scale: float = 0.72 + hash_value * 0.42
					if distance < lod_full_distance:
						grass_high.append(Transform3D(
							Basis.IDENTITY.scaled(Vector3(scale, scale, scale)),
							position
						))
					elif distance < lod_coarse_distance:
						grass_low.append(Transform3D(
							Basis.IDENTITY.scaled(Vector3(scale * 0.78, scale * 0.78, scale * 0.78)),
							position
						))

			if terrain_type == WorldGridScript.TerrainType.FOREST and hash_value < 0.82:
				var tree_scale: float = 0.78 + fposmod(hash_value * 3.17, 1.0) * 0.48
				if distance < lod_full_distance:
					trunk_high.append(Transform3D(
						Basis.IDENTITY.scaled(Vector3(tree_scale, tree_scale, tree_scale)),
						Vector3(float(x) + 0.5, 0.40 * tree_scale, float(y) + 0.5)
					))
					canopy_high.append(Transform3D(
						Basis.IDENTITY.scaled(Vector3(tree_scale, tree_scale, tree_scale)),
						Vector3(float(x) + 0.5, 0.88 * tree_scale, float(y) + 0.5)
					))
				elif distance < lod_coarse_distance:
					canopy_low.append(Transform3D(
						Basis.IDENTITY.scaled(Vector3(tree_scale * 0.82, tree_scale * 0.82, tree_scale * 0.82)),
						Vector3(float(x) + 0.5, 0.70 * tree_scale, float(y) + 0.5)
					))

	_set_multimesh_transforms(_grass_high_instance, _grass_mesh, grass_high, false)
	_set_multimesh_transforms(_grass_low_instance, _grass_mesh, grass_low, false)
	_set_multimesh_transforms(_tree_trunk_instance, _trunk_mesh, trunk_high, false)
	_set_multimesh_transforms(_tree_canopy_instance, _canopy_mesh, canopy_high, false)
	_set_multimesh_transforms(_tree_low_instance, _low_canopy_mesh, canopy_low, false)

func _rebuild_food_and_rock_instances() -> void:
	var food_transforms: Array = []
	var rock_transforms: Array = []
	for y in range(_world.height):
		for x in range(_world.width):
			var index: int = _world.index_at(x, y)
			var terrain_type: int = _world.get_terrain(index)
			var food_amount: float = _world.get_food(index)
			var hash_value: float = fposmod(sin(float(x) * 19.19 + float(y) * 23.23) * 24634.6345, 1.0)

			if terrain_type != WorldGridScript.TerrainType.OCEAN and terrain_type != WorldGridScript.TerrainType.FRESH_WATER:
				if food_amount > 0.35 and hash_value < 0.82:
					var food_scale: float = clampf(food_amount / 4.0, 0.38, 1.15)
					food_transforms.append(Transform3D(
						Basis.IDENTITY.scaled(Vector3(food_scale, food_scale, food_scale)),
						Vector3(float(x) + 0.5, 0.16, float(y) + 0.5)
					))

			if (terrain_type == WorldGridScript.TerrainType.BEACH or terrain_type == WorldGridScript.TerrainType.DRYLAND) and hash_value < 0.24:
				var rock_scale: float = 0.65 + hash_value * 1.2
				rock_transforms.append(Transform3D(
					Basis.IDENTITY.scaled(Vector3(rock_scale, rock_scale, rock_scale)),
					Vector3(float(x) + 0.5, 0.12, float(y) + 0.5)
				))

	_set_multimesh_transforms(_food_instance, _food_mesh, food_transforms, false)
	_set_multimesh_transforms(_rock_instance, _rock_mesh, rock_transforms, false)

func _update_creature_instances() -> void:
	if _world == null or _creatures == null or not _scene_ready:
		return

	var body_transforms: Array = []
	var head_transforms: Array = []
	var body_colors: Array = []
	var head_colors: Array = []

	for creature: CreatureStateScript in _creatures.creatures:
		if not creature.alive:
			continue

		var size_scale: float = clampf(creature.genome.speed, 0.65, 1.5)
		var direction: Vector2 = creature.last_movement
		if direction.length_squared() < 0.0001:
			direction = Vector2(cos(creature.wander_angle), sin(creature.wander_angle))
		if direction.length_squared() > 0.0001:
			direction = direction.normalized()
		var yaw: float = atan2(direction.x, -direction.y)
		var heading_basis: Basis = Basis(Vector3.UP, yaw)

		var body_origin: Vector3 = Vector3(
			creature.position.x,
			0.34 * size_scale,
			creature.position.y
		)
		var body_basis: Basis = heading_basis.scaled(
			Vector3(size_scale * 0.38, size_scale * 0.26, size_scale * 0.48)
		)
		body_transforms.append(Transform3D(body_basis, body_origin))

		var head_offset: Vector3 = heading_basis * Vector3(
			0.0,
			0.20 * size_scale,
			-0.34 * size_scale
		)
		var head_origin: Vector3 = body_origin + head_offset
		var head_basis: Basis = heading_basis.scaled(
			Vector3(size_scale * 0.26, size_scale * 0.30, size_scale * 0.26)
		)
		head_transforms.append(Transform3D(head_basis, head_origin))

		var hue: float = fposmod(
			creature.genome.sex * 0.18 + creature.genome.disease_resistance * 0.31,
			1.0
		)
		var body_color: Color = Color.from_hsv(hue, 0.52, 0.72)
		if creature.disease_remaining > 0.0:
			body_color = body_color.lerp(Color(0.68, 0.58, 0.48), 0.55)
		body_colors.append(body_color)
		head_colors.append(body_color.lightened(0.12))

	_set_multimesh_transforms_and_colors(
		_creature_body_instance,
		_creature_body_mesh,
		body_transforms,
		body_colors
	)
	_set_multimesh_transforms_and_colors(
		_creature_head_instance,
		_creature_head_mesh,
		head_transforms,
		head_colors
	)

func _update_selected_ring() -> void:
	if _selected_ring == null or _creatures == null:
		return
	for creature: CreatureStateScript in _creatures.creatures:
		if creature.alive and creature.id == _selected_id:
			var size_scale: float = clampf(creature.genome.speed, 0.65, 1.5)
			_selected_ring.visible = true
			_selected_ring.transform = Transform3D(
				Basis.IDENTITY.scaled(Vector3(size_scale, 1.0, size_scale)),
				Vector3(creature.position.x, 0.055, creature.position.y)
			)
			return
	_selected_ring.visible = false

func _update_lighting() -> void:
	if not _scene_ready:
		return
	var night_mix: float = clampf((daylight - 0.12) / 0.88, 0.0, 1.0)
	_environment.background_color = Color(0.055, 0.09, 0.16).lerp(
		Color(0.54, 0.72, 0.78),
		night_mix
	)
	_environment.ambient_light_energy = lerpf(0.20, 0.70, night_mix)
	_sun.light_energy = lerpf(0.22, 1.12, night_mix)
	_sun.light_color = Color(0.62, 0.68, 0.82).lerp(
		Color(1.0, 0.93, 0.76),
		night_mix
	)

func _set_multimesh_transforms(p_instance: MultiMeshInstance3D, p_mesh: Mesh, p_transforms: Array, p_use_colors: bool) -> void:
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = p_use_colors
	multimesh.mesh = p_mesh
	multimesh.instance_count = p_transforms.size()
	for i in range(p_transforms.size()):
		var transform: Transform3D = p_transforms[i]
		multimesh.set_instance_transform(i, transform)
	p_instance.multimesh = multimesh

func _set_multimesh_transforms_and_colors(p_instance: MultiMeshInstance3D, p_mesh: Mesh, p_transforms: Array, p_colors: Array) -> void:
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = p_mesh
	multimesh.instance_count = p_transforms.size()
	for i in range(p_transforms.size()):
		var transform: Transform3D = p_transforms[i]
		multimesh.set_instance_transform(i, transform)
		multimesh.set_instance_color(i, p_colors[i])
	p_instance.multimesh = multimesh

func _make_standard_material(p_color: Color, p_roughness: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = p_color
	material.roughness = p_roughness
	return material

func _create_grass_mesh() -> ArrayMesh:
	var surface_tool: SurfaceTool = SurfaceTool.new()
	surface_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_triangle(surface_tool, Vector3(-0.055, 0.0, 0.0), Vector3(0.055, 0.0, 0.0), Vector3(0.0, 0.34, 0.0))
	_add_triangle(surface_tool, Vector3(0.0, 0.0, -0.055), Vector3(0.0, 0.0, 0.055), Vector3(0.0, 0.30, 0.0))
	_add_triangle(surface_tool, Vector3(-0.04, 0.0, -0.04), Vector3(0.04, 0.0, 0.04), Vector3(0.0, 0.27, 0.0))
	surface_tool.generate_normals()
	return surface_tool.commit()

func _add_triangle(p_surface: SurfaceTool, p_a: Vector3, p_b: Vector3, p_c: Vector3) -> void:
	p_surface.add_vertex(p_a)
	p_surface.add_vertex(p_b)
	p_surface.add_vertex(p_c)

func _create_ring_mesh(p_inner_radius: float, p_outer_radius: float, p_height: float, p_segments: int) -> ArrayMesh:
	var vertices: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for i in range(p_segments):
		var angle_a: float = TAU * float(i) / float(p_segments)
		var angle_b: float = TAU * float(i + 1) / float(p_segments)
		var inner_a: Vector3 = Vector3(cos(angle_a) * p_inner_radius, p_height, sin(angle_a) * p_inner_radius)
		var outer_a: Vector3 = Vector3(cos(angle_a) * p_outer_radius, p_height, sin(angle_a) * p_outer_radius)
		var inner_b: Vector3 = Vector3(cos(angle_b) * p_inner_radius, p_height, sin(angle_b) * p_inner_radius)
		var outer_b: Vector3 = Vector3(cos(angle_b) * p_outer_radius, p_height, sin(angle_b) * p_outer_radius)
		var base_index: int = vertices.size()
		vertices.append(inner_a)
		vertices.append(outer_a)
		vertices.append(inner_b)
		vertices.append(outer_b)
		indices.append(base_index)
		indices.append(base_index + 2)
		indices.append(base_index + 1)
		indices.append(base_index + 1)
		indices.append(base_index + 2)
		indices.append(base_index + 3)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
