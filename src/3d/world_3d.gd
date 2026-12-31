extends Node3D

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const PhenotypeScript = preload("res://src/evolution/phenotype/phenotype.gd")
const TerrainShader = preload("res://src/shaders/water.gdshader")
const VegetationShader = preload("res://src/shaders/vegetation.gdshader")
const CreatureShader = preload("res://src/shaders/creature.gdshader")
const LifeFormScript = preload("res://src/creatures/life_form.gd")
const CreaturePresentationScript = preload("res://src/creatures/presentation/creature_presentation.gd")
const DetailedCreatureRigScript = preload("res://src/3d/detailed_creature_rig.gd")
const Biome = preload("res://src/world/biomes/biome_classifier.gd").BiomeType

const HABITAT_NONE: int = -1
const HABITAT_GRASS: int = 0
const HABITAT_BUSH: int = 1
const HABITAT_TREE: int = 2
const HABITAT_FOOD: int = 3
const HABITAT_DRY: int = 4
const HABITAT_PINE: int = 5
const HABITAT_ACACIA: int = 6
const HABITAT_REEDS: int = 7
const HABITAT_ROCK: int = 8
const HABITAT_CACTUS: int = 9

const CREATURE_ROLE_BODY: float = 0.0
const CREATURE_ROLE_HEAD: float = 1.0
const CREATURE_ROLE_MUZZLE: float = 2.0
const CREATURE_ROLE_EAR: float = 3.0
const CREATURE_ROLE_LEG: float = 4.0
const CREATURE_ROLE_TAIL: float = 5.0
const CREATURE_ROLE_FEATURE: float = 6.0
const CREATURE_ROLE_HORN: float = 7.0
const CREATURE_ROLE_SHADOW: float = 8.0
const CREATURE_BASE_VISUAL_SCALE: float = 0.96
const CREATURE_LOD0: int = 0
const CREATURE_LOD1: int = 1
const CREATURE_LOD2: int = 2
const CREATURE_LOD_COUNT: int = 3
const CREATURE_LOCAL_BOUNDS_CENTER: Vector3 = Vector3(0.0, 0.68, -0.02)
const CREATURE_LOCAL_BOUNDS_RADIUS: float = 1.48
const MULTIMESH_INSTANCE_FLOATS: int = 20
const MAX_RENDER_CREATURE_INSTANCES: int = 1000
const VISUAL_POSITION_EPSILON_SQUARED: float = 0.00000001
const MIN_EFFECTIVE_MOTION_INTERVAL: float = 1.0 / 240.0
const MAX_EFFECTIVE_MOTION_INTERVAL: float = 0.50
const MOTION_COLOR_SEX_LEVELS: int = 7
const MOTION_COLOR_MOTION_LEVELS: int = 31
const MOTION_COLOR_SEX_STATES: int = 8
const CREATURE_VISUAL_HEIGHT_SUBDIVISIONS: int = 2
const TERRAIN_VISUAL_HEIGHT_SCALE: float = 14.0
const SEA_LEVEL: float = -0.35

@export var cell_size: float = 2.0
@export var max_creature_instances: int = 1000
@export var max_habitat_instances: int = 560
@export var creature_update_interval: float = 0.10
@export var creature_reclassification_interval: float = 0.10
@export var creature_reclassification_slices: int = 5
@export var resource_update_interval: float = 1.00
@export var lod0_min_screen_size_pixels: float = 44.0
@export var lod1_min_screen_size_pixels: float = 18.0
## Keeps moving creatures in the submission set until their full margin has left the view.
@export var creature_culling_margin_pixels: float = 16.0
@export var lod0_motion_update_hz: float = 60.0
@export var lod1_motion_update_hz: float = 24.0
@export var lod2_motion_update_hz: float = 18.0
@export var motion_yaw_smoothing_rate: float = 14.0
@export var motion_stride_cycles_per_grid_unit: float = 4.5
@export var motion_speed_reference: float = 3.0
@export var motion_teleport_distance: float = 6.0
@export var max_detailed_creatures: int = 8
@export var detailed_creature_zoom: float = 38.0
@export var lod0_motion_bob: float = 0.038
@export var lod1_motion_bob: float = 0.014

var _world: WorldGridScript = null
var _creatures: CreatureSystemScript = null
var _seed: int = 4242
var _life_form: int = LifeFormScript.Kind.MAMMAL
var _environment_built: bool = false
var _creature_update_timer: float = 0.0
var _resource_update_timer: float = 0.0
var _terrain_mesh_instance: MeshInstance3D = null
var _sun: DirectionalLight3D
var _environment: Environment
var _creature_multimesh_instance: MultiMeshInstance3D = null
var _creature_lod1_multimesh_instance: MultiMeshInstance3D = null
var _creature_lod2_multimesh_instance: MultiMeshInstance3D = null
var _habitats: Array[MultiMeshInstance3D] = []
var _selection_marker: MeshInstance3D = null
var _selected_creature_id: int = -1
var _visual_sample_height: PackedFloat32Array = PackedFloat32Array()
var _visual_sample_height_columns: int = 1
var _fallback_phenotype: PhenotypeScript = PhenotypeScript.new()
var _lod_triangle_counts: PackedInt32Array = PackedInt32Array([0, 0, 0])
var _detailed_creature_rigs: Array[DetailedCreatureRigScript] = []
var _detailed_creature_ids: Dictionary[int, bool] = {}
var _creatures_visible: bool = true
var _render_profile: Dictionary = {}
var _last_camera_transform: Transform3D = Transform3D()
var _last_camera_zoom: float = -1.0
var _last_camera_projection: int = -1
var _camera_signature_ready: bool = false
var _camera_refreshes: int = 0
var _camera_reclassification_timer: float = 0.0
var _camera_reclassification_pending: bool = false
var _lod0_transforms: Array[Transform3D] = []
var _lod0_colors: Array[Color] = []
var _lod0_custom_data: Array[Color] = []
var _lod1_transforms: Array[Transform3D] = []
var _lod1_colors: Array[Color] = []
var _lod1_custom_data: Array[Color] = []
var _lod2_transforms: Array[Transform3D] = []
var _lod2_colors: Array[Color] = []
var _lod2_custom_data: Array[Color] = []
var _lod0_buffer: PackedFloat32Array = PackedFloat32Array()
var _lod1_buffer: PackedFloat32Array = PackedFloat32Array()
var _lod2_buffer: PackedFloat32Array = PackedFloat32Array()
var _visual_slot_by_id: Dictionary[int, int] = {}
var _visual_creatures: Array[CreatureStateScript] = []
var _visual_ids: PackedInt32Array = PackedInt32Array()
var _visual_previous_targets: PackedVector2Array = PackedVector2Array()
var _visual_positions: PackedVector2Array = PackedVector2Array()
var _visual_targets: PackedVector2Array = PackedVector2Array()
var _visual_velocities: PackedVector2Array = PackedVector2Array()
var _visual_yaws: PackedFloat32Array = PackedFloat32Array()
var _visual_target_yaws: PackedFloat32Array = PackedFloat32Array()
var _visual_motion_phases: PackedFloat32Array = PackedFloat32Array()
var _visual_motion_scalars: PackedFloat32Array = PackedFloat32Array()
var _visual_segment_started_at: PackedFloat32Array = PackedFloat32Array()
var _visual_segment_durations: PackedFloat32Array = PackedFloat32Array()
var _visual_last_target_observed_at: PackedFloat32Array = PackedFloat32Array()
var _visual_last_logic_observed_at: PackedFloat32Array = PackedFloat32Array()
var _visual_last_evaluated_at: PackedFloat32Array = PackedFloat32Array()
var _visual_last_observed_ages: PackedFloat32Array = PackedFloat32Array()
var _visual_resting: PackedByteArray = PackedByteArray()
var _visual_lods: PackedInt32Array = PackedInt32Array()
var _visual_visible: PackedByteArray = PackedByteArray()
var _visual_seen_epochs: PackedInt32Array = PackedInt32Array()
var _visual_last_rendered_positions: PackedVector3Array = PackedVector3Array()
var _visual_last_rendered_valid: PackedByteArray = PackedByteArray()
var _visual_last_rendered_ids: PackedInt32Array = PackedInt32Array()
var _visual_cached_ground_heights: PackedFloat32Array = PackedFloat32Array()
var _visual_cached_scales: PackedVector3Array = PackedVector3Array()
var _visual_cached_colors: PackedColorArray = PackedColorArray()
var _visual_cached_custom_data: PackedColorArray = PackedColorArray()
var _visual_pool_size: int = 0
var _visual_observation_epoch: int = 0
var _visual_clock_seconds: float = 0.0
var _visual_pool_dirty_since_membership: bool = false
var _lod0_creature_ids: PackedInt32Array = PackedInt32Array()
var _lod1_creature_ids: PackedInt32Array = PackedInt32Array()
var _lod2_creature_ids: PackedInt32Array = PackedInt32Array()
var _lod_update_accumulators: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
var _lod_membership_dirty: PackedByteArray = PackedByteArray([0, 0, 0])
var _lod_last_update_times: PackedFloat32Array = PackedFloat32Array([-1.0, -1.0, -1.0])
var _lod_update_interval_sums: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
var _lod_update_interval_samples: PackedInt32Array = PackedInt32Array([0, 0, 0])
var _lod_update_counts: PackedInt32Array = PackedInt32Array([0, 0, 0])
var _membership_refresh_count: int = 0
var _membership_slice: int = 0
var _motion_target_update_count: int = 0
var _motion_interval_sum: float = 0.0
var _motion_interval_sample_count: int = 0
var _max_visual_jump: float = 0.0
var _max_visual_jump_creature_id: int = -1
var _max_visual_jump_from: Vector3 = Vector3.ZERO
var _max_visual_jump_to: Vector3 = Vector3.ZERO
var _max_visual_jump_previous_target: Vector2 = Vector2.ZERO
var _max_visual_jump_target: Vector2 = Vector2.ZERO
var _motion_observe_usec_sum: int = 0
var _motion_observe_samples: int = 0
var _motion_observe_usec_max: int = 0
var _motion_refresh_usec_sum: int = 0
var _motion_refresh_samples: int = 0
var _motion_refresh_usec_max: int = 0
var _motion_upload_usec_sum: int = 0
var _motion_upload_samples: int = 0
var _motion_upload_usec_max: int = 0
var _motion_buffer_uploads: int = 0
var _last_published_total_count: int = 0
var _last_published_submitted_count: int = 0


func configure(
	p_world: WorldGridScript,
	p_creatures: CreatureSystemScript,
	p_seed: int = 4242,
	p_cell_size: float = 2.0,
	p_life_form: int = LifeFormScript.Kind.MAMMAL
) -> void:
	if p_world == null or p_creatures == null:
		return

	_world = p_world
	_creatures = p_creatures
	_seed = p_seed
	_life_form = LifeFormScript.normalize(p_life_form)
	cell_size = maxf(p_cell_size, 0.001)
	reset_visual_state()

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
	_creature_lod1_multimesh_instance = null
	_creature_lod2_multimesh_instance = null
	_habitats.clear()
	_selection_marker = null
	_visual_sample_height = PackedFloat32Array()
	_visual_sample_height_columns = 1
	_lod_triangle_counts = PackedInt32Array([0, 0, 0])
	_render_profile = {}
	_last_camera_transform = Transform3D()
	_last_camera_zoom = -1.0
	_last_camera_projection = -1
	_camera_signature_ready = false
	_camera_refreshes = 0
	_camera_reclassification_timer = 0.0
	_camera_reclassification_pending = false
	_clear_creature_scratch()
	_lod0_buffer = PackedFloat32Array()
	_lod1_buffer = PackedFloat32Array()
	_lod2_buffer = PackedFloat32Array()
	_clear_visual_pool_storage()
	_clear_detailed_creatures()
	for child in get_children():
		child.free()
	_environment_built = false


func _process(delta: float) -> void:
	if _world == null or _creatures == null:
		return

	if _creatures_visible:
		advance_creature_visuals(delta)
		_update_detailed_creatures()
	_update_selection_marker()

	_resource_update_timer -= delta
	if _resource_update_timer <= 0.0:
		_resource_update_timer = resource_update_interval
		update_resources()

func advance_creature_visuals(p_delta: float) -> void:
	if _world == null or _creatures == null:
		return

	var delta: float = maxf(p_delta, 0.0)
	_visual_clock_seconds += delta
	_camera_reclassification_timer = maxf(
		_camera_reclassification_timer - delta,
		0.0
	)

	var camera_changed: bool = _camera_view_changed()
	if camera_changed:
		_camera_reclassification_pending = true
	else:
		_camera_reclassification_timer = 0.0
	if (
		_camera_reclassification_pending
		and _camera_reclassification_timer <= 0.0
	):
		_camera_refreshes += 1
		_camera_reclassification_pending = false
		_camera_reclassification_timer = maxf(
			creature_reclassification_interval,
			0.05
		)
		var membership_changed: bool = _refresh_creature_membership(true)
		if membership_changed:
			_upload_dirty_creature_lods()
		_publish_render_profile(
			_last_published_total_count,
			_last_published_submitted_count,
			_get_active_camera(),
			_get_visible_viewport_rect()
		)
		return

	var membership_refresh_due: bool = _creature_update_timer <= delta
	_creature_update_timer -= delta
	if _creature_update_timer <= 0.0:
		_creature_update_timer = maxf(
			creature_reclassification_interval,
			0.05
		)
		if _membership_slice == 0:
			var observe_started_usec: int = Time.get_ticks_usec()
			_observe_creature_targets(true)
			_record_motion_observe_timing(
				Time.get_ticks_usec() - observe_started_usec
			)
		membership_refresh_due = true
	if membership_refresh_due:
		var membership_changed: bool = _refresh_creature_membership(false)
		if membership_changed:
			_upload_dirty_creature_lods()
		_publish_render_profile(
			_last_published_total_count,
			_last_published_submitted_count,
			_get_active_camera(),
			_get_visible_viewport_rect()
		)

	for lod: int in range(CREATURE_LOD_COUNT):
		var update_interval: float = _lod_motion_update_interval(lod)
		_lod_update_accumulators[lod] += delta
		if _lod_update_accumulators[lod] + 0.0000001 < update_interval:
			continue
		_lod_update_accumulators[lod] = fmod(
			_lod_update_accumulators[lod],
			update_interval
		)
		_update_creature_lod(lod)


func reset_visual_state() -> void:
	_visual_slot_by_id.clear()
	_visual_pool_size = 0
	_visual_observation_epoch = 0
	_visual_clock_seconds = 0.0
	_membership_slice = 0
	_visual_pool_dirty_since_membership = false
	_creature_update_timer = maxf(
		creature_reclassification_interval,
		0.05
	)
	_motion_target_update_count = 0
	_motion_interval_sum = 0.0
	_motion_interval_sample_count = 0
	_max_visual_jump = 0.0
	_max_visual_jump_creature_id = -1
	_max_visual_jump_from = Vector3.ZERO
	_max_visual_jump_to = Vector3.ZERO
	_max_visual_jump_previous_target = Vector2.ZERO
	_max_visual_jump_target = Vector2.ZERO
	_motion_observe_usec_sum = 0
	_motion_observe_samples = 0
	_motion_observe_usec_max = 0
	_motion_refresh_usec_sum = 0
	_motion_refresh_samples = 0
	_motion_refresh_usec_max = 0
	_motion_upload_usec_sum = 0
	_motion_upload_samples = 0
	_motion_upload_usec_max = 0
	_motion_buffer_uploads = 0
	_lod0_creature_ids.clear()
	_lod1_creature_ids.clear()
	_lod2_creature_ids.clear()
	_reset_lod_update_accumulators()
	_lod_membership_dirty.fill(0)
	reset_motion_cadence_profile()
	_allocate_visual_pool_storage()


func invalidate_visual_state(p_creature_id: int = -1) -> void:
	if p_creature_id < 0:
		reset_visual_state()
		if _world != null and _creatures != null and _creature_multimesh_instance != null:
			update_creatures()
		return

	var creature: CreatureStateScript = _find_creature_by_id(p_creature_id)
	if creature == null:
		_remove_visual_slot_by_id(p_creature_id)
		return

	var slot: int = _visual_slot_by_id.get(p_creature_id, -1)
	if slot < 0:
		slot = _acquire_visual_slot(creature)
	if slot >= 0:
		_initialize_visual_slot(slot, creature)
		_visual_last_rendered_valid[slot] = 0
		_last_published_total_count = -1
		_last_published_submitted_count = -1
		if _creature_multimesh_instance != null:
			update_creatures()


func invalidate_creature_visual_state(p_creature_id: int) -> void:
	invalidate_visual_state(p_creature_id)


func reset_motion_cadence_profile() -> void:
	_lod_last_update_times.fill(-1.0)
	_lod_update_interval_sums.fill(0.0)
	_lod_update_interval_samples.fill(0)
	_lod_update_counts.fill(0)
	_membership_refresh_count = 0
	_motion_target_update_count = 0
	_motion_interval_sum = 0.0
	_motion_interval_sample_count = 0
	_max_visual_jump = 0.0
	_max_visual_jump_creature_id = -1
	_max_visual_jump_from = Vector3.ZERO
	_max_visual_jump_to = Vector3.ZERO
	_max_visual_jump_previous_target = Vector2.ZERO
	_max_visual_jump_target = Vector2.ZERO
	_motion_observe_usec_sum = 0
	_motion_observe_samples = 0
	_motion_observe_usec_max = 0
	_motion_refresh_usec_sum = 0
	_motion_refresh_samples = 0
	_motion_refresh_usec_max = 0
	_motion_upload_usec_sum = 0
	_motion_upload_samples = 0
	_motion_upload_usec_max = 0
	_motion_buffer_uploads = 0


func get_creature_visual_state(p_creature_id: int) -> Dictionary:
	var slot: int = _visual_slot_by_id.get(p_creature_id, -1)
	if slot < 0 or slot >= _visual_pool_size:
		return {}
	var visual_position: Vector2 = _sample_visual_position(slot, _visual_clock_seconds)
	var bob: float = _sample_visual_bob(slot, int(_visual_lods[slot]))
	var world_position: Vector3 = Vector3(
		visual_position.x * cell_size,
		_cached_height_at_grid_position(visual_position) + 0.045 + bob,
		visual_position.y * cell_size
	)
	return {
		"creature_id": int(_visual_ids[slot]),
		"previous_target": _visual_previous_targets[slot],
		"visual_position": visual_position,
		"target_position": _visual_targets[slot],
		"visual_velocity": _visual_velocities[slot],
		"yaw": float(_visual_yaws[slot]),
		"target_yaw": float(_visual_target_yaws[slot]),
		"motion_phase": float(_visual_motion_phases[slot]),
		"motion_scalar": float(_visual_motion_scalars[slot]),
		"resting": int(_visual_resting[slot]) != 0,
		"lod": int(_visual_lods[slot]),
		"visible": int(_visual_visible[slot]) != 0,
		"effective_interval": float(_visual_segment_durations[slot]),
		"bob_offset": bob,
		"world_position": world_position,
	}

func get_creature_visual_world_position(
	p_creature_id: int
) -> Vector3:
	var slot: int = _visual_slot_by_id.get(p_creature_id, -1)
	if slot < 0 or slot >= _visual_pool_size:
		return Vector3(INF, INF, INF)
	var visual_position: Vector2 = _sample_visual_position(
		slot,
		_visual_clock_seconds
	)
	return Vector3(
		visual_position.x * cell_size,
		_cached_height_at_grid_position(visual_position)
		+ 0.045
		+ _sample_visual_bob(slot, int(_visual_lods[slot])),
		visual_position.y * cell_size
	)


func get_motion_profile() -> Dictionary:
	return {
		"visual_pool_size": _visual_pool_size,
		"visual_pool_capacity": MAX_RENDER_CREATURE_INSTANCES,
		"visual_dictionary_size": _visual_slot_by_id.size(),
		"visual_clock_seconds": _visual_clock_seconds,
		"target_update_count": _motion_target_update_count,
		"effective_update_interval_seconds": (
			_motion_interval_sum / float(maxi(_motion_interval_sample_count, 1))
		),
		"membership_refreshes": _membership_refresh_count,
		"max_visual_jump_world_units": _max_visual_jump,
		"max_visual_jump_creature_id": _max_visual_jump_creature_id,
		"max_visual_jump_from": _max_visual_jump_from,
		"max_visual_jump_to": _max_visual_jump_to,
		"max_visual_jump_previous_target": _max_visual_jump_previous_target,
		"max_visual_jump_target": _max_visual_jump_target,
		"observe_average_ms": (
			float(_motion_observe_usec_sum)
			/ maxf(float(_motion_observe_samples), 1.0)
			/ 1000.0
		),
		"observe_max_ms": float(_motion_observe_usec_max) / 1000.0,
		"refresh_average_ms": (
			float(_motion_refresh_usec_sum)
			/ maxf(float(_motion_refresh_samples), 1.0)
			/ 1000.0
		),
		"refresh_max_ms": float(_motion_refresh_usec_max) / 1000.0,
		"upload_average_ms": (
			float(_motion_upload_usec_sum)
			/ maxf(float(_motion_upload_samples), 1.0)
			/ 1000.0
		),
		"upload_max_ms": float(_motion_upload_usec_max) / 1000.0,
		"buffer_uploads": _motion_buffer_uploads,
		"lod0_target_hz": _lod_motion_update_hz(CREATURE_LOD0),
		"lod1_target_hz": _lod_motion_update_hz(CREATURE_LOD1),
		"lod2_target_hz": _lod_motion_update_hz(CREATURE_LOD2),
		"lod0_measured_hz": _lod_measured_hz(CREATURE_LOD0),
		"lod1_measured_hz": _lod_measured_hz(CREATURE_LOD1),
		"lod2_measured_hz": _lod_measured_hz(CREATURE_LOD2),
		"lod0_transform_updates": int(_lod_update_counts[CREATURE_LOD0]),
		"lod1_transform_updates": int(_lod_update_counts[CREATURE_LOD1]),
		"lod2_transform_updates": int(_lod_update_counts[CREATURE_LOD2]),
	}


func world_to_3d(p_grid_position: Vector2) -> Vector3:
	if _world == null:
		return Vector3.ZERO

	var grid_x: float = clampf(p_grid_position.x, 0.0, float(_world.width))
	var grid_z: float = clampf(p_grid_position.y, 0.0, float(_world.height))
	var world_y: float = _cached_height_at_grid_position(Vector2(grid_x, grid_z)) + 0.55
	return Vector3(grid_x * cell_size, world_y, grid_z * cell_size)


func ground_height(p_grid_position: Vector2) -> float:
	return _cached_height_at_grid_position(p_grid_position)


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
	if _world == null or direction.y >= -0.0001 or p_far <= 0.0:
		return Vector2i(-1, -1)

	# A ray can cross both faces of a ridge before reaching the valley behind it.
	var low_distance: float = maxf(0.0, (TERRAIN_VISUAL_HEIGHT_SCALE - origin.y) / direction.y)
	var limit: float = minf(p_far, (-TERRAIN_VISUAL_HEIGHT_SCALE - origin.y) / direction.y)
	var high_distance: float = low_distance
	while high_distance < limit and _ray_height_error(origin, direction, high_distance) > 0.0:
		low_distance = high_distance
		high_distance = minf(limit, high_distance + cell_size * 0.125)
	if high_distance <= low_distance or _ray_height_error(origin, direction, high_distance) > 0.0:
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
	if grid_position.x < 0.0 or grid_position.y < 0.0 or grid_position.x > _world.width or grid_position.y > _world.height:
		return hit.y - SEA_LEVEL
	return hit.y - _cached_height_at_grid_position(grid_position)


func set_selected_id(p_creature_id: int) -> void:
	_selected_creature_id = p_creature_id
	update_creatures()


func refresh_terrain() -> void:
	if _world != null:
		_build_terrain()
		reset_visual_state()


func update_resources() -> void:
	if _world == null or _habitats.is_empty():
		return

	_world.refresh_habitat_layout(max_habitat_instances)
	var counts := PackedInt32Array()
	counts.resize(_habitats.size())
	for placement: Dictionary in _world.habitat_layout.placements:
		counts[int(placement.kind)] += 1
	for kind: int in range(_habitats.size()):
		_habitats[kind].multimesh.instance_count = counts[kind]
	for placement: Dictionary in _world.habitat_layout.placements:
		var x: int = int(placement.x)
		var y: int = int(placement.y)
		var kind: int = int(placement.kind)
		var multimesh: MultiMesh = _habitats[kind].multimesh
		counts[kind] -= 1
		var pos: Vector2 = placement.position
		var ground: float = _cached_height_at_grid_position(pos)
		var basis := Basis(Vector3.UP, float(placement.yaw)).scaled(placement.scale)
		var origin := Vector3(pos.x * cell_size, ground - 0.035, pos.y * cell_size)
		multimesh.set_instance_transform(counts[kind], Transform3D(basis, origin))
		multimesh.set_instance_color(counts[kind], _habitat_color(kind, x, y))


func update_creatures() -> void:
	if (
		_world == null
		or _creatures == null
		or _creature_multimesh_instance == null
		or _creature_lod1_multimesh_instance == null
		or _creature_lod2_multimesh_instance == null
	):
		return

	_observe_creature_targets(true)
	_refresh_creature_membership(true)
	_upload_all_creature_lods()
	_reset_lod_update_accumulators()
	_publish_render_profile(
		_last_published_total_count,
		_last_published_submitted_count,
		_get_active_camera(),
		_get_visible_viewport_rect()
	)
	_update_detailed_creatures()
	_update_selection_marker()


func classify_creature_lod(p_screen_size_pixels: float) -> int:
	if p_screen_size_pixels >= maxf(lod0_min_screen_size_pixels, lod1_min_screen_size_pixels):
		return CREATURE_LOD0
	if p_screen_size_pixels >= maxf(lod1_min_screen_size_pixels, 0.0):
		return CREATURE_LOD1
	return CREATURE_LOD2


func get_render_profile() -> Dictionary:
	var profile: Dictionary = _render_profile.duplicate(true)
	var motion_profile: Dictionary = get_motion_profile()
	for key in motion_profile.keys():
		profile[key] = motion_profile[key]
	return profile


func get_creature_lod_triangle_counts() -> PackedInt32Array:
	return _lod_triangle_counts.duplicate()


func _project_creature_to_camera(
	p_camera: Camera3D,
	p_viewport_rect: Rect2,
	p_transform: Transform3D
) -> Vector2:
	if (
		p_camera == null
		or p_viewport_rect.size.x <= 0.0
		or p_viewport_rect.size.y <= 0.0
	):
		return Vector2(0.0, 0.0)

	var scale: float = maxf(
		p_transform.basis.x.length(),
		maxf(
			p_transform.basis.y.length(),
			p_transform.basis.z.length()
		)
	)
	var radius: float = CREATURE_LOCAL_BOUNDS_RADIUS * maxf(scale, 0.001)
	var center: Vector3 = p_transform * CREATURE_LOCAL_BOUNDS_CENTER
	var view_center: Vector3 = (
		p_camera.global_transform.affine_inverse() * center
	)
	var depth: float = -view_center.z
	if depth + radius < p_camera.near or depth - radius > p_camera.far:
		return Vector2(0.0, 0.0)

	var screen_center: Vector2 = p_camera.unproject_position(center)
	var screen_x: Vector2 = p_camera.unproject_position(
		center + p_camera.global_transform.basis.x * radius
	)
	var screen_y: Vector2 = p_camera.unproject_position(
		center + p_camera.global_transform.basis.y * radius
	)
	var screen_radius: float = maxf(
		screen_x.distance_to(screen_center),
		screen_y.distance_to(screen_center)
	)
	if (
		not is_finite(screen_center.x)
		or not is_finite(screen_center.y)
		or not is_finite(screen_radius)
	):
		return Vector2(0.0, 0.0)

	var margin: float = maxf(creature_culling_margin_pixels, 0.0)
	var visible: bool = (
		screen_center.x + screen_radius >= p_viewport_rect.position.x - margin
		and screen_center.x - screen_radius <= p_viewport_rect.end.x + margin
		and screen_center.y + screen_radius >= p_viewport_rect.position.y - margin
		and screen_center.y - screen_radius <= p_viewport_rect.end.y + margin
	)
	return Vector2(1.0 if visible else 0.0, screen_radius * 2.0)


func _selected_creature_is_alive() -> bool:
	if _selected_creature_id < 0:
		return false
	for creature: CreatureStateScript in _creatures.creatures:
		if creature.id == _selected_creature_id and creature.alive:
			return true
	return false


func _observe_creature_targets(p_prune: bool) -> void:
	if _creatures == null:
		return
	_allocate_visual_pool_storage()
	_visual_observation_epoch += 1
	if _visual_observation_epoch < 0:
		_visual_observation_epoch = 1

	if p_prune:
		for creature: CreatureStateScript in _creatures.creatures:
			if creature == null or not creature.alive:
				continue
			var existing_slot: int = _visual_slot_by_id.get(creature.id, -1)
			if existing_slot < 0:
				continue
			_visual_creatures[existing_slot] = creature
			_visual_seen_epochs[existing_slot] = _visual_observation_epoch
			_observe_visual_slot(existing_slot, creature)
		for slot: int in range(_visual_pool_size - 1, -1, -1):
			if _visual_seen_epochs[slot] != _visual_observation_epoch:
				_remove_visual_slot(slot)

	for creature: CreatureStateScript in _creatures.creatures:
		if creature == null or not creature.alive:
			continue
		var slot: int = _visual_slot_by_id.get(creature.id, -1)
		if p_prune and slot >= 0:
			continue
		if slot < 0:
			slot = _acquire_visual_slot(creature)
		if slot < 0:
			continue
		_visual_creatures[slot] = creature
		_visual_seen_epochs[slot] = _visual_observation_epoch
		_observe_visual_slot(slot, creature)


func _observe_visual_slot(
	p_slot: int,
	p_creature: CreatureStateScript
) -> void:
	var observed_resting: bool = p_creature.resting
	var target: Vector2 = p_creature.position
	var previous_target: Vector2 = _visual_targets[p_slot]
	var logical_update_observed: bool = (
		not is_equal_approx(
			p_creature.age,
			float(_visual_last_observed_ages[p_slot])
		)
	)
	if logical_update_observed:
		var observed_interval: float = (
			_visual_clock_seconds
			- float(_visual_last_logic_observed_at[p_slot])
		)
		if (
			observed_interval >= MIN_EFFECTIVE_MOTION_INTERVAL
			and observed_interval <= MAX_EFFECTIVE_MOTION_INTERVAL
		):
			_visual_segment_durations[p_slot] = lerpf(
				maxf(float(_visual_segment_durations[p_slot]), MIN_EFFECTIVE_MOTION_INTERVAL),
				observed_interval,
				0.50
			)
			_motion_interval_sum += observed_interval
			_motion_interval_sample_count += 1
		_visual_last_logic_observed_at[p_slot] = _visual_clock_seconds
		_visual_last_observed_ages[p_slot] = p_creature.age

	var desired_yaw: float = float(_visual_target_yaws[p_slot])
	if p_creature.last_movement.length_squared() > 0.0001:
		desired_yaw = atan2(
			p_creature.last_movement.x,
			p_creature.last_movement.y
		)
	_visual_target_yaws[p_slot] = desired_yaw

	var position_changed: bool = (
		target.distance_squared_to(previous_target)
		> VISUAL_POSITION_EPSILON_SQUARED
	)
	var resting_changed: bool = (
		observed_resting != (int(_visual_resting[p_slot]) != 0)
	)
	_visual_resting[p_slot] = 1 if observed_resting else 0
	if observed_resting:
		_visual_previous_targets[p_slot] = target
		_visual_targets[p_slot] = target
		_visual_positions[p_slot] = target
		_visual_velocities[p_slot] = Vector2.ZERO
		_visual_segment_started_at[p_slot] = _visual_clock_seconds
		_visual_segment_durations[p_slot] = 0.0
		_visual_motion_phases[p_slot] = 0.0
		_visual_motion_scalars[p_slot] = 0.0
		_visual_last_target_observed_at[p_slot] = _visual_clock_seconds
		_visual_last_evaluated_at[p_slot] = _visual_clock_seconds
		return

	if not position_changed:
		return

	var logical_displacement: Vector2 = target - previous_target
	var current_visual_position: Vector2 = _sample_visual_position(
		p_slot,
		_visual_clock_seconds
	)
	var configured_interval: float = maxf(
		creature_update_interval,
		MIN_EFFECTIVE_MOTION_INTERVAL
	)
	var duration: float = clampf(
		float(_visual_segment_durations[p_slot]),
		MIN_EFFECTIVE_MOTION_INTERVAL,
		MAX_EFFECTIVE_MOTION_INTERVAL
	)
	if duration <= MIN_EFFECTIVE_MOTION_INTERVAL:
		duration = configured_interval

	_visual_previous_targets[p_slot] = previous_target
	_visual_targets[p_slot] = target
	_visual_segment_started_at[p_slot] = _visual_clock_seconds
	_visual_last_target_observed_at[p_slot] = _visual_clock_seconds
	_visual_last_evaluated_at[p_slot] = _visual_clock_seconds
	_motion_target_update_count += 1

	var teleport: bool = (
		logical_displacement.length()
		>= maxf(motion_teleport_distance, 0.001)
	)
	if teleport or resting_changed:
		_visual_previous_targets[p_slot] = target
		_visual_positions[p_slot] = target
		_visual_velocities[p_slot] = Vector2.ZERO
		_visual_segment_durations[p_slot] = 0.0
		_visual_last_rendered_valid[p_slot] = 0
		_visual_last_rendered_ids[p_slot] = p_creature.id
		_visual_motion_phases[p_slot] = 0.0
		_visual_motion_scalars[p_slot] = 0.0
		return

	_visual_previous_targets[p_slot] = current_visual_position
	_visual_positions[p_slot] = current_visual_position
	_visual_segment_durations[p_slot] = duration
	_visual_velocities[p_slot] = (
		(target - current_visual_position) / duration
	)


func _initialize_visual_slot(
	p_slot: int,
	p_creature: CreatureStateScript
) -> void:
	var target: Vector2 = p_creature.position
	var yaw: float = 0.0
	if p_creature.last_movement.length_squared() > 0.0001:
		yaw = atan2(
			p_creature.last_movement.x,
			p_creature.last_movement.y
		)
	_visual_creatures[p_slot] = p_creature
	_visual_ids[p_slot] = p_creature.id
	_visual_previous_targets[p_slot] = target
	_visual_positions[p_slot] = target
	_visual_targets[p_slot] = target
	_visual_velocities[p_slot] = Vector2.ZERO
	_visual_yaws[p_slot] = yaw
	_visual_target_yaws[p_slot] = yaw
	_visual_motion_phases[p_slot] = 0.0
	_visual_motion_scalars[p_slot] = 0.0
	_visual_segment_started_at[p_slot] = _visual_clock_seconds
	_visual_segment_durations[p_slot] = maxf(
		creature_update_interval,
		MIN_EFFECTIVE_MOTION_INTERVAL
	)
	_visual_last_target_observed_at[p_slot] = _visual_clock_seconds
	_visual_last_logic_observed_at[p_slot] = _visual_clock_seconds
	_visual_last_evaluated_at[p_slot] = _visual_clock_seconds
	_visual_last_observed_ages[p_slot] = p_creature.age
	_visual_resting[p_slot] = 1 if p_creature.resting else 0
	_visual_lods[p_slot] = CREATURE_LOD0
	_visual_visible[p_slot] = 0
	_visual_seen_epochs[p_slot] = _visual_observation_epoch
	_visual_last_rendered_positions[p_slot] = _visual_world_position(
		target,
		0.0
	)
	_visual_last_rendered_valid[p_slot] = 0
	_visual_cached_ground_heights[p_slot] = _cached_height_at_grid_position(
		target
	)
	_refresh_cached_visual_data(p_slot, p_creature)


func _acquire_visual_slot(p_creature: CreatureStateScript) -> int:
	if (
		p_creature == null
		or _visual_pool_size >= MAX_RENDER_CREATURE_INSTANCES
	):
		return -1
	var slot: int = _visual_pool_size
	_visual_pool_size += 1
	_visual_slot_by_id[p_creature.id] = slot
	_initialize_visual_slot(slot, p_creature)
	_visual_pool_dirty_since_membership = true
	return slot


func _remove_visual_slot_by_id(p_creature_id: int) -> void:
	var slot: int = _visual_slot_by_id.get(p_creature_id, -1)
	if slot >= 0:
		_remove_visual_slot(slot)


func _remove_visual_slot(p_slot: int) -> void:
	if p_slot < 0 or p_slot >= _visual_pool_size:
		return
	var removed_id: int = int(_visual_ids[p_slot])
	_lod_membership_dirty[int(_visual_lods[p_slot])] = 1
	_visual_slot_by_id.erase(removed_id)
	var last_slot: int = _visual_pool_size - 1
	if p_slot != last_slot:
		_copy_visual_slot(last_slot, p_slot)
		var moved_id: int = int(_visual_ids[p_slot])
		_visual_slot_by_id[moved_id] = p_slot
	_visual_creatures[last_slot] = null
	_visual_ids[last_slot] = -1
	_visual_pool_size -= 1
	_visual_pool_dirty_since_membership = true


func _copy_visual_slot(p_source: int, p_target: int) -> void:
	_visual_creatures[p_target] = _visual_creatures[p_source]
	_visual_ids[p_target] = _visual_ids[p_source]
	_visual_previous_targets[p_target] = _visual_previous_targets[p_source]
	_visual_positions[p_target] = _visual_positions[p_source]
	_visual_targets[p_target] = _visual_targets[p_source]
	_visual_velocities[p_target] = _visual_velocities[p_source]
	_visual_yaws[p_target] = _visual_yaws[p_source]
	_visual_target_yaws[p_target] = _visual_target_yaws[p_source]
	_visual_motion_phases[p_target] = _visual_motion_phases[p_source]
	_visual_motion_scalars[p_target] = _visual_motion_scalars[p_source]
	_visual_segment_started_at[p_target] = _visual_segment_started_at[p_source]
	_visual_segment_durations[p_target] = _visual_segment_durations[p_source]
	_visual_last_target_observed_at[p_target] = _visual_last_target_observed_at[p_source]
	_visual_last_logic_observed_at[p_target] = _visual_last_logic_observed_at[p_source]
	_visual_last_evaluated_at[p_target] = _visual_last_evaluated_at[p_source]
	_visual_last_observed_ages[p_target] = _visual_last_observed_ages[p_source]
	_visual_resting[p_target] = _visual_resting[p_source]
	_visual_lods[p_target] = _visual_lods[p_source]
	_visual_visible[p_target] = _visual_visible[p_source]
	_visual_seen_epochs[p_target] = _visual_seen_epochs[p_source]
	_visual_last_rendered_positions[p_target] = _visual_last_rendered_positions[p_source]
	_visual_last_rendered_valid[p_target] = _visual_last_rendered_valid[p_source]
	_visual_last_rendered_ids[p_target] = _visual_last_rendered_ids[p_source]
	_visual_cached_ground_heights[p_target] = _visual_cached_ground_heights[p_source]
	_visual_cached_scales[p_target] = _visual_cached_scales[p_source]
	_visual_cached_colors[p_target] = _visual_cached_colors[p_source]
	_visual_cached_custom_data[p_target] = _visual_cached_custom_data[p_source]


func _refresh_creature_membership(p_force_full: bool = true) -> bool:
	var started_usec: int = Time.get_ticks_usec()
	_membership_refresh_count += 1
	_lod0_creature_ids.clear()
	_lod1_creature_ids.clear()
	_lod2_creature_ids.clear()
	_last_published_total_count = 0
	_last_published_submitted_count = 0

	var camera: Camera3D = _get_active_camera()
	var viewport_rect: Rect2 = _get_visible_viewport_rect()
	var selected_is_alive: bool = _selected_creature_is_alive()
	var slice_count: int = maxi(creature_reclassification_slices, 1)
	var active_slice: int = _membership_slice % slice_count
	var membership_changed: bool = _visual_pool_dirty_since_membership
	var creature_index: int = 0

	for creature: CreatureStateScript in _creatures.creatures:
		creature_index += 1
		if creature == null or not creature.alive:
			continue
		_last_published_total_count += 1
		var slot: int = _visual_slot_by_id.get(creature.id, -1)
		if slot < 0:
			continue
		var is_selected: bool = (
			selected_is_alive and creature.id == _selected_creature_id
		)
		var should_reclassify: bool = (
			p_force_full
			or is_selected
			or (creature_index - 1) % slice_count == active_slice
		)
		if not should_reclassify:
			continue

		var was_visible: bool = int(_visual_visible[slot]) != 0
		var previous_lod: int = int(_visual_lods[slot])
		_refresh_cached_visual_data(slot, creature)
		var projection_transform: Transform3D = _visual_creature_transform(
			slot,
			0.0,
			false
		)
		var lod: int = CREATURE_LOD0
		var visible: bool = true
		if not is_selected and is_instance_valid(camera):
			var view_data: Vector2 = _project_creature_to_camera(
				camera,
				viewport_rect,
				projection_transform
			)
			visible = view_data.x > 0.0
			if visible:
				lod = classify_creature_lod(view_data.y)

		_visual_visible[slot] = 1 if visible else 0
		_visual_lods[slot] = lod
		if not was_visible and visible:
			_lod_membership_dirty[lod] = 1
			membership_changed = true
		elif was_visible and not visible:
			_lod_membership_dirty[previous_lod] = 1
			_visual_last_rendered_valid[slot] = 0
			membership_changed = true
		elif visible and previous_lod != lod:
			_lod_membership_dirty[previous_lod] = 1
			_lod_membership_dirty[lod] = 1
			membership_changed = true

	var submission_limit: int = mini(
		maxi(max_creature_instances, 0),
		MAX_RENDER_CREATURE_INSTANCES
	)
	if selected_is_alive:
		submission_limit = maxi(submission_limit, 1)
	var unselected_slots: int = maxi(
		submission_limit - (1 if selected_is_alive else 0),
		0
	)
	var submitted_unselected: int = 0
	for creature: CreatureStateScript in _creatures.creatures:
		if creature == null or not creature.alive:
			continue
		var slot: int = _visual_slot_by_id.get(creature.id, -1)
		if (
			slot < 0
			or int(_visual_visible[slot]) == 0
		):
			continue
		var is_selected: bool = (
			selected_is_alive and creature.id == _selected_creature_id
		)
		if not is_selected:
			if submitted_unselected >= unselected_slots:
				_visual_visible[slot] = 0
				_visual_last_rendered_valid[slot] = 0
				_lod_membership_dirty[int(_visual_lods[slot])] = 1
				membership_changed = true
				continue
			submitted_unselected += 1
		_append_creature_lod_id(
			int(_visual_lods[slot]),
			creature.id
		)
		_last_published_submitted_count += 1

	_visual_pool_dirty_since_membership = false
	if not p_force_full:
		_membership_slice = (_membership_slice + 1) % slice_count
	var elapsed_usec: int = Time.get_ticks_usec() - started_usec
	_motion_refresh_usec_sum += elapsed_usec
	_motion_refresh_samples += 1
	_motion_refresh_usec_max = maxi(_motion_refresh_usec_max, elapsed_usec)
	return membership_changed


func _append_creature_lod_id(p_lod: int, p_creature_id: int) -> void:
	match p_lod:
		CREATURE_LOD0:
			_lod0_creature_ids.append(p_creature_id)
		CREATURE_LOD1:
			_lod1_creature_ids.append(p_creature_id)
		_:
			_lod2_creature_ids.append(p_creature_id)


func _upload_all_creature_lods() -> void:
	for lod: int in range(CREATURE_LOD_COUNT):
		_update_creature_lod(lod, true)
	_lod_membership_dirty.fill(0)


func _upload_dirty_creature_lods() -> void:
	for lod: int in range(CREATURE_LOD_COUNT):
		if int(_lod_membership_dirty[lod]) == 0:
			continue
		_update_creature_lod(lod, true)
		_lod_membership_dirty[lod] = 0


func _update_creature_lod(
	p_lod: int,
	p_force_upload: bool = false
) -> void:
	var started_usec: int = Time.get_ticks_usec()
	var creature_ids: PackedInt32Array = _creature_lod_ids(p_lod)
	if creature_ids.is_empty() and not p_force_upload:
		_record_lod_update(p_lod)
		var skipped_usec: int = Time.get_ticks_usec() - started_usec
		_motion_upload_usec_sum += skipped_usec
		_motion_upload_samples += 1
		_motion_upload_usec_max = maxi(
			_motion_upload_usec_max,
			skipped_usec
		)
		return

	_clear_creature_lod_scratch(p_lod)
	for creature_id: int in creature_ids:
		var slot: int = _visual_slot_by_id.get(creature_id, -1)
		if slot < 0 or slot >= _visual_pool_size:
			continue
		var creature: CreatureStateScript = _visual_creatures[slot]
		if (
			creature == null
			or not creature.alive
			or int(_visual_lods[slot]) != p_lod
			or int(_visual_visible[slot]) == 0
		):
			continue
		_observe_visual_slot(slot, creature)
		_evaluate_visual_slot(slot, p_lod, _visual_clock_seconds)
		if _detailed_creature_ids.has(creature.id):
			continue
		var transform: Transform3D = _visual_creature_transform(
			slot,
			_visual_bob_amplitude(p_lod)
		)
		_record_visual_jump(slot, transform.origin)
		var color: Color = _creature_motion_color(
			_visual_cached_colors[slot],
			float(_visual_motion_scalars[slot])
		)
		var custom_data: Color = _visual_cached_custom_data[slot]
		_append_creature_lod_data(
			p_lod,
			transform,
			color,
			custom_data
		)

	_lod0_buffer = _upload_creature_lod(
		_creature_multimesh_instance,
		_lod0_transforms,
		_lod0_colors,
		_lod0_custom_data,
		_lod0_buffer
	) if p_lod == CREATURE_LOD0 else _lod0_buffer
	_lod1_buffer = _upload_creature_lod(
		_creature_lod1_multimesh_instance,
		_lod1_transforms,
		_lod1_colors,
		_lod1_custom_data,
		_lod1_buffer
	) if p_lod == CREATURE_LOD1 else _lod1_buffer
	_lod2_buffer = _upload_creature_lod(
		_creature_lod2_multimesh_instance,
		_lod2_transforms,
		_lod2_colors,
		_lod2_custom_data,
		_lod2_buffer
	) if p_lod == CREATURE_LOD2 else _lod2_buffer
	_record_lod_update(p_lod)
	_motion_buffer_uploads += 1
	var elapsed_usec: int = Time.get_ticks_usec() - started_usec
	_motion_upload_usec_sum += elapsed_usec
	_motion_upload_samples += 1
	_motion_upload_usec_max = maxi(_motion_upload_usec_max, elapsed_usec)


func _record_motion_observe_timing(p_elapsed_usec: int) -> void:
	_motion_observe_usec_sum += maxi(p_elapsed_usec, 0)
	_motion_observe_samples += 1
	_motion_observe_usec_max = maxi(
		_motion_observe_usec_max,
		p_elapsed_usec
	)


func _evaluate_visual_slot(
	p_slot: int,
	p_lod: int,
	p_now: float
) -> void:
	var delta: float = maxf(
		p_now - float(_visual_last_evaluated_at[p_slot]),
		0.0
	)
	var visual_position: Vector2 = _sample_visual_position(p_slot, p_now)
	_visual_positions[p_slot] = visual_position

	var yaw_weight: float = (
		1.0
		- exp(-maxf(motion_yaw_smoothing_rate, 0.0) * delta)
	)
	_visual_yaws[p_slot] = lerp_angle(
		float(_visual_yaws[p_slot]),
		float(_visual_target_yaws[p_slot]),
		yaw_weight
	)

	var segment_active: bool = (
		int(_visual_resting[p_slot]) == 0
		and float(_visual_segment_durations[p_slot]) > 0.0
		and p_now
			< (
				float(_visual_segment_started_at[p_slot])
				+ float(_visual_segment_durations[p_slot])
			)
	)
	var visual_velocity: Vector2 = Vector2.ZERO
	if segment_active:
		visual_velocity = (
			_visual_targets[p_slot]
			- _visual_previous_targets[p_slot]
		) / maxf(
			float(_visual_segment_durations[p_slot]),
			MIN_EFFECTIVE_MOTION_INTERVAL
		)
	_visual_velocities[p_slot] = visual_velocity

	# Longer strides give heavier bodies less bounce at the same visual speed.
	var body_size: float = _visual_cached_scales[p_slot].y / CREATURE_BASE_VISUAL_SCALE
	var gait_speed: float = visual_velocity.length() * (1.0 - 0.55 * (body_size - 1.0))
	var motion_scalar: float = clampf(
		gait_speed / maxf(motion_speed_reference, 0.001),
		0.0,
		1.0
	)
	_visual_motion_scalars[p_slot] = motion_scalar
	if int(_visual_resting[p_slot]) != 0:
		_visual_motion_phases[p_slot] = 0.0
		_visual_motion_scalars[p_slot] = 0.0
	elif motion_scalar > 0.0:
		_visual_motion_phases[p_slot] = fposmod(
			float(_visual_motion_phases[p_slot])
			+ gait_speed
				* maxf(motion_stride_cycles_per_grid_unit, 0.0)
				* TAU
				* delta,
			TAU
		)
	_visual_last_evaluated_at[p_slot] = p_now


func _sample_visual_position(p_slot: int, p_now: float) -> Vector2:
	if (
		int(_visual_resting[p_slot]) != 0
		or float(_visual_segment_durations[p_slot]) <= 0.0
	):
		return _visual_targets[p_slot]
	var duration: float = maxf(
		float(_visual_segment_durations[p_slot]),
		MIN_EFFECTIVE_MOTION_INTERVAL
	)
	var progress: float = clampf(
		(p_now - float(_visual_segment_started_at[p_slot])) / duration,
		0.0,
		1.0
	)
	return _visual_previous_targets[p_slot].lerp(
		_visual_targets[p_slot],
		progress
	)


func _sample_visual_bob(p_slot: int, p_lod: int) -> float:
	var amplitude: float = _visual_bob_amplitude(p_lod)
	if (
		amplitude <= 0.0
		or int(_visual_resting[p_slot]) != 0
	):
		return 0.0
	return (
		absf(sin(float(_visual_motion_phases[p_slot])))
		* amplitude
		* float(_visual_motion_scalars[p_slot])
	)


func _visual_world_position(
	p_grid_position: Vector2,
	p_bob_offset: float
) -> Vector3:
	var grid_x: float = p_grid_position.x
	var grid_z: float = p_grid_position.y
	return Vector3(
		grid_x * cell_size,
		_cached_height_at_grid_position(p_grid_position) + 0.045 + p_bob_offset,
		grid_z * cell_size
	)


func _visual_creature_transform(
	p_slot: int,
	p_bob_amplitude: float,
	p_sample_terrain: bool = true
) -> Transform3D:
	var visual_position: Vector2 = _sample_visual_position(
		p_slot,
		_visual_clock_seconds
	)
	var bob: float = (
		_sample_visual_bob(p_slot, int(_visual_lods[p_slot]))
		if p_bob_amplitude > 0.0
		else 0.0
	)
	var ground_height: float = float(
		_visual_cached_ground_heights[p_slot]
	)
	if p_sample_terrain:
		ground_height = _cached_height_at_grid_position(visual_position)
		_visual_cached_ground_heights[p_slot] = ground_height
	return Transform3D(
		Basis.from_scale(_visual_cached_scales[p_slot])
			.rotated(Vector3.UP, float(_visual_yaws[p_slot])),
		Vector3(
			visual_position.x * cell_size,
			ground_height + 0.045 + bob,
			visual_position.y * cell_size
		)
	)


func _creature_visual_scale(p_phenotype: PhenotypeScript) -> Vector3:
	var height: float = CREATURE_BASE_VISUAL_SCALE * p_phenotype.body_size
	var length: float = height * lerpf(0.82, 1.22, p_phenotype.fat_reserve)
	var breadth: float = 1.04 + 0.40 * (p_phenotype.body_size - 1.0)
	return Vector3(length * breadth, height, length)


func _refresh_cached_visual_data(
	p_slot: int,
	p_creature: CreatureStateScript
) -> void:
	var phenotype: PhenotypeScript = _creature_phenotype(p_creature)
	_visual_cached_scales[p_slot] = _creature_visual_scale(phenotype)
	_visual_cached_colors[p_slot] = _creature_color(
		p_creature,
		phenotype
	)
	_visual_cached_custom_data[p_slot] = _creature_custom_data(
		phenotype
	)


func _record_visual_jump(p_slot: int, p_world_position: Vector3) -> void:
	if (
		int(_visual_last_rendered_valid[p_slot]) != 0
		and int(_visual_last_rendered_ids[p_slot]) == int(_visual_ids[p_slot])
	):
		var distance: float = p_world_position.distance_to(
			_visual_last_rendered_positions[p_slot]
		)
		if distance > _max_visual_jump:
			_max_visual_jump = distance
			_max_visual_jump_creature_id = int(_visual_ids[p_slot])
			_max_visual_jump_from = _visual_last_rendered_positions[p_slot]
			_max_visual_jump_to = p_world_position
			_max_visual_jump_previous_target = _visual_previous_targets[p_slot]
			_max_visual_jump_target = _visual_targets[p_slot]
	_visual_last_rendered_positions[p_slot] = p_world_position
	_visual_last_rendered_valid[p_slot] = 1
	_visual_last_rendered_ids[p_slot] = int(_visual_ids[p_slot])


func _record_lod_update(p_lod: int) -> void:
	var previous_time: float = float(_lod_last_update_times[p_lod])
	if previous_time >= 0.0 and _visual_clock_seconds > previous_time:
		_lod_update_interval_sums[p_lod] += (
			_visual_clock_seconds - previous_time
		)
		_lod_update_interval_samples[p_lod] += 1
	_lod_last_update_times[p_lod] = _visual_clock_seconds
	_lod_update_counts[p_lod] += 1


func _lod_measured_hz(p_lod: int) -> float:
	var samples: int = int(_lod_update_interval_samples[p_lod])
	if samples <= 0:
		return 0.0
	return float(samples) / maxf(
		float(_lod_update_interval_sums[p_lod]),
		0.000001
	)


func _lod_motion_update_hz(p_lod: int) -> float:
	match p_lod:
		CREATURE_LOD0:
			var close_rate: float = clampf(
				lod0_motion_update_hz if is_finite(lod0_motion_update_hz) else 60.0,
				1.0,
				240.0
			)
			return minf(close_rate, 45.0) if _visual_pool_size > 500 else close_rate
		CREATURE_LOD1:
			var medium_rate: float = clampf(
				lod1_motion_update_hz if is_finite(lod1_motion_update_hz) else 24.0,
				1.0,
				240.0
			)
			var camera: Camera3D = _get_active_camera()
			return minf(
				medium_rate,
				18.0
			) if (
				camera != null
				and camera.projection == Camera3D.PROJECTION_ORTHOGONAL
				and camera.size >= 56.0
			) else medium_rate
		_:
			return clampf(
				lod2_motion_update_hz if is_finite(lod2_motion_update_hz) else 18.0,
				1.0,
				240.0
			)


func _lod_motion_update_interval(p_lod: int) -> float:
	return 1.0 / _lod_motion_update_hz(p_lod)


func _visual_bob_amplitude(p_lod: int) -> float:
	match p_lod:
		CREATURE_LOD0:
			return maxf(lod0_motion_bob, 0.0)
		CREATURE_LOD1:
			return maxf(lod1_motion_bob, 0.0)
		_:
			return 0.0


func _creature_motion_color(
	p_creature_color: Color,
	p_motion_scalar: float
) -> Color:
	var sex_quantized: int = roundi(
		clampf(p_creature_color.a, 0.0, 1.0)
		* float(MOTION_COLOR_SEX_LEVELS)
	)
	var motion_quantized: int = roundi(
		clampf(p_motion_scalar, 0.0, 1.0)
		* float(MOTION_COLOR_MOTION_LEVELS)
	)
	var packed: int = (
		sex_quantized
		+ motion_quantized * MOTION_COLOR_SEX_STATES
	)
	return Color(
		p_creature_color.r,
		p_creature_color.g,
		p_creature_color.b,
		float(packed) / 255.0
	)


func _get_active_camera() -> Camera3D:
	var viewport: Viewport = get_viewport()
	return (
		viewport.get_camera_3d()
		if viewport != null and is_inside_tree()
		else null
	)


func _get_visible_viewport_rect() -> Rect2:
	var viewport: Viewport = get_viewport()
	return viewport.get_visible_rect() if viewport != null else Rect2()


func _creature_lod_ids(p_lod: int) -> PackedInt32Array:
	match p_lod:
		CREATURE_LOD0:
			return _lod0_creature_ids
		CREATURE_LOD1:
			return _lod1_creature_ids
		_:
			return _lod2_creature_ids


func _reset_lod_update_accumulators() -> void:
	_lod_update_accumulators.fill(0.0)


func _clear_creature_lod_scratch(p_lod: int) -> void:
	match p_lod:
		CREATURE_LOD0:
			_lod0_transforms.clear()
			_lod0_colors.clear()
			_lod0_custom_data.clear()
		CREATURE_LOD1:
			_lod1_transforms.clear()
			_lod1_colors.clear()
			_lod1_custom_data.clear()
		_:
			_lod2_transforms.clear()
			_lod2_colors.clear()
			_lod2_custom_data.clear()


func _find_creature_by_id(p_creature_id: int) -> CreatureStateScript:
	if _creatures == null:
		return null
	for creature: CreatureStateScript in _creatures.creatures:
		if creature != null and creature.id == p_creature_id and creature.alive:
			return creature
	return null


func _allocate_visual_pool_storage() -> void:
	var capacity: int = MAX_RENDER_CREATURE_INSTANCES
	_visual_ids.resize(capacity)
	_visual_previous_targets.resize(capacity)
	_visual_positions.resize(capacity)
	_visual_targets.resize(capacity)
	_visual_velocities.resize(capacity)
	_visual_yaws.resize(capacity)
	_visual_target_yaws.resize(capacity)
	_visual_motion_phases.resize(capacity)
	_visual_motion_scalars.resize(capacity)
	_visual_segment_started_at.resize(capacity)
	_visual_segment_durations.resize(capacity)
	_visual_last_target_observed_at.resize(capacity)
	_visual_last_logic_observed_at.resize(capacity)
	_visual_last_evaluated_at.resize(capacity)
	_visual_last_observed_ages.resize(capacity)
	_visual_resting.resize(capacity)
	_visual_lods.resize(capacity)
	_visual_visible.resize(capacity)
	_visual_seen_epochs.resize(capacity)
	_visual_last_rendered_positions.resize(capacity)
	_visual_last_rendered_valid.resize(capacity)
	_visual_last_rendered_ids.resize(capacity)
	_visual_cached_ground_heights.resize(capacity)
	_visual_cached_scales.resize(capacity)
	_visual_cached_colors.resize(capacity)
	_visual_cached_custom_data.resize(capacity)
	_visual_creatures.resize(capacity)


func _clear_visual_pool_storage() -> void:
	_visual_slot_by_id.clear()
	_visual_creatures.clear()
	_visual_ids.clear()
	_visual_previous_targets.clear()
	_visual_positions.clear()
	_visual_targets.clear()
	_visual_velocities.clear()
	_visual_yaws.clear()
	_visual_target_yaws.clear()
	_visual_motion_phases.clear()
	_visual_motion_scalars.clear()
	_visual_segment_started_at.clear()
	_visual_segment_durations.clear()
	_visual_last_target_observed_at.clear()
	_visual_last_logic_observed_at.clear()
	_visual_last_evaluated_at.clear()
	_visual_last_observed_ages.clear()
	_visual_resting.clear()
	_visual_lods.clear()
	_visual_visible.clear()
	_visual_seen_epochs.clear()
	_visual_last_rendered_positions.clear()
	_visual_last_rendered_valid.clear()
	_visual_last_rendered_ids.clear()
	_visual_cached_ground_heights.clear()
	_visual_cached_scales.clear()
	_visual_cached_colors.clear()
	_visual_cached_custom_data.clear()
	_lod0_creature_ids.clear()
	_lod1_creature_ids.clear()
	_lod2_creature_ids.clear()
	_visual_pool_size = 0
	_visual_pool_dirty_since_membership = false


func _clear_creature_scratch() -> void:
	_lod0_transforms.clear()
	_lod0_colors.clear()
	_lod0_custom_data.clear()
	_lod1_transforms.clear()
	_lod1_colors.clear()
	_lod1_custom_data.clear()
	_lod2_transforms.clear()
	_lod2_colors.clear()
	_lod2_custom_data.clear()


func _append_creature_lod_data(
	p_lod: int,
	p_transform: Transform3D,
	p_color: Color,
	p_custom_data: Color
) -> void:
	match p_lod:
		CREATURE_LOD0:
			_lod0_transforms.append(p_transform)
			_lod0_colors.append(p_color)
			_lod0_custom_data.append(p_custom_data)
		CREATURE_LOD1:
			_lod1_transforms.append(p_transform)
			_lod1_colors.append(p_color)
			_lod1_custom_data.append(p_custom_data)
		_:
			_lod2_transforms.append(p_transform)
			_lod2_colors.append(p_color)
			_lod2_custom_data.append(p_custom_data)


func _upload_creature_lod(
	p_instance: MultiMeshInstance3D,
	p_transforms: Array[Transform3D],
	p_colors: Array[Color],
	p_custom_data: Array[Color],
	p_buffer: PackedFloat32Array
) -> PackedFloat32Array:
	if p_instance == null or p_instance.multimesh == null:
		return p_buffer
	var multimesh: MultiMesh = p_instance.multimesh
	var count: int = p_transforms.size()
	var capacity: int = mini(
		maxi(max_creature_instances, 1),
		MAX_RENDER_CREATURE_INSTANCES
	)
	if multimesh.instance_count != capacity:
		multimesh.instance_count = capacity
	multimesh.visible_instance_count = count
	p_instance.visible = count > 0

	if DisplayServer.get_name().to_lower() != "headless":
		p_buffer = _fill_multimesh_buffer(
			p_buffer,
			p_transforms,
			p_colors,
			p_custom_data,
			capacity
		)
		multimesh.set_buffer(p_buffer)
		return p_buffer

	for index: int in range(count):
		multimesh.set_instance_transform(index, p_transforms[index])
		multimesh.set_instance_color(index, p_colors[index])
		multimesh.set_instance_custom_data(index, p_custom_data[index])
	return p_buffer


func _fill_multimesh_buffer(
	p_buffer: PackedFloat32Array,
	p_transforms: Array[Transform3D],
	p_colors: Array[Color],
	p_custom_data: Array[Color],
	p_capacity: int
) -> PackedFloat32Array:
	var expected_size: int = p_capacity * MULTIMESH_INSTANCE_FLOATS
	if p_buffer.size() != expected_size:
		p_buffer.resize(expected_size)

	for index: int in range(p_transforms.size()):
		var offset: int = index * MULTIMESH_INSTANCE_FLOATS
		var transform: Transform3D = p_transforms[index]
		var basis: Basis = transform.basis
		var origin: Vector3 = transform.origin
		p_buffer[offset] = basis.x.x
		p_buffer[offset + 1] = basis.y.x
		p_buffer[offset + 2] = basis.z.x
		p_buffer[offset + 3] = origin.x
		p_buffer[offset + 4] = basis.x.y
		p_buffer[offset + 5] = basis.y.y
		p_buffer[offset + 6] = basis.z.y
		p_buffer[offset + 7] = origin.y
		p_buffer[offset + 8] = basis.x.z
		p_buffer[offset + 9] = basis.y.z
		p_buffer[offset + 10] = basis.z.z
		p_buffer[offset + 11] = origin.z
		var color: Color = p_colors[index]
		p_buffer[offset + 12] = color.r
		p_buffer[offset + 13] = color.g
		p_buffer[offset + 14] = color.b
		p_buffer[offset + 15] = color.a
		var custom_data: Color = p_custom_data[index]
		p_buffer[offset + 16] = custom_data.r
		p_buffer[offset + 17] = custom_data.g
		p_buffer[offset + 18] = custom_data.b
		p_buffer[offset + 19] = custom_data.a
	return p_buffer


func _publish_render_profile(
	p_total_count: int,
	p_submitted_count: int,
	p_camera: Camera3D,
	p_viewport_rect: Rect2
) -> void:
	var lod0_count: int = _lod0_creature_ids.size()
	var lod1_count: int = _lod1_creature_ids.size()
	var lod2_count: int = _lod2_creature_ids.size()
	var visible_count: int = lod0_count + lod1_count + lod2_count
	var culled_count: int = maxi(p_total_count - visible_count, 0)
	var estimated_primitives: int = (
		lod0_count * int(_lod_triangle_counts[CREATURE_LOD0])
		+ lod1_count * int(_lod_triangle_counts[CREATURE_LOD1])
		+ lod2_count * int(_lod_triangle_counts[CREATURE_LOD2])
	)
	var zoom: float = 0.0
	var projection: String = "none"
	if is_instance_valid(p_camera):
		zoom = p_camera.size if p_camera.projection == Camera3D.PROJECTION_ORTHOGONAL else p_camera.fov
		projection = (
			"orthogonal"
			if p_camera.projection == Camera3D.PROJECTION_ORTHOGONAL
			else "perspective"
		)
	var viewport_size: Vector2i = Vector2i(
		roundi(p_viewport_rect.size.x),
		roundi(p_viewport_rect.size.y)
	)
	_render_profile = {
		"total_creatures": p_total_count,
		"visible_creatures": visible_count,
		"lod_creatures": visible_count,
		"culled_creatures": culled_count,
		"total_count": p_total_count,
		"visible_count": visible_count,
		"culled_count": culled_count,
		"lod_count": visible_count,
		"lod0_count": lod0_count,
		"lod1_count": lod1_count,
		"lod2_count": lod2_count,
		"lod_level_counts": {
			"lod0": lod0_count,
			"lod1": lod1_count,
			"lod2": lod2_count,
		},
		"submitted_instances": p_submitted_count,
		"estimated_primitives": estimated_primitives,
		"estimated_triangles": estimated_primitives,
		"camera_zoom": zoom,
		"camera_projection": projection,
		"viewport": "%dx%d" % [viewport_size.x, viewport_size.y],
		"viewport_width": viewport_size.x,
		"viewport_height": viewport_size.y,
		"cull_margin_pixels": maxf(creature_culling_margin_pixels, 0.0),
		"camera_present": 1 if is_instance_valid(p_camera) else 0,
		"camera_refreshes": _camera_refreshes,
		"triangles_per_lod": {
			"lod0": int(_lod_triangle_counts[CREATURE_LOD0]),
			"lod1": int(_lod_triangle_counts[CREATURE_LOD1]),
			"lod2": int(_lod_triangle_counts[CREATURE_LOD2]),
		},
		"motion_profile": get_motion_profile(),
	}


func _camera_view_changed() -> bool:
	var viewport: Viewport = get_viewport()
	var camera: Camera3D = (
		viewport.get_camera_3d()
		if viewport != null and is_inside_tree()
		else null
	)
	if not is_instance_valid(camera):
		_camera_signature_ready = false
		return false

	var transform: Transform3D = camera.global_transform
	var zoom: float = (
		camera.size
		if camera.projection == Camera3D.PROJECTION_ORTHOGONAL
		else camera.fov
	)
	var projection: int = camera.projection
	if (
		not _camera_signature_ready
		or projection != _last_camera_projection
		or absf(zoom - _last_camera_zoom) > 0.005
		or transform.origin.distance_squared_to(
			_last_camera_transform.origin
		) > 0.000001
		or transform.basis.x.distance_squared_to(
			_last_camera_transform.basis.x
		) > 0.0000001
		or transform.basis.y.distance_squared_to(
			_last_camera_transform.basis.y
		) > 0.0000001
		or transform.basis.z.distance_squared_to(
			_last_camera_transform.basis.z
		) > 0.0000001
	):
		_last_camera_transform = transform
		_last_camera_zoom = zoom
		_last_camera_projection = projection
		_camera_signature_ready = true
		return true
	return false


func _build_environment() -> void:
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.name = "LowPolyEnvironment"

	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.60, 0.80, 0.86)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("a7caff")
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color(0.58, 0.76, 0.82)
	environment.fog_light_energy = 1.0
	environment.fog_depth_begin = 145.0
	environment.fog_depth_end = 360.0
	environment.fog_depth_curve = 1.75
	environment.fog_sky_affect = 0.0
	world_environment.environment = environment
	_environment = environment
	add_child(world_environment)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "LowPolySun"
	sun.light_color = Color(1.0, 0.92, 0.76)
	sun.light_energy = 1.10
	sun.rotation_degrees = Vector3(-42.0, -18.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 235.0
	sun.shadow_opacity = 0.85
	sun.shadow_normal_bias = 0.8
	_sun = sun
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


func update_sky(p_daylight: float, p_rainfall: float, p_reduced_motion: bool) -> void:
	var day: float = smoothstep(0.12, 0.68, p_daylight)
	var rain: float = smoothstep(1.0, 1.8, p_rainfall)
	var dry: float = 1.0 - smoothstep(0.25, 1.0, p_rainfall)
	var sunlight: Color = Color("ffe5ab").lerp(Color("fff4dd"), day)
	sunlight = sunlight.lerp(Color("b6dfff"), rain).lerp(Color("ffd38a"), dry)
	_sun.light_color = Color("94aeed").lerp(sunlight, day)
	_sun.light_energy = lerpf(0.58, 1.13, day) * (1.0 - 0.46 * rain)
	_sun.rotation_degrees.x = lerpf(-30.0, -57.0, p_daylight)
	_environment.ambient_light_energy = lerpf(0.40, 0.53, day)
	_environment.ambient_light_color = Color("7694ed").lerp(Color("b0d2ff"), day)
	_environment.fog_depth_begin = lerpf(145.0, 65.0, rain)
	_environment.fog_light_color = Color("475d96").lerp(Color("9cddf1"), day)
	var surface := _terrain_mesh_instance.material_override as ShaderMaterial
	surface.set_shader_parameter("rain", 0.0 if p_reduced_motion else rain)
	surface.set_shader_parameter("motion", 0.0 if p_reduced_motion else 1.0)
	var foliage := _habitats[HABITAT_TREE].material_override as ShaderMaterial
	foliage.set_shader_parameter("sway_strength", 0.0 if p_reduced_motion else 0.042 + rain * 0.046)


func _update_selection_marker() -> void:
	if _selection_marker == null or _world == null or _creatures == null:
		return

	if _selected_creature_id < 0:
		_selection_marker.visible = false
		return

	for creature in _creatures.creatures:
		if not creature.alive or creature.id != _selected_creature_id:
			continue
		var selected_position: Vector3 = (
			get_creature_visual_world_position(creature.id)
		)
		if not is_finite(selected_position.x):
			selected_position = world_to_3d(creature.position)
		_selection_marker.position = selected_position + Vector3(
			0.0,
			0.025,
			0.0
		)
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

	var corner_width: int = _visual_sample_height_columns
	var corner_height: int = _visual_sample_height.size() / corner_width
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
			var position_grid := Vector2(x, y) / float(CREATURE_VISUAL_HEIGHT_SUBDIVISIONS)
			corner_positions[corner_index] = Vector3(
				position_grid.x * cell_size, _visual_sample_height[corner_index], position_grid.y * cell_size
			)
			corner_colors[corner_index] = _terrain_corner_color(x, y)
			corner_uvs[corner_index] = Vector2(_world.get_height_at_position(position_grid), 0.0)

	for y in range(corner_height):
		for x in range(corner_width):
			var corner_index: int = y * corner_width + x
			var left_index: int = y * corner_width + maxi(x - 1, 0)
			var right_index: int = y * corner_width + mini(x + 1, corner_width - 1)
			var top_index: int = maxi(y - 1, 0) * corner_width + x
			var bottom_index: int = mini(y + 1, corner_height - 1) * corner_width + x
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

	for y in range(corner_height - 1):
		for x in range(corner_width - 1):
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

	_extend_ocean(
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

	_terrain_mesh_instance = MeshInstance3D.new()
	_terrain_mesh_instance.name = "ContinuousEcologicalGrid"
	_terrain_mesh_instance.mesh = mesh
	_terrain_mesh_instance.material_override = material
	_terrain_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(_terrain_mesh_instance)

func _rebuild_height_cache() -> void:
	if _world == null:
		return
	var sample_width: int = (
		_world.width * CREATURE_VISUAL_HEIGHT_SUBDIVISIONS + 1
	)
	var sample_height: int = (
		_world.height * CREATURE_VISUAL_HEIGHT_SUBDIVISIONS + 1
	)
	_visual_sample_height_columns = sample_width
	_visual_sample_height.resize(sample_width * sample_height)
	for sample_y: int in range(sample_height):
		var grid_y: float = float(sample_y) / float(
			CREATURE_VISUAL_HEIGHT_SUBDIVISIONS
		)
		for sample_x: int in range(sample_width):
			var grid_x: float = float(sample_x) / float(
				CREATURE_VISUAL_HEIGHT_SUBDIVISIONS
			)
			var point := Vector2(grid_x, grid_y)
			var height: float = _height_at_grid_position(point)
			# Coast triangles can interpolate the sea floor even on the beach side.
			if height < SEA_LEVEL and _touches_ocean(point):
				height = SEA_LEVEL
			_visual_sample_height[sample_y * sample_width + sample_x] = height


func _touches_ocean(point: Vector2) -> bool:
	for y: int in range(floori(point.y), mini(ceili(point.y) + 1, _world.height)):
		for x: int in range(floori(point.x), mini(ceili(point.x) + 1, _world.width)):
			if _world.get_terrain_at(x, y) == WorldGridScript.TerrainType.OCEAN:
				return true
	return point.x >= _world.width or point.y >= _world.height


func _cached_height_at_grid_position(p_grid_position: Vector2) -> float:
	if _world == null or _visual_sample_height.is_empty():
		return _height_at_grid_position(p_grid_position)
	var sample_x: float = (
		clampf(
			p_grid_position.x,
			0.0,
			float(_world.width)
		)
		* float(CREATURE_VISUAL_HEIGHT_SUBDIVISIONS)
	)
	var sample_y: float = (
		clampf(
			p_grid_position.y,
			0.0,
			float(_world.height)
		)
		* float(CREATURE_VISUAL_HEIGHT_SUBDIVISIONS)
	)
	var x0: int = clampi(
		floori(sample_x),
		0,
		_visual_sample_height_columns - 1
	)
	var y0: int = clampi(
		floori(sample_y),
		0,
		_visual_sample_height.size() / _visual_sample_height_columns - 1
	)
	var x1: int = mini(x0 + 1, _visual_sample_height_columns - 1)
	var row_count: int = (
		_visual_sample_height.size() / _visual_sample_height_columns
	)
	var y1: int = mini(y0 + 1, row_count - 1)
	var tx: float = sample_x - float(x0)
	var ty: float = sample_y - float(y0)
	# Same top-left to bottom-right diagonal as the visible triangles.
	var a: float = _visual_sample_height[y0 * _visual_sample_height_columns + x0]
	var c: float = _visual_sample_height[y1 * _visual_sample_height_columns + x1]
	if tx > ty:
		var b: float = _visual_sample_height[y0 * _visual_sample_height_columns + x1]
		return a * (1.0 - tx) + b * (tx - ty) + c * ty
	var d: float = _visual_sample_height[y1 * _visual_sample_height_columns + x0]
	return a * (1.0 - ty) + d * (ty - tx) + c * tx


func _build_resources() -> void:
	for habitat: MultiMeshInstance3D in _habitats:
		habitat.free()
	_habitats.clear()
	var habitat_material: ShaderMaterial = ShaderMaterial.new()
	habitat_material.shader = VegetationShader
	for kind: int in range(HABITAT_CACTUS + 1):
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = _create_habitat_mesh(kind)
		var instance := MultiMeshInstance3D.new()
		instance.name = "RenewableFoodInstances" if kind == HABITAT_FOOD else "Habitat%d" % kind
		instance.multimesh = multimesh
		instance.material_override = habitat_material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		add_child(instance)
		_habitats.append(instance)


func _build_creatures() -> void:
	_build_detailed_creature_pool()
	if is_instance_valid(_creature_multimesh_instance):
		_creature_multimesh_instance.free()
	if is_instance_valid(_creature_lod1_multimesh_instance):
		_creature_lod1_multimesh_instance.free()
	if is_instance_valid(_creature_lod2_multimesh_instance):
		_creature_lod2_multimesh_instance.free()

	var creature_material: ShaderMaterial = ShaderMaterial.new()
	creature_material.shader = CreatureShader

	_creature_multimesh_instance = _build_creature_lod_surface(
		"CreatureInstances",
		_create_creature_mesh_lod0(),
		creature_material,
		CREATURE_LOD0
	)
	_creature_lod1_multimesh_instance = _build_creature_lod_surface(
		"CreatureInstancesLOD1",
		_create_creature_mesh_lod1(),
		creature_material,
		CREATURE_LOD1
	)
	_creature_lod2_multimesh_instance = _build_creature_lod_surface(
		"CreatureInstancesLOD2",
		_create_creature_mesh_lod2(),
		creature_material,
		CREATURE_LOD2
	)


func _build_detailed_creature_pool() -> void:
	_clear_detailed_creatures()
	for index in range(maxi(max_detailed_creatures, 0)):
		var rig: DetailedCreatureRigScript = DetailedCreatureRigScript.new()
		rig.name = "DetailedCreature%d" % index
		rig.life_form = _life_form
		rig.visible = false
		add_child(rig)
		_detailed_creature_rigs.append(rig)


func _clear_detailed_creatures() -> void:
	for rig: DetailedCreatureRigScript in _detailed_creature_rigs:
		if is_instance_valid(rig):
			rig.free()
	_detailed_creature_rigs.clear()
	_detailed_creature_ids.clear()


func _update_detailed_creatures() -> void:
	_detailed_creature_ids.clear()
	if _creatures == null or _detailed_creature_rigs.is_empty():
		return
	var camera: Camera3D = _get_active_camera()
	var close_view: bool = (
		camera != null
		and camera.projection == Camera3D.PROJECTION_ORTHOGONAL
		and camera.size <= detailed_creature_zoom
	)
	var selected_alive: bool = _selected_creature_is_alive()
	var candidates: Array[CreatureStateScript] = []
	for creature: CreatureStateScript in _creatures.creatures:
		if creature == null or not creature.alive:
			continue
		var slot: int = _visual_slot_by_id.get(creature.id, -1)
		if slot < 0 or int(_visual_visible[slot]) == 0:
			continue
		if close_view and int(_visual_lods[slot]) == CREATURE_LOD0:
			candidates.append(creature)
		elif selected_alive and creature.id == _selected_creature_id:
			candidates.append(creature)

	candidates.sort_custom(
		func(a: CreatureStateScript, b: CreatureStateScript) -> bool:
			if a.id == _selected_creature_id:
				return true
			if b.id == _selected_creature_id:
				return false
			return a.id < b.id
	)
	var pool_limit: int = mini(candidates.size(), _detailed_creature_rigs.size())
	for index in range(_detailed_creature_rigs.size()):
		var rig: DetailedCreatureRigScript = _detailed_creature_rigs[index]
		if index >= pool_limit:
			rig.visible = false
			continue
		var creature: CreatureStateScript = candidates[index]
		var slot: int = _visual_slot_by_id.get(creature.id, -1)
		if slot < 0:
			rig.visible = false
			continue
		_detailed_creature_ids[creature.id] = true
		var presentation: Dictionary = CreaturePresentationScript.describe(creature)
		var attention_position: Variant = null
		var attention_id: int = int(presentation.get("attention_id", -1))
		if attention_id >= 0:
			var attention_slot: int = _visual_slot_by_id.get(attention_id, -1)
			if attention_slot >= 0:
				attention_position = _visual_world_position(
					_sample_visual_position(
						attention_slot,
						_visual_clock_seconds
					),
					0.0
				)
		rig.set_tint(_visual_cached_colors[slot])
		rig.sync_pose(
			creature,
			_visual_creature_transform(slot, 0.0),
			presentation,
			_visual_clock_seconds,
			attention_position
		)


func get_detailed_creature_ids() -> Array[int]:
	var result: Array[int] = []
	for creature_id: int in _detailed_creature_ids:
		result.append(creature_id)
	result.sort()
	return result


func _build_creature_lod_surface(
	p_name: String,
	p_mesh: ArrayMesh,
	p_material: ShaderMaterial,
	p_lod: int
) -> MultiMeshInstance3D:
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.instance_count = mini(
		maxi(max_creature_instances, 1),
		MAX_RENDER_CREATURE_INSTANCES
	)
	multimesh.visible_instance_count = 0
	multimesh.mesh = p_mesh
	_lod_triangle_counts[p_lod] = _mesh_triangle_count(p_mesh)

	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.name = p_name
	instance.multimesh = multimesh
	instance.material_override = p_material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	instance.set_meta("creature_lod", p_lod)
	instance.visible = false
	add_child(instance)
	return instance

func set_creatures_visible(p_visible: bool) -> void:
	_creatures_visible = p_visible
	if _creature_multimesh_instance != null:
		_creature_multimesh_instance.visible = p_visible and (
			_creature_multimesh_instance.multimesh.visible_instance_count > 0
		)
	if _creature_lod1_multimesh_instance != null:
		_creature_lod1_multimesh_instance.visible = p_visible and (
			_creature_lod1_multimesh_instance.multimesh.visible_instance_count > 0
		)
	if _creature_lod2_multimesh_instance != null:
		_creature_lod2_multimesh_instance.visible = p_visible and (
			_creature_lod2_multimesh_instance.multimesh.visible_instance_count > 0
		)
	for rig: DetailedCreatureRigScript in _detailed_creature_rigs:
		if is_instance_valid(rig):
			rig.visible = false
	_detailed_creature_ids.clear()
	_update_selection_marker()

func are_creatures_visible() -> bool:
	return _creatures_visible


func _mesh_triangle_count(p_mesh: Mesh) -> int:
	if p_mesh == null:
		return 0
	var triangles: int = 0
	for surface: int in range(p_mesh.get_surface_count()):
		var arrays: Array = p_mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		triangles += vertices.size() / 3
	return triangles


func _terrain_corner_color(p_x: int, p_y: int) -> Color:
	var land_color: Color = Color.BLACK
	var water_color: Color = Color.BLACK
	var land_count: int = 0
	var water_count: int = 0

	var subdivisions: int = CREATURE_VISUAL_HEIGHT_SUBDIVISIONS
	for cell_y in range((p_y - 1) / subdivisions, p_y / subdivisions + 1):
		for cell_x in range((p_x - 1) / subdivisions, p_x / subdivisions + 1):
			if not _world.in_bounds(cell_x, cell_y):
				continue

			var terrain_type: int = _world.get_terrain_at(cell_x, cell_y)
			var terrain_color: Color = _terrain_color(terrain_type, _world.index_at(cell_x, cell_y))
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
	var variation: float = 0.97 + broad_variation * 0.21 + _hash_unit(p_x, p_y, 475) * 0.055
	return Color(
		blended_color.r * variation,
		blended_color.g * variation,
		blended_color.b * variation,
		wetness
	)


func _extend_ocean(
	p_corner_positions: PackedVector3Array,
	p_corner_uvs: PackedVector2Array,
	p_corner_width: int,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uvs: PackedVector2Array
) -> void:
	var rows: int = p_corner_positions.size() / p_corner_width - 1
	var last: int = p_corner_positions.size() - 1
	var corners: Array[int] = [0, p_corner_width - 1, last, rows * p_corner_width, 0]
	var strides: Array[int] = [1, p_corner_width, -1, -p_corner_width]
	for side: int in range(4):
		for i: int in range(corners[side], corners[side + 1], strides[side]):
			var j: int = i + strides[side]
			var a: Vector3 = p_corner_positions[i]
			var b: Vector3 = p_corner_positions[j]
			var outer_a: Vector3 = _open_sea(a)
			var outer_b: Vector3 = _open_sea(b)
			var deep := Vector2(-10.0, 0.0)
			_add_terrain_triangle(a, outer_b, outer_a, Color.WHITE, Color.WHITE, Color.WHITE,
				p_corner_uvs[i], deep, deep, p_vertices, p_normals, p_colors, p_uvs)
			_add_terrain_triangle(a, b, outer_b, Color.WHITE, Color.WHITE, Color.WHITE,
				p_corner_uvs[i], p_corner_uvs[j], deep, p_vertices, p_normals, p_colors, p_uvs)


func _open_sea(p_edge: Vector3) -> Vector3:
	var center := Vector3(_world.width * cell_size * 0.5, SEA_LEVEL, _world.height * cell_size * 0.5)
	var direction := Vector3(p_edge.x - center.x, 0.0, p_edge.z - center.z)
	return center + direction + direction.normalized() * 480.0


func _create_habitat_mesh(kind: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	# UV2.y: foliage, wood, fruit, stone, blade, flower.
	match kind:
		HABITAT_TREE, HABITAT_ACACIA:
			var flat: bool = kind == HABITAT_ACACIA
			_add_tapered_column(Vector3.DOWN * 0.3, 1.85, 0.19, 0.10, 6, 1, v,n,c,uv)
			var crown := Vector3(1.25, 0.46, 1.1) if flat else Vector3(0.98, 1.04, 0.98)
			_add_ringed_low_poly_ellipsoid(Vector3(0,1.82,0), crown, 7, 0, v,n,c,uv)
			for i: int in 3:
				var offset := Vector3(0.58, -0.25, 0).rotated(Vector3.UP, i * TAU / 3.0)
				_add_ringed_low_poly_ellipsoid(Vector3(0,1.72,0) + offset, crown * 0.72, 6, 0, v,n,c,uv)
		HABITAT_PINE:
			_add_tapered_column(Vector3.DOWN * 0.32, 1.4, 0.18, 0.1, 5, 1, v,n,c,uv)
			for i: int in 3:
				_add_tapered_column(Vector3.UP * (0.52 + i * 0.54), 1.37, 0.91 - i * 0.16, 0.01, 7, 0, v,n,c,uv)
		HABITAT_ROCK:
			_add_ringed_low_poly_ellipsoid(Vector3(0,0.29,0), Vector3(0.76,0.85,0.63), 5, 3, v,n,c,uv)
			_add_ringed_low_poly_ellipsoid(Vector3(0.52,0.12,0.21), Vector3(0.45,0.51,0.5), 5, 3, v,n,c,uv)
		HABITAT_CACTUS:
			_add_ringed_low_poly_ellipsoid(Vector3(0,0.68,0), Vector3(0.33,1.05,0.33), 6, 0, v,n,c,uv)
			for side: int in [-1,1]:
				var point := Vector3(side * 0.35, 0.79 + side * 0.18, 0)
				_add_ringed_low_poly_ellipsoid(point, Vector3(0.21,0.41,0.21), 5, 0, v,n,c,uv)
			_add_low_poly_ellipsoid(Vector3(0,1.67,0), Vector3(0.16,0.13,0.15), 5, 5, v,n,c,uv)
		HABITAT_BUSH, HABITAT_FOOD:
			_add_ringed_low_poly_ellipsoid(Vector3(0,0.28,0), Vector3(0.77,0.65,0.72), 7, 0, v,n,c,uv)
			if kind == HABITAT_FOOD:
				for i: int in 4:
					var fruit := Vector3(0.46,0.71,0).rotated(Vector3.UP, i * TAU / 4.0)
					_add_low_poly_ellipsoid(fruit, Vector3.ONE * 0.21, 6, 2, v,n,c,uv)
		HABITAT_GRASS, HABITAT_DRY, HABITAT_REEDS:
			for i: int in 8:
				var angle: float = TAU * i / 8.0
				var start := Vector3(0.11,-0.14,0).rotated(Vector3.UP, angle)
				var width := Vector3(0,0,0.12).rotated(Vector3.UP, angle)
				var tip := Vector3(0.42,0.48 + 0.23 * sin(i * 4.0),0).rotated(Vector3.UP, angle)
				_add_tagged_triangle(start - width, start + width, tip, 4, Vector3.UP, v,n,c,uv)
				if kind == HABITAT_REEDS and i % 3 == 0:
					_add_tapered_column(tip * 0.62, 0.5, 0.045, 0.04, 4, 1, v,n,c,uv)
				elif kind == HABITAT_GRASS and i % 3 == 0:
					_add_low_poly_ellipsoid(tip, Vector3(0.12,0.09,0.12), 5, 5, v,n,c,uv)
	return _mesh_from_buffers(v,n,c,uv)


func _create_creature_mesh() -> ArrayMesh:
	return _create_creature_mesh_lod0()


func _create_creature_mesh_lod0() -> ArrayMesh:
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var uv2s: PackedVector2Array = PackedVector2Array()

	_add_low_poly_disc(
		Vector3(0.0, 0.015, -0.02),
		0.62,
		0.86,
		8,
		CREATURE_ROLE_SHADOW,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_ringed_low_poly_ellipsoid(
		Vector3(0.0, 0.50, -0.20),
		Vector3(0.40, 0.31, 0.66),
		8,
		CREATURE_ROLE_BODY,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_ringed_low_poly_ellipsoid(
		Vector3(0.0, 0.72, 0.43),
		Vector3(0.34, 0.36, 0.36),
		6,
		CREATURE_ROLE_HEAD,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_ringed_low_poly_ellipsoid(
		Vector3(0.0, 0.61, 0.73),
		Vector3(0.24, 0.19, 0.25),
		5,
		CREATURE_ROLE_MUZZLE,
		vertices,
		normals,
		colors,
		uv2s
	)

	for side: float in [-1.0, 1.0]:
		_add_tetrahedron_points(
			Vector3(side * 0.06, 1.03, 0.55),
			Vector3(side * 0.17, 0.92, 0.43),
			Vector3(side * 0.32, 1.30, 0.31),
			Vector3(side * 0.20, 1.04, 0.17),
			CREATURE_ROLE_EAR,
			vertices,
			normals,
			colors,
			uv2s
		)
		_add_tetrahedron_points(
			Vector3(side * 0.10, 0.98, 0.44),
			Vector3(side * 0.25, 0.96, 0.33),
			Vector3(side * 0.22, 1.43, 0.17),
			Vector3(side * 0.16, 1.00, 0.20),
			CREATURE_ROLE_HORN,
			vertices,
			normals,
			colors,
			uv2s
		)

	_add_creature_leg_volume(-0.23, 0.23, CREATURE_ROLE_LEG, vertices, normals, colors, uv2s)
	_add_creature_leg_volume(0.23, 0.23, CREATURE_ROLE_LEG, vertices, normals, colors, uv2s)
	_add_creature_leg_volume(-0.23, -0.51, CREATURE_ROLE_LEG, vertices, normals, colors, uv2s)
	_add_creature_leg_volume(0.23, -0.51, CREATURE_ROLE_LEG, vertices, normals, colors, uv2s)

	_add_tetrahedron_points(
		Vector3(-0.10, 0.54, -0.76),
		Vector3(0.11, 0.56, -0.76),
		Vector3(0.03, 0.80, -1.12),
		Vector3(0.02, 0.72, -0.87),
		CREATURE_ROLE_TAIL,
		vertices,
		normals,
		colors,
		uv2s
	)

	_add_tagged_triangle(
		Vector3(-0.20, 0.79, 0.76),
		Vector3(-0.10, 0.82, 0.83),
		Vector3(-0.16, 0.68, 0.81),
		CREATURE_ROLE_FEATURE,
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
		CREATURE_ROLE_FEATURE,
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
		CREATURE_ROLE_FEATURE,
		Vector3.FORWARD,
		vertices,
		normals,
		colors,
		uv2s
	)

	var mesh: ArrayMesh = _mesh_from_buffers(
		vertices,
		normals,
		colors,
		uv2s,
		CREATURE_LOD0
	)
	mesh.custom_aabb = mesh.get_aabb().grow(0.68)
	return mesh


func _create_creature_mesh_lod1() -> ArrayMesh:
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var uv2s: PackedVector2Array = PackedVector2Array()

	_add_low_poly_disc(
		Vector3(0.0, 0.015, -0.02),
		0.62,
		0.86,
		6,
		CREATURE_ROLE_SHADOW,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_low_poly_ellipsoid(
		Vector3(0.0, 0.50, -0.20),
		Vector3(0.40, 0.31, 0.66),
		6,
		CREATURE_ROLE_BODY,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_low_poly_ellipsoid(
		Vector3(0.0, 0.72, 0.43),
		Vector3(0.34, 0.36, 0.36),
		6,
		CREATURE_ROLE_HEAD,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_low_poly_ellipsoid(
		Vector3(0.0, 0.61, 0.73),
		Vector3(0.24, 0.19, 0.25),
		4,
		CREATURE_ROLE_MUZZLE,
		vertices,
		normals,
		colors,
		uv2s
	)
	for side: float in [-1.0, 1.0]:
		_add_tagged_triangle(
			Vector3(side * 0.18, 0.92, 0.42),
			Vector3(side * 0.31, 1.30, 0.31),
			Vector3(side * 0.04, 1.05, 0.55),
			CREATURE_ROLE_EAR,
			Vector3.UP,
			vertices,
			normals,
			colors,
			uv2s
		)
		_add_tagged_triangle(
			Vector3(side * 0.25, 0.96, 0.34),
			Vector3(side * 0.22, 1.42, 0.18),
			Vector3(side * 0.10, 0.99, 0.43),
			CREATURE_ROLE_HORN,
			Vector3.UP + Vector3.FORWARD,
			vertices,
			normals,
			colors,
			uv2s
		)
	_add_creature_leg(-0.23, 0.23, CREATURE_ROLE_LEG, vertices, normals, colors, uv2s)
	_add_creature_leg(0.23, 0.23, CREATURE_ROLE_LEG, vertices, normals, colors, uv2s)
	_add_creature_leg(-0.23, -0.51, CREATURE_ROLE_LEG, vertices, normals, colors, uv2s)
	_add_creature_leg(0.23, -0.51, CREATURE_ROLE_LEG, vertices, normals, colors, uv2s)
	_add_tagged_triangle(
		Vector3(-0.09, 0.58, -0.77),
		Vector3(0.03, 0.79, -1.10),
		Vector3(0.12, 0.60, -0.76),
		CREATURE_ROLE_TAIL,
		Vector3.UP,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_tagged_triangle(
		Vector3(-0.16, 0.79, 0.78),
		Vector3(-0.08, 0.81, 0.83),
		Vector3(-0.13, 0.70, 0.81),
		CREATURE_ROLE_FEATURE,
		Vector3.FORWARD,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_tagged_triangle(
		Vector3(0.16, 0.79, 0.78),
		Vector3(0.08, 0.81, 0.83),
		Vector3(0.13, 0.70, 0.81),
		CREATURE_ROLE_FEATURE,
		Vector3.FORWARD,
		vertices,
		normals,
		colors,
		uv2s
	)

	var mesh: ArrayMesh = _mesh_from_buffers(
		vertices,
		normals,
		colors,
		uv2s,
		CREATURE_LOD1
	)
	mesh.custom_aabb = mesh.get_aabb().grow(0.68)
	return mesh


func _create_creature_mesh_lod2() -> ArrayMesh:
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var uv2s: PackedVector2Array = PackedVector2Array()

	_add_low_poly_ellipsoid(
		Vector3(0.0, 0.50, -0.20),
		Vector3(0.43, 0.34, 0.69),
		4,
		CREATURE_ROLE_BODY,
		vertices,
		normals,
		colors,
		uv2s
	)
	_add_low_poly_ellipsoid(
		Vector3(0.0, 0.72, 0.48),
		Vector3(0.35, 0.36, 0.43),
		3,
		CREATURE_ROLE_HEAD,
		vertices,
		normals,
		colors,
		uv2s
	)
	for leg_position: Vector3 in [
		Vector3(-0.24, 0.45, 0.25),
		Vector3(0.24, 0.45, 0.25),
		Vector3(-0.24, 0.45, -0.51),
		Vector3(0.24, 0.45, -0.51),
	]:
		_add_tagged_triangle(
			Vector3(leg_position.x - 0.08, 0.05, leg_position.z),
			Vector3(leg_position.x + 0.08, 0.05, leg_position.z),
			leg_position,
			CREATURE_ROLE_LEG,
			Vector3.FORWARD,
			vertices,
			normals,
			colors,
			uv2s
		)
	_add_tagged_triangle(
		Vector3(-0.10, 0.57, -0.76),
		Vector3(0.04, 0.82, -1.16),
		Vector3(0.12, 0.57, -0.76),
		CREATURE_ROLE_TAIL,
		Vector3.UP,
		vertices,
		normals,
		colors,
		uv2s
	)

	var mesh: ArrayMesh = _mesh_from_buffers(
		vertices,
		normals,
		colors,
		uv2s,
		CREATURE_LOD2
	)
	mesh.custom_aabb = mesh.get_aabb().grow(0.72)
	return mesh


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


func _add_creature_leg_volume(
	p_x: float,
	p_z: float,
	p_role: float,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uv2s: PackedVector2Array
) -> void:
	var bottom_front_left: Vector3 = Vector3(p_x - 0.078, 0.05, p_z + 0.065)
	var bottom_front_right: Vector3 = Vector3(p_x + 0.078, 0.05, p_z + 0.065)
	var bottom_back_left: Vector3 = Vector3(p_x - 0.078, 0.05, p_z - 0.065)
	var bottom_back_right: Vector3 = Vector3(p_x + 0.078, 0.05, p_z - 0.065)
	var top_front_left: Vector3 = Vector3(p_x - 0.055, 0.46, p_z + 0.050)
	var top_front_right: Vector3 = Vector3(p_x + 0.055, 0.46, p_z + 0.050)
	var top_back_left: Vector3 = Vector3(p_x - 0.055, 0.46, p_z - 0.050)
	var top_back_right: Vector3 = Vector3(p_x + 0.055, 0.46, p_z - 0.050)

	_add_tagged_quad(
		bottom_front_left,
		bottom_front_right,
		top_front_right,
		top_front_left,
		p_role,
		Vector3.FORWARD,
		p_vertices,
		p_normals,
		p_colors,
		p_uv2s
	)
	_add_tagged_quad(
		bottom_back_right,
		bottom_back_left,
		top_back_left,
		top_back_right,
		p_role,
		Vector3.BACK,
		p_vertices,
		p_normals,
		p_colors,
		p_uv2s
	)
	_add_tagged_quad(
		bottom_back_left,
		bottom_front_left,
		top_front_left,
		top_back_left,
		p_role,
		Vector3.LEFT,
		p_vertices,
		p_normals,
		p_colors,
		p_uv2s
	)
	_add_tagged_quad(
		bottom_front_right,
		bottom_back_right,
		top_back_right,
		top_front_right,
		p_role,
		Vector3.RIGHT,
		p_vertices,
		p_normals,
		p_colors,
		p_uv2s
	)


func _add_ringed_low_poly_ellipsoid(
	p_center: Vector3,
	p_radii: Vector3,
	p_segments: int,
	p_role: float,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uv2s: PackedVector2Array
) -> void:
	var segments: int = maxi(p_segments, 3)
	var top: Vector3 = p_center + Vector3.UP * p_radii.y
	var bottom: Vector3 = p_center - Vector3.UP * p_radii.y
	var upper_ring: PackedVector3Array = PackedVector3Array()
	var lower_ring: PackedVector3Array = PackedVector3Array()
	upper_ring.resize(segments)
	lower_ring.resize(segments)
	for i: int in range(segments):
		var angle: float = float(i) / float(segments) * TAU
		var upper_point: Vector3 = Vector3(
			sin(angle) * p_radii.x * 0.78,
			p_radii.y * 0.34,
			cos(angle) * p_radii.z * 0.78
		)
		upper_ring[i] = p_center + upper_point
		lower_ring[i] = p_center + Vector3(
			upper_point.x,
			-p_radii.y * 0.48,
			upper_point.z
		)

	for i: int in range(segments):
		var next: int = (i + 1) % segments
		_add_tagged_triangle_oriented_from_center(
			top,
			upper_ring[i],
			upper_ring[next],
			p_role,
			p_center,
			p_vertices,
			p_normals,
			p_colors,
			p_uv2s
		)
		_add_tagged_quad(
			upper_ring[i],
			lower_ring[i],
			lower_ring[next],
			upper_ring[next],
			p_role,
			(
				upper_ring[i]
				+ upper_ring[next]
				+ lower_ring[i]
				+ lower_ring[next]
			) * 0.25 - p_center,
			p_vertices,
			p_normals,
			p_colors,
			p_uv2s
		)
		_add_tagged_triangle_oriented_from_center(
			bottom,
			lower_ring[next],
			lower_ring[i],
			p_role,
			p_center,
			p_vertices,
			p_normals,
			p_colors,
			p_uv2s
		)


func _add_tetrahedron_points(
	p_a: Vector3,
	p_b: Vector3,
	p_c: Vector3,
	p_d: Vector3,
	p_role: float,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uv2s: PackedVector2Array
) -> void:
	var center: Vector3 = (p_a + p_b + p_c + p_d) * 0.25
	_add_tagged_triangle_oriented_from_center(
		p_a,
		p_b,
		p_c,
		p_role,
		center,
		p_vertices,
		p_normals,
		p_colors,
		p_uv2s
	)
	_add_tagged_triangle_oriented_from_center(
		p_a,
		p_d,
		p_b,
		p_role,
		center,
		p_vertices,
		p_normals,
		p_colors,
		p_uv2s
	)
	_add_tagged_triangle_oriented_from_center(
		p_b,
		p_d,
		p_c,
		p_role,
		center,
		p_vertices,
		p_normals,
		p_colors,
		p_uv2s
	)
	_add_tagged_triangle_oriented_from_center(
		p_c,
		p_d,
		p_a,
		p_role,
		center,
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
	var reverse: bool = normal.dot(p_normal_hint) >= 0.0
	if not reverse:
		normal = -normal
	p_vertices.append(p_a)
	p_vertices.append(p_c if reverse else p_b)
	p_vertices.append(p_b if reverse else p_c)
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
	p_uv2s: PackedVector2Array,
	p_lod_marker: int = 0
) -> ArrayMesh:
	if p_lod_marker != 0:
		for index: int in range(p_uv2s.size()):
			var uv: Vector2 = p_uv2s[index]
			uv.x = float(p_lod_marker)
			p_uv2s[index] = uv

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = p_vertices
	arrays[Mesh.ARRAY_NORMAL] = p_normals
	arrays[Mesh.ARRAY_COLOR] = p_colors
	arrays[Mesh.ARRAY_TEX_UV2] = p_uv2s

	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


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
	var normal: Vector3 = Vector3.UP

	p_vertices.append(p_a)
	p_vertices.append(p_c)
	p_vertices.append(p_b)
	p_normals.append(normal)
	p_normals.append(normal)
	p_normals.append(normal)
	p_colors.append(p_color_a)
	p_colors.append(p_color_c)
	p_colors.append(p_color_b)
	p_uvs.append(p_uv_a)
	p_uvs.append(p_uv_c)
	p_uvs.append(p_uv_b)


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
	p_vertices.append(p_c)
	p_vertices.append(p_b)
	var face: Vector3 = (p_b - p_a).cross(p_c - p_a).normalized()
	p_normals.append(p_normal_a.lerp(face, 0.74).normalized())
	p_normals.append(p_normal_c.lerp(face, 0.74).normalized())
	p_normals.append(p_normal_b.lerp(face, 0.74).normalized())
	p_colors.append(p_color_a)
	p_colors.append(p_color_c)
	p_colors.append(p_color_b)
	p_uvs.append(p_uv_a)
	p_uvs.append(p_uv_c)
	p_uvs.append(p_uv_b)


func _height_at_grid_position(p_grid_position: Vector2) -> float:
	if _world == null:
		return 0.0
	return (
		_world.get_height_at_position(p_grid_position)
		* TERRAIN_VISUAL_HEIGHT_SCALE
	)


func _terrain_color(p_terrain_type: int, p_index: int = -1) -> Color:
	if p_terrain_type == WorldGridScript.TerrainType.BEACH:
		return Color("ffda8e")
	if p_index >= 0:
		match _world.biome_ids[p_index]:
			Biome.TEMPERATE_FOREST:
				return Color("5bb269")
			Biome.GRASSLAND:
				return Color("91d962")
			Biome.SAVANNA:
				return Color("edb653")
			Biome.MARSH, Biome.WETLAND:
				return Color("4ab99a")
			Biome.SEMIARID:
				return Color("e58951")
			Biome.TUNDRA:
				return Color("9cae9b")
			Biome.TAIGA:
				return Color("3c7e68")
			Biome.SWAMP:
				return Color("367a67")
			Biome.STONY_DESERT:
				return Color("bc7a57")
			Biome.TROPICAL_COAST:
				return Color("68bf69")
			Biome.ROCKY_HIGHLANDS:
				var high: float = smoothstep(0.28, 0.53, _world.height_field[p_index])
				return Color("8ba868").lerp(Color("998391"), high)
			Biome.ALPINE, Biome.COLD:
				return Color("9fb9df").lerp(Color("eaf5ff"), smoothstep(0.54, 0.82, _world.height_field[p_index]))
	match p_terrain_type:
		WorldGridScript.TerrainType.OCEAN:
			return Color(0.035, 0.20, 0.34)
		WorldGridScript.TerrainType.FOREST:
			return Color(0.14, 0.43, 0.18)
		WorldGridScript.TerrainType.DRYLAND:
			return Color(0.70, 0.49, 0.22)
		WorldGridScript.TerrainType.FRESH_WATER:
			return Color(0.045, 0.43, 0.61)
		_:
			return Color(0.38, 0.66, 0.26)


func _habitat_kind(p_x: int, p_y: int) -> int:
	return _world.habitat_layout.kind_at(_world, p_x, p_y)


func _habitat_scale(p_kind: int, p_x: int, p_y: int) -> Vector3:
	return _world.habitat_layout.scale_for(p_kind, p_x, p_y)


func _habitat_color(p_kind: int, p_x: int, p_y: int) -> Color:
	var variation: float = _hash_unit(p_x, p_y, 0xA4F13B7D)
	var tint: Color
	match p_kind:
		HABITAT_GRASS:
			tint = Color("74ac38")
		HABITAT_BUSH:
			tint = Color("76b947")
		HABITAT_TREE:
			tint = Color("148568").lerp(Color("98cd44"), variation)
		HABITAT_PINE:
			tint = Color("146069").lerp(Color("43ae83"), variation)
		HABITAT_ACACIA:
			tint = Color("aa702a").lerp(Color("ffac32"), variation)
		HABITAT_REEDS:
			tint = Color("c0e360")
		HABITAT_ROCK:
			tint = Color("79728c").lerp(Color("c0b3a4"), variation)
		HABITAT_CACTUS:
			tint = Color("43b386")
		HABITAT_FOOD:
			tint = Color(0.27, 0.64, 0.21)
		_:
			tint = Color("ffe378")
	return tint


func _creature_color(
	p_creature: CreatureStateScript,
	p_phenotype: PhenotypeScript
) -> Color:
	var hue: float = fposmod(
		clampf(
			p_phenotype.hue,
			PhenotypeScript.HUE_MIN,
			PhenotypeScript.HUE_MAX
		),
		1.0
	)
	var thermal_adaptation: float = clampf(
		p_phenotype.thermal_adaptation,
		PhenotypeScript.THERMAL_ADAPTATION_MIN,
		PhenotypeScript.THERMAL_ADAPTATION_MAX
	)
	var coat_color: Color = Color.from_hsv(
		hue,
		lerpf(0.48, 0.62, thermal_adaptation * 0.5 + 0.5),
		lerpf(0.78, 0.70, thermal_adaptation * 0.5 + 0.5)
	)
	var thermal_tint: Color = (
		Color(0.68, 0.80, 0.90)
		if thermal_adaptation < 0.0
		else Color(0.92, 0.66, 0.38)
	)
	coat_color = coat_color.lerp(
		thermal_tint,
		absf(thermal_adaptation) * 0.18
	)

	var sex: float = 0.5
	if p_creature.genome != null:
		sex = clampf(
			p_creature.genome.sex,
			0.0,
			1.0
		)
	return Color(coat_color.r, coat_color.g, coat_color.b, sex)


func _creature_transform(
	p_creature: CreatureStateScript,
	p_phenotype: PhenotypeScript,
	p_ground_height: float
) -> Transform3D:
	var yaw: float = 0.0
	if p_creature.last_movement.length_squared() > 0.0001:
		yaw = atan2(p_creature.last_movement.x, p_creature.last_movement.y)
	return _creature_transform_from_visual_with_ground(
		p_creature.position, yaw, p_phenotype, p_ground_height
	)

func _creature_transform_from_visual(
	p_grid_position: Vector2,
	p_yaw: float,
	p_phenotype: PhenotypeScript,
	p_bob_offset: float = 0.0
) -> Transform3D:
	return _creature_transform_from_visual_with_ground(
		p_grid_position,
		p_yaw,
		p_phenotype,
		_cached_height_at_grid_position(p_grid_position),
		p_bob_offset
	)


func _creature_transform_from_visual_with_ground(
	p_grid_position: Vector2,
	p_yaw: float,
	p_phenotype: PhenotypeScript,
	p_ground_height: float,
	p_bob_offset: float = 0.0
) -> Transform3D:
	var grid_x: float = (
		clampf(p_grid_position.x, 0.0, float(_world.width))
		if _world != null
		else p_grid_position.x
	)
	var grid_z: float = (
		clampf(p_grid_position.y, 0.0, float(_world.height))
		if _world != null
		else p_grid_position.y
	)
	var visual_grid_position: Vector2 = Vector2(grid_x, grid_z)
	var world_position: Vector3 = Vector3(
		visual_grid_position.x * cell_size,
		p_ground_height + 0.045 + p_bob_offset,
		visual_grid_position.y * cell_size
	)
	var basis: Basis = Basis.from_scale(_creature_visual_scale(p_phenotype)).rotated(Vector3.UP, p_yaw)
	return Transform3D(basis, world_position)


func _creature_custom_data(p_phenotype: PhenotypeScript) -> Color:
	var markings: float = clampf(
		p_phenotype.markings,
		PhenotypeScript.NORMALIZED_MIN,
		PhenotypeScript.NORMALIZED_MAX
	)
	var coat: float = clampf(
		p_phenotype.coat,
		PhenotypeScript.NORMALIZED_MIN,
		PhenotypeScript.NORMALIZED_MAX
	)
	var ear: float = clampf(
		p_phenotype.ear,
		PhenotypeScript.NORMALIZED_MIN,
		PhenotypeScript.NORMALIZED_MAX
	)
	var horn: float = clampf(
		p_phenotype.horn,
		PhenotypeScript.NORMALIZED_MIN,
		PhenotypeScript.NORMALIZED_MAX
	)
	var tail: float = clampf(
		p_phenotype.tail,
		PhenotypeScript.NORMALIZED_MIN,
		PhenotypeScript.NORMALIZED_MAX
	)
	var skull: float = clampf(
		p_phenotype.skull,
		PhenotypeScript.NORMALIZED_MIN,
		PhenotypeScript.NORMALIZED_MAX
	)
	var leg_ratio: float = clampf(
		p_phenotype.leg_ratio,
		PhenotypeScript.LEG_RATIO_MIN,
		PhenotypeScript.LEG_RATIO_MAX
	)
	var leg_normalized: float = (
		leg_ratio - PhenotypeScript.LEG_RATIO_MIN
	) / (PhenotypeScript.LEG_RATIO_MAX - PhenotypeScript.LEG_RATIO_MIN)
	var thermal: float = clampf(
		p_phenotype.thermal_adaptation,
		PhenotypeScript.THERMAL_ADAPTATION_MIN,
		PhenotypeScript.THERMAL_ADAPTATION_MAX
	)

	return Color(
		float(roundi(markings * 31.0) + roundi(coat * 31.0) * 32) / 1023.0,
		float(roundi(ear * 31.0) + roundi(horn * 31.0) * 32) / 1023.0,
		float(roundi(tail * 31.0) + roundi(skull * 31.0) * 32) / 1023.0,
		float(
			roundi(clampf(leg_normalized, 0.0, 1.0) * 31.0)
			+ roundi((thermal * 0.5 + 0.5) * 31.0) * 32
		) / 1023.0
	)


func _creature_phenotype(p_creature: CreatureStateScript) -> PhenotypeScript:
	if p_creature == null or p_creature.genome == null:
		return _fallback_phenotype
	var phenotype: PhenotypeScript = p_creature.genome.phenotype
	return phenotype if phenotype != null else _fallback_phenotype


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
