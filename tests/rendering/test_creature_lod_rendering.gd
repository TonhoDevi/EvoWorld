extends SceneTree

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const GenomeScript = preload("res://src/evolution/genome.gd")
const PhenotypeScript = preload("res://src/evolution/phenotype/phenotype.gd")
const World3DScript = preload("res://src/3d/world_3d.gd")

var _passed: int = 0
var _failures: int = 0


func _initialize() -> void:
	await process_frame
	await _run()
	print(
		"Creature LOD rendering: %d passed, %d failures"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)


func _run() -> void:
	var fixture: Dictionary = _create_fixture()
	await process_frame
	var world_3d: World3DScript = fixture.get("world_3d") as World3DScript
	world_3d.update_creatures()

	_test_three_shared_surfaces(world_3d)
	_test_lod_thresholds(world_3d)
	_test_offscreen_culling_and_selected_override(world_3d)
	await _test_camera_motion_reclassifies_without_waiting_for_tick(world_3d)
	_test_edge_margin_retained(
		world_3d,
		fixture.get("camera") as Camera3D
	)
	_test_phenotype_and_biological_state(
		world_3d,
		fixture.get("creature_visible") as CreatureStateScript
	)
	_test_bulk_buffer_layout(world_3d)
	_test_render_instance_limit_is_hard(world_3d)
	_test_geometry_budgets(world_3d)
	_test_profile_contract(world_3d)

	_dispose_fixture(fixture)


func _create_fixture() -> Dictionary:
	var world: WorldGridScript = WorldGridScript.new(
		24,
		24,
		4242,
		"temperate"
	)
	var creatures: CreatureSystemScript = CreatureSystemScript.new(
		4242,
		0,
		2
	)
	var visible: CreatureStateScript = _new_creature(
		1,
		Vector2(0.5, 0.5),
		0.08,
		0.72
	)
	var offscreen: CreatureStateScript = _new_creature(
		2,
		Vector2(24.0, 24.0),
		0.72,
		1.25
	)
	creatures.creatures.append(visible)
	creatures.creatures.append(offscreen)

	var camera: Camera3D = Camera3D.new()
	camera.name = "LODTestCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 60.0
	camera.near = 0.1
	camera.far = 500.0
	camera.position = Vector3(1.0, 100.0, 1.0)
	camera.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	root.add_child(camera)
	camera.make_current()

	var world_3d: World3DScript = World3DScript.new()
	root.add_child(world_3d)
	world_3d.configure(world, creatures, 4242, 2.0)

	return {
		"world": world,
		"creatures": creatures,
		"camera": camera,
		"world_3d": world_3d,
		"creature_visible": visible,
		"creature_offscreen": offscreen,
	}


func _new_creature(
	p_id: int,
	p_position: Vector2,
	p_hue: float,
	p_body_size: float
) -> CreatureStateScript:
	var genome: GenomeScript = GenomeScript.new(null, false)
	genome.sex = 0.5
	genome.phenotype = PhenotypeScript.new({
		"body_size": p_body_size,
		"hue": p_hue,
		"markings": 0.35,
		"leg_ratio": 1.0,
		"tail": 0.45,
		"ear": 0.55,
		"horn": 0.20,
		"coat": 0.50,
		"skull": 0.50,
		"thermal_adaptation": 0.0,
		"fat_reserve": 0.35,
	})
	var creature: CreatureStateScript = CreatureStateScript.new(
		p_id,
		p_position,
		genome,
		0
	)
	creature.last_movement = Vector2.RIGHT
	return creature


func _test_three_shared_surfaces(p_world_3d: World3DScript) -> void:
	var lod_surfaces: Array[Node] = p_world_3d.find_children(
		"CreatureInstances*",
		"MultiMeshInstance3D",
		true,
		false
	)
	_check(
		lod_surfaces.size() == 3,
		"renderer creates exactly three creature LOD surfaces"
	)
	if lod_surfaces.size() != 3:
		return

	var shared_material: Material = null
	for lod_index: int in range(3):
		var node: Node = p_world_3d.find_child(
			[
				"CreatureInstances",
				"CreatureInstancesLOD1",
				"CreatureInstancesLOD2",
			][lod_index],
			true,
			false
		)
		var instance: MultiMeshInstance3D = node as MultiMeshInstance3D
		_check(instance != null, "LOD %d surface exists" % lod_index)
		if instance == null:
			continue
		_check(
			instance.multimesh != null
				and instance.multimesh.mesh != null
				and instance.multimesh.mesh.get_surface_count() == 1,
			"LOD %d uses one shared mesh surface" % lod_index
		)
		_check(
			instance.multimesh != null
				and instance.multimesh.use_colors
				and instance.multimesh.use_custom_data,
			"LOD %d carries phenotype color and custom data" % lod_index
		)
		var material: ShaderMaterial = (
			instance.material_override as ShaderMaterial
		)
		_check(
			material != null and material.shader == World3DScript.CreatureShader,
			"LOD %d has the expected non-null creature shader material" % lod_index
		)
		_check(
			instance.get_meta("creature_lod", -1) == lod_index,
			"LOD %d surface metadata is stable" % lod_index
		)
		if shared_material == null:
			shared_material = instance.material_override
		else:
			_check(
				material == shared_material,
				"LOD %d shares the creature material" % lod_index
			)


func _test_lod_thresholds(p_world_3d: World3DScript) -> void:
	_check(
		p_world_3d.classify_creature_lod(
			p_world_3d.lod0_min_screen_size_pixels
		) == World3DScript.CREATURE_LOD0,
		"LOD0 starts at its close threshold"
	)
	_check(
		p_world_3d.classify_creature_lod(
			p_world_3d.lod0_min_screen_size_pixels - 0.01
		) == World3DScript.CREATURE_LOD1,
		"below close threshold is LOD1"
	)
	_check(
		p_world_3d.classify_creature_lod(
			p_world_3d.lod1_min_screen_size_pixels
		) == World3DScript.CREATURE_LOD1,
		"LOD1 starts at its medium threshold"
	)
	_check(
		p_world_3d.classify_creature_lod(
			p_world_3d.lod1_min_screen_size_pixels - 0.01
		) == World3DScript.CREATURE_LOD2,
		"below medium threshold is LOD2"
	)


func _test_camera_motion_reclassifies_without_waiting_for_tick(
	p_world_3d: World3DScript
) -> void:
	var camera: Camera3D = p_world_3d.get_viewport().get_camera_3d()
	_check(camera != null, "camera-motion test has an active camera")
	if camera == null:
		return
	var original_transform: Transform3D = camera.global_transform
	var creature: CreatureStateScript = (
		p_world_3d._creatures.creatures[1] as CreatureStateScript
	)
	p_world_3d.set_selected_id(-1)
	var before: Dictionary = p_world_3d.get_render_profile()
	_check(
		int(before.get("culled_creatures", -1)) == 1,
		"camera-motion fixture starts with one culled creature"
	)
	camera.global_position = Vector3(48.0, 100.0, 48.0)
	await process_frame
	await process_frame
	var after: Dictionary = p_world_3d.get_render_profile()
	_check(
		int(after.get("camera_refreshes", 0))
		> int(before.get("camera_refreshes", 0)),
		"camera transform change refreshes culling immediately"
	)
	_check(
		creature.alive,
		"camera-dependent visual refresh never changes domain life state"
	)
	camera.global_transform = original_transform
	await process_frame
	await process_frame


func _test_offscreen_culling_and_selected_override(
	p_world_3d: World3DScript
) -> void:
	p_world_3d.set_selected_id(-1)
	var initial: Dictionary = p_world_3d.get_render_profile()
	_check(
		int(initial.get("visible_creatures", -1)) == 1
			and int(initial.get("culled_creatures", -1)) == 1,
		"off-screen creature is omitted from submissions"
	)
	_check(
		int(initial.get("lod0_count", -1)) == 0
			and int(initial.get("lod1_count", -1)) == 1
			and int(initial.get("lod2_count", -1)) == 0,
		"visible medium creature receives LOD1"
	)
	_check(
		_lod_uploaded_count(p_world_3d)
			== int(initial.get("submitted_instances", -1)),
		"only visible creatures are uploaded to creature MultiMeshes"
	)

	p_world_3d.set_selected_id(2)
	var selected: Dictionary = p_world_3d.get_render_profile()
	_check(
		int(selected.get("visible_creatures", -1)) == 2
			and int(selected.get("culled_creatures", -1)) == 0,
		"selected creature bypasses frustum culling"
	)
	_check(
		int(selected.get("lod0_count", -1)) == 1
			and int(selected.get("lod1_count", -1)) == 1
			and int(selected.get("lod2_count", -1)) == 0,
		"off-screen selected creature is forced to LOD0"
	)
	p_world_3d.set_selected_id(-1)


func _test_edge_margin_retained(
	p_world_3d: World3DScript,
	p_camera: Camera3D
) -> void:
	var viewport: Viewport = p_world_3d.get_viewport()
	var rect: Rect2 = viewport.get_visible_rect()
	var center_screen: Vector2 = rect.get_center()
	var center_transform: Transform3D = _transform_at_screen_height(
		p_camera,
		center_screen,
		0.8
	)
	var center_data: Vector2 = p_world_3d.call(
		"_project_creature_to_camera",
		p_camera,
		rect,
		center_transform
	) as Vector2
	_check(
		center_data.x > 0.0 and center_data.y > 0.0,
		"projection exposes finite visibility and screen size"
	)
	var screen_radius: float = center_data.y * 0.5
	var outside_by: float = (
		screen_radius
		+ p_world_3d.creature_culling_margin_pixels
	)
	var retained_transform: Transform3D = _transform_at_screen_height(
		p_camera,
		Vector2(rect.end.x + outside_by - 1.0, rect.get_center().y),
		0.8
	)
	var culled_transform: Transform3D = _transform_at_screen_height(
		p_camera,
		Vector2(rect.end.x + outside_by + 1.0, rect.get_center().y),
		0.8
	)
	_check(
		(p_world_3d.call(
			"_project_creature_to_camera",
			p_camera,
			rect,
			retained_transform
		) as Vector2).x > 0.0,
		"configured pixel margin retains an edge-overlapping creature"
	)
	_check(
		(p_world_3d.call(
			"_project_creature_to_camera",
			p_camera,
			rect,
			culled_transform
		) as Vector2).x <= 0.0,
		"creature is culled after its bounds leave the margin"
	)


func _test_phenotype_and_biological_state(
	p_world_3d: World3DScript,
	p_creature: CreatureStateScript
) -> void:
	var before_position: Vector2 = p_creature.position
	var before_movement: Vector2 = p_creature.last_movement
	var before_energy: float = p_creature.energy
	var phenotype_before: Dictionary = p_creature.genome.phenotype.to_data()
	var weights_before: PackedFloat32Array = (
		p_creature.genome.input_weights.duplicate()
	)
	var phenotype: PhenotypeScript = p_creature.genome.phenotype
	var custom_before: Color = p_world_3d.call(
		"_creature_custom_data",
		phenotype
	) as Color
	phenotype.horn = 0.95
	var custom_after: Color = p_world_3d.call(
		"_creature_custom_data",
		phenotype
	) as Color
	_check(
		custom_before != custom_after,
		"phenotype trait change reaches per-instance custom data"
	)
	var phenotype_before_render: Dictionary = phenotype.to_data()
	p_world_3d.update_creatures()
	_check(
		p_creature.position == before_position
			and p_creature.last_movement == before_movement
			and is_equal_approx(p_creature.energy, before_energy)
			and p_creature.genome.input_weights == weights_before,
		"render update leaves movement energy and neural genome unchanged"
	)
	_check(
		phenotype.to_data() == phenotype_before_render,
		"render update leaves the complete phenotype dictionary unchanged"
	)
	_check(
		p_creature.genome.phenotype.to_data().get("horn", 0.0) == 0.95
			and phenotype_before.get("horn", 0.0) != 0.95,
		"renderer observes phenotype changes without replacing them"
	)


func _test_geometry_budgets(p_world_3d: World3DScript) -> void:
	var triangles: PackedInt32Array = (
		p_world_3d.get_creature_lod_triangle_counts()
	)
	_check(
		triangles.size() == 3,
		"renderer reports one geometry budget per LOD"
	)
	_check(
		triangles[World3DScript.CREATURE_LOD0] >= 120
			and triangles[World3DScript.CREATURE_LOD0] <= 240,
		"LOD0 stays within 120-240 triangles"
	)
	_check(
		triangles[World3DScript.CREATURE_LOD1] >= 50
			and triangles[World3DScript.CREATURE_LOD1] <= 100,
		"LOD1 stays within 50-100 triangles"
	)
	_check(
		triangles[World3DScript.CREATURE_LOD2] >= 8
			and triangles[World3DScript.CREATURE_LOD2] <= 24,
		"LOD2 stays within 8-24 triangles"
	)
	_check(
		triangles[World3DScript.CREATURE_LOD0]
			> triangles[World3DScript.CREATURE_LOD1]
			and triangles[World3DScript.CREATURE_LOD1]
			> triangles[World3DScript.CREATURE_LOD2],
		"LOD triangle counts decrease from close to far"
	)
	_check(
		(p_world_3d.find_child("CreatureInstances", true, false) as MultiMeshInstance3D)
			.multimesh.instance_count
		== World3DScript.MAX_RENDER_CREATURE_INSTANCES,
		"LOD0 reserves fixed instance capacity"
	)
	_check(
		(p_world_3d.find_child("CreatureInstancesLOD1", true, false) as MultiMeshInstance3D)
			.multimesh.instance_count
		== World3DScript.MAX_RENDER_CREATURE_INSTANCES
		and (p_world_3d.find_child("CreatureInstancesLOD2", true, false) as MultiMeshInstance3D)
			.multimesh.instance_count
		== World3DScript.MAX_RENDER_CREATURE_INSTANCES,
		"remaining LODs reserve fixed instance capacity"
	)

	for lod_name: String in [
		"CreatureInstances",
		"CreatureInstancesLOD1",
		"CreatureInstancesLOD2",
	]:
		var instance: MultiMeshInstance3D = (
			p_world_3d.find_child(lod_name, true, false)
			as MultiMeshInstance3D
		)
		_check(
			_mesh_bounds_are_finite(instance),
			lod_name + " one-instance geometry has finite bounded AABB"
		)
	var profile: Dictionary = p_world_3d.get_render_profile()
	var lod_index: int = -1
	if int(profile.get("lod0_count", 0)) == 1:
		lod_index = World3DScript.CREATURE_LOD0
	elif int(profile.get("lod1_count", 0)) == 1:
		lod_index = World3DScript.CREATURE_LOD1
	elif int(profile.get("lod2_count", 0)) == 1:
		lod_index = World3DScript.CREATURE_LOD2
	_check(
		lod_index >= 0
			and int(profile.get("submitted_instances", -1)) == 1
			and int(profile.get("estimated_primitives", -1))
				== triangles[lod_index],
		"one submitted instance has a bounded exact primitive estimate"
	)


func _test_bulk_buffer_layout(p_world_3d: World3DScript) -> void:
	var buffer: PackedFloat32Array = PackedFloat32Array()
	var transform: Transform3D = Transform3D(
		Basis.IDENTITY,
		Vector3(10.0, 11.0, 12.0)
	)
	var color: Color = Color(0.1, 0.2, 0.3, 0.4)
	var custom: Color = Color(0.5, 0.6, 0.7, 0.8)
	buffer = p_world_3d.call(
		"_fill_multimesh_buffer",
		buffer,
		[transform] as Array[Transform3D],
		[color] as Array[Color],
		[custom] as Array[Color],
		1
	) as PackedFloat32Array
	_check(
		buffer.size() == World3DScript.MULTIMESH_INSTANCE_FLOATS,
		"bulk upload buffer uses 20 floats per instance"
	)
	_check(
		is_equal_approx(buffer[3], 10.0)
		and is_equal_approx(buffer[7], 11.0)
		and is_equal_approx(buffer[11], 12.0),
		"bulk upload packs Transform3D origin in the engine column layout"
	)
	_check(
		is_equal_approx(buffer[12], color.r)
		and is_equal_approx(buffer[15], color.a)
		and is_equal_approx(buffer[16], custom.r)
		and is_equal_approx(buffer[19], custom.a),
		"bulk upload packs color and custom data channels"
	)


func _test_render_instance_limit_is_hard(p_world_3d: World3DScript) -> void:
	p_world_3d.max_creature_instances = 5000
	p_world_3d.update_creatures()
	_check(
		(p_world_3d.find_child("CreatureInstances", true, false) as MultiMeshInstance3D)
			.multimesh.instance_count
		== World3DScript.MAX_RENDER_CREATURE_INSTANCES,
		"configured creature capacity cannot exceed the reserved hard limit"
	)
	_check(
		int(p_world_3d.get_render_profile().get("submitted_instances", 0))
		<= World3DScript.MAX_RENDER_CREATURE_INSTANCES,
		"visual submission respects the same hard instance limit"
	)


func _test_profile_contract(p_world_3d: World3DScript) -> void:
	p_world_3d.update_creatures()
	var profile: Dictionary = p_world_3d.get_render_profile()
	var total: int = int(profile.get("total_creatures", -1))
	var visible: int = int(profile.get("visible_creatures", -1))
	var culled: int = int(profile.get("culled_creatures", -1))
	var lods: Dictionary = profile.get("lod_level_counts", {}) as Dictionary
	_check(
		visible + culled == total,
		"render profile visible and culled counts partition living creatures"
	)
	_check(
		visible
			== int(lods.get("lod0", -1))
				+ int(lods.get("lod1", -1))
				+ int(lods.get("lod2", -1)),
		"render profile LOD counts sum to visible creatures"
	)
	_check(
		int(profile.get("submitted_instances", -1)) == visible
			and int(profile.get("lod_creatures", -1)) == visible,
		"render profile reports submitted and LOD aliases consistently"
	)
	_check(
		int(profile.get("estimated_primitives", -1)) >= 0
			and profile.get("viewport", "") is String
			and float(profile.get("camera_zoom", -1.0)) > 0.0,
		"render profile exposes primitives viewport and camera zoom"
	)
	_check(
		profile.get("triangles_per_lod", {}) as Dictionary != {},
		"render profile exposes per-LOD geometry counts"
	)


func _transform_at_screen_height(
	p_camera: Camera3D,
	p_screen: Vector2,
	p_height: float
) -> Transform3D:
	var origin: Vector3 = p_camera.project_ray_origin(p_screen)
	var direction: Vector3 = p_camera.project_ray_normal(p_screen)
	var distance: float = (p_height - origin.y) / direction.y
	var center: Vector3 = origin + direction * distance
	return Transform3D(
		Basis.IDENTITY,
		center - World3DScript.CREATURE_LOCAL_BOUNDS_CENTER
	)


func _lod_uploaded_count(p_world_3d: World3DScript) -> int:
	var count: int = 0
	for lod_name: String in [
		"CreatureInstances",
		"CreatureInstancesLOD1",
		"CreatureInstancesLOD2",
	]:
		var instance: MultiMeshInstance3D = (
			p_world_3d.find_child(lod_name, true, false)
			as MultiMeshInstance3D
		)
		if instance != null and instance.multimesh != null:
			count += instance.multimesh.visible_instance_count
	return count


func _mesh_bounds_are_finite(p_instance: MultiMeshInstance3D) -> bool:
	if (
		p_instance == null
		or p_instance.multimesh == null
		or p_instance.multimesh.mesh == null
	):
		return false
	var bounds: AABB = p_instance.multimesh.mesh.get_aabb()
	return (
		bounds.has_volume()
		and is_finite(bounds.position.x)
		and is_finite(bounds.position.y)
		and is_finite(bounds.position.z)
		and is_finite(bounds.size.x)
		and is_finite(bounds.size.y)
		and is_finite(bounds.size.z)
		and bounds.size.length() < 8.0
	)


func _dispose_fixture(p_fixture: Dictionary) -> void:
	var world_3d: World3DScript = p_fixture.get("world_3d") as World3DScript
	var camera: Camera3D = p_fixture.get("camera") as Camera3D
	if world_3d != null:
		world_3d.dispose()
		world_3d.free()
	if camera != null:
		camera.free()


func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		print("PASS: " + p_label)
	else:
		_failures += 1
		push_error("FAIL: " + p_label)
