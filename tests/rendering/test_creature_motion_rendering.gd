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
	_run()
	print(
		"Creature motion rendering: %d passed, %d failures"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)


func _run() -> void:
	var fixture: Dictionary = _create_motion_fixture()
	_test_multiple_intermediate_positions_and_domain_integrity(fixture)
	_test_interrupted_segment_and_selected_marker_follow_visual(fixture)
	_test_interpolated_terrain_height(fixture)
	_test_shortest_path_yaw(fixture)
	_test_resting_settles_without_stride(fixture)
	_test_teleport_and_invalidation_snap(fixture)
	_test_motion_color_packing_preserves_custom_traits(fixture)
	_dispose_fixture(fixture)

	var cadence_fixture: Dictionary = _create_culling_fixture()
	_test_culling_and_selection_are_unchanged(cadence_fixture)
	_test_lod_motion_cadence_and_profile(cadence_fixture)
	_dispose_fixture(cadence_fixture)

	_test_visual_pool_is_bounded()


func _create_motion_fixture() -> Dictionary:
	var world: WorldGridScript = WorldGridScript.new(
		24,
		24,
		4242,
		"temperate"
	)
	var creatures: CreatureSystemScript = CreatureSystemScript.new(
		4242,
		0,
		20
	)
	var creature: CreatureStateScript = _new_creature(
		1,
		Vector2(8.5, 8.5),
		1.0,
		0.35
	)
	creatures.creatures.append(creature)

	var renderer: World3DScript = World3DScript.new()
	root.add_child(renderer)
	renderer.configure(world, creatures, 4242, 2.0)
	return {
		"world": world,
		"creatures": creatures,
		"creature": creature,
		"renderer": renderer,
	}


func _test_multiple_intermediate_positions_and_domain_integrity(
	p_fixture: Dictionary
) -> void:
	var renderer: World3DScript = p_fixture.get("renderer") as World3DScript
	var creature: CreatureStateScript = (
		p_fixture.get("creature") as CreatureStateScript
	)
	var original: Vector2 = creature.position
	var target: Vector2 = original + Vector2(0.80, 0.35)
	creature.position = target
	var domain_movement: Vector2 = creature.last_movement
	var domain_energy: float = creature.energy
	var domain_phenotype: Dictionary = creature.genome.phenotype.to_data()
	var domain_weights: PackedFloat32Array = (
		creature.genome.input_weights.duplicate()
	)

	renderer.update_creatures()
	var state_zero: Dictionary = renderer.get_creature_visual_state(creature.id)
	_check(
		Vector2(state_zero.get("visual_position")) == original
		and Vector2(state_zero.get("target_position")) == target,
		"new logical target begins interpolation at the previous target"
	)

	renderer.advance_creature_visuals(1.0 / 60.0)
	var state_one: Dictionary = renderer.get_creature_visual_state(creature.id)
	renderer.advance_creature_visuals(1.0 / 60.0)
	var state_two: Dictionary = renderer.get_creature_visual_state(creature.id)
	var position_one: Vector2 = state_one.get("visual_position") as Vector2
	var position_two: Vector2 = state_two.get("visual_position") as Vector2
	_check(
		position_one != original
		and position_two != position_one
		and position_one != target
		and position_two != target,
		"one 10 Hz logical move produces multiple 60 Hz visual positions"
	)
	_check(
		(target - position_one).length() < (target - original).length()
		and (target - position_two).length()
			< (target - position_one).length(),
		"visual positions progress monotonically toward the target"
	)
	_check(
		creature.position == target
		and creature.last_movement == domain_movement
		and is_equal_approx(creature.energy, domain_energy)
		and creature.genome.phenotype.to_data() == domain_phenotype
		and creature.genome.input_weights == domain_weights,
		"smooth rendering never mutates domain position movement energy or genome"
	)

func _test_interrupted_segment_and_selected_marker_follow_visual(
	p_fixture: Dictionary
) -> void:
	var renderer: World3DScript = p_fixture.get("renderer") as World3DScript
	var creature: CreatureStateScript = (
		p_fixture.get("creature") as CreatureStateScript
	)
	creature.position += Vector2(0.80, 0.20)
	renderer.update_creatures()
	renderer.advance_creature_visuals(1.0 / 30.0)
	var before_interrupt: Dictionary = renderer.get_creature_visual_state(
		creature.id
	)
	var before_position: Vector2 = (
		before_interrupt.get("visual_position", Vector2.ZERO) as Vector2
	)
	creature.position += Vector2(0.60, -0.15)
	renderer.update_creatures()
	var after_interrupt: Dictionary = renderer.get_creature_visual_state(
		creature.id
	)
	_check(
		(
			after_interrupt.get("visual_position", Vector2.ZERO)
			as Vector2
		).distance_to(before_position) < 0.0001,
		"a target received mid-segment starts from the current visual position"
	)

	renderer.set_selected_id(creature.id)
	renderer.call("_update_selection_marker")
	var marker: MeshInstance3D = renderer.find_child(
		"SelectedCreatureMarker",
		true,
		false
	) as MeshInstance3D
	var marker_visual: Vector3 = (
		renderer.get_creature_visual_state(creature.id).get(
			"world_position",
			Vector3.ZERO
		) as Vector3
	)
	_check(
		marker != null
		and marker.visible
		and is_equal_approx(marker.position.y, marker_visual.y + 0.025),
		"selection marker sits just above the interpolated creature ground"
	)
	creature.position += Vector2(0.50, 0.25)
	renderer.update_creatures()
	renderer.advance_creature_visuals(1.0 / 30.0)
	renderer.call("_update_selection_marker")
	_check(
		marker.position.distance_to(marker_visual) > 0.001,
		"selection marker follows continued visual interpolation"
	)


func _test_interpolated_terrain_height(p_fixture: Dictionary) -> void:
	var renderer: World3DScript = p_fixture.get("renderer") as World3DScript
	var creature: CreatureStateScript = (
		p_fixture.get("creature") as CreatureStateScript
	)
	renderer.advance_creature_visuals(1.0 / 60.0)
	var state: Dictionary = renderer.get_creature_visual_state(creature.id)
	var visual_position: Vector2 = state.get("visual_position") as Vector2
	var world_position: Vector3 = state.get("world_position") as Vector3
	var bob: float = float(state.get("bob_offset", 0.0))
	var visual_height: float = renderer.call(
		"_cached_height_at_grid_position",
		visual_position
	) as float
	var exact_height: float = renderer.call(
		"_height_at_grid_position",
		visual_position
	) as float
	_check(
		is_equal_approx(
			world_position.y,
			visual_height + 0.045 + bob
		)
		and is_equal_approx(world_position.x, visual_position.x * 2.0)
		and is_equal_approx(world_position.z, visual_position.y * 2.0),
		"terrain height follows the current interpolated grid position"
	)
	_check(
		absf(visual_height - exact_height) <= 0.08,
		"renderer height cache tracks the existing visual terrain sampler"
	)


func _test_shortest_path_yaw(p_fixture: Dictionary) -> void:
	var renderer: World3DScript = p_fixture.get("renderer") as World3DScript
	var creature: CreatureStateScript = (
		p_fixture.get("creature") as CreatureStateScript
	)
	creature.resting = false
	creature.last_movement = _movement_for_yaw(deg_to_rad(179.0))
	renderer.invalidate_creature_visual_state(creature.id)
	creature.last_movement = _movement_for_yaw(deg_to_rad(-179.0))
	renderer.update_creatures()
	var before: float = float(
		renderer.get_creature_visual_state(creature.id).get("yaw")
	)
	renderer.advance_creature_visuals(1.0 / 60.0)
	var after: float = float(
		renderer.get_creature_visual_state(creature.id).get("yaw")
	)
	var shortest_delta: float = wrapf(after - before, -PI, PI)
	_check(
		shortest_delta > 0.0
		and shortest_delta < deg_to_rad(1.0),
		"yaw crosses the angle seam by the shortest path"
	)


func _test_resting_settles_without_stride(p_fixture: Dictionary) -> void:
	var renderer: World3DScript = p_fixture.get("renderer") as World3DScript
	var creature: CreatureStateScript = (
		p_fixture.get("creature") as CreatureStateScript
	)
	creature.resting = true
	creature.position += Vector2(0.18, 0.09)
	renderer.update_creatures()
	for frame: int in range(6):
		renderer.advance_creature_visuals(1.0 / 60.0)
	var state: Dictionary = renderer.get_creature_visual_state(creature.id)
	_check(
		Vector2(state.get("visual_position")) == creature.position
		and Vector2(state.get("visual_velocity")) == Vector2.ZERO,
		"resting position settles immediately without residual sliding"
	)
	_check(
		float(state.get("motion_scalar", 1.0)) <= 0.0
		and is_equal_approx(float(state.get("bob_offset", 1.0)), 0.0)
		and is_equal_approx(float(state.get("motion_phase", 1.0)), 0.0),
		"resting has no stride scalar phase or bob"
	)


func _test_teleport_and_invalidation_snap(p_fixture: Dictionary) -> void:
	var renderer: World3DScript = p_fixture.get("renderer") as World3DScript
	var creature: CreatureStateScript = (
		p_fixture.get("creature") as CreatureStateScript
	)
	creature.resting = false
	creature.position = Vector2(17.0, 14.0)
	renderer.reset_motion_cadence_profile()
	renderer.invalidate_creature_visual_state(creature.id)
	var reset_state: Dictionary = renderer.get_creature_visual_state(creature.id)
	_check(
		Vector2(reset_state.get("previous_target"))
			== Vector2(reset_state.get("target_position"))
		and Vector2(reset_state.get("visual_position")) == creature.position,
		"explicit visual invalidation snaps once to a reset target"
	)
	_check(
		float(renderer.get_motion_profile().get(
			"max_visual_jump_world_units",
			1.0
		)) == 0.0,
		"reset snap is not counted as a cross-world interpolated jump"
	)

	creature.position = Vector2(2.0, 2.0)
	renderer.update_creatures()
	var teleport_state: Dictionary = renderer.get_creature_visual_state(
		creature.id
	)
	_check(
		Vector2(teleport_state.get("visual_position")) == creature.position
		and Vector2(teleport_state.get("previous_target")) == creature.position
		and Vector2(teleport_state.get("target_position")) == creature.position,
		"large spontaneous domain displacement snaps instead of sweeping"
	)


func _test_motion_color_packing_preserves_custom_traits(
	p_fixture: Dictionary
) -> void:
	var renderer: World3DScript = p_fixture.get("renderer") as World3DScript
	var creature: CreatureStateScript = (
		p_fixture.get("creature") as CreatureStateScript
	)
	var phenotype: PhenotypeScript = creature.genome.phenotype
	var custom_before: Color = renderer.call(
		"_creature_custom_data",
		phenotype
	) as Color
	var base_color: Color = Color(0.2, 0.4, 0.6, 0.0)
	var packed: Color = renderer.call(
		"_creature_motion_color",
		base_color,
		0.58
	) as Color
	var encoded: float = floor(packed.a * 255.0 + 0.5)
	var decoded_sex: float = fmod(encoded, 8.0) / 7.0
	var decoded_motion: float = floor(encoded / 8.0) / 31.0
	_check(
		is_equal_approx(decoded_sex, 0.0)
		and absf(decoded_motion - 0.58) <= 1.0 / 31.0,
		"instance alpha packs secondary sex and motion without using custom data"
	)
	_check(
		(
			renderer.call("_creature_custom_data", phenotype) as Color
		) == custom_before,
		"motion packing leaves phenotype custom-data encoding unchanged"
	)
	_check(
		float(renderer.call("_visual_bob_amplitude", World3DScript.CREATURE_LOD0))
			> float(renderer.call(
				"_visual_bob_amplitude",
				World3DScript.CREATURE_LOD1
			))
		and is_equal_approx(
			float(renderer.call(
				"_visual_bob_amplitude",
				World3DScript.CREATURE_LOD2
			)),
			0.0
		),
		"LOD0 has stronger gait bob, LOD1 lighter, and LOD2 silhouette only"
	)


func _test_culling_and_selection_are_unchanged(p_fixture: Dictionary) -> void:
	var renderer: World3DScript = p_fixture.get("renderer") as World3DScript
	var visible: Dictionary = renderer.get_render_profile()
	_check(
		int(visible.get("visible_creatures", -1)) == 1
		and int(visible.get("culled_creatures", -1)) == 1
		and is_equal_approx(
			float(visible.get("cull_margin_pixels", -1.0)),
			16.0
		),
		"16-pixel culling margin still omits the off-screen creature"
	)
	var creatures: CreatureSystemScript = (
		p_fixture.get("creatures") as CreatureSystemScript
	)
	var selected: CreatureStateScript = (
		creatures.creatures[1] as CreatureStateScript
	)
	renderer.set_selected_id(selected.id)
	var selected_profile: Dictionary = renderer.get_render_profile()
	_check(
		int(selected_profile.get("visible_creatures", -1)) == 2
		and int(selected_profile.get("culled_creatures", -1)) == 0
		and int(selected_profile.get("lod0_count", -1)) == 1,
		"selected override still bypasses culling and forces LOD0"
	)
	renderer.set_selected_id(-1)


func _test_lod_motion_cadence_and_profile(p_fixture: Dictionary) -> void:
	var renderer: World3DScript = p_fixture.get("renderer") as World3DScript
	renderer.reset_motion_cadence_profile()
	for frame: int in range(60):
		renderer.advance_creature_visuals(1.0 / 60.0)
	var profile: Dictionary = renderer.get_motion_profile()
	var lod0_updates: int = int(profile.get("lod0_transform_updates", -1))
	var lod1_updates: int = int(profile.get("lod1_transform_updates", -1))
	var lod2_updates: int = int(profile.get("lod2_transform_updates", -1))
	var lod0_target: float = float(profile.get("lod0_target_hz", 60.0))
	var lod1_target: float = float(profile.get("lod1_target_hz", 24.0))
	var lod2_target: float = float(profile.get("lod2_target_hz", 18.0))
	_check(
		absi(lod0_updates - roundi(lod0_target)) <= 2
		and absi(lod1_updates - roundi(lod1_target)) <= 2
		and absi(lod2_updates - roundi(lod2_target)) <= 2,
		"transform cadence matches the configured close/medium/global LOD rates"
	)
	_check(
		absf(float(profile.get("lod0_measured_hz", 0.0)) - lod0_target) <= 3.0
		and absf(float(profile.get("lod1_measured_hz", 0.0)) - lod1_target) <= 2.0
		and absf(float(profile.get("lod2_measured_hz", 0.0)) - lod2_target) <= 2.0,
		"renderer measures and reports each configured motion cadence"
	)
	_check(
		int(profile.get("membership_refreshes", 99))
			<= 12,
		"stationary camera does not reclassify every LOD on every render frame"
	)
	_check(
		profile.has("target_update_count")
		and profile.has("max_visual_jump_world_units")
		and float(profile.get("max_visual_jump_world_units", -1.0)) >= 0.0,
		"motion profile exposes target updates and maximum visual jump"
	)


func _test_visual_pool_is_bounded() -> void:
	var world: WorldGridScript = WorldGridScript.new(
		48,
		48,
		4242,
		"temperate"
	)
	var creatures: CreatureSystemScript = CreatureSystemScript.new(
		4242,
		0,
		1000
	)
	var shared_genome: GenomeScript = GenomeScript.new(null, false)
	shared_genome.phenotype = PhenotypeScript.new()
	for index: int in range(1000):
		var creature: CreatureStateScript = CreatureStateScript.new(
			index + 1,
			Vector2(
				1.0 + float(index % 46),
				1.0 + float(index / 46)
			),
			shared_genome,
			0
		)
		creature.last_movement = Vector2.RIGHT
		creatures.creatures.append(creature)

	var renderer: World3DScript = World3DScript.new()
	root.add_child(renderer)
	renderer.configure(world, creatures, 4242, 2.0)
	var first_profile: Dictionary = renderer.get_motion_profile()
	_check(
		int(first_profile.get("visual_pool_size", -1)) == 1000
		and int(first_profile.get("visual_dictionary_size", -1)) == 1000,
		"1000-creature visual state is exactly keyed and bounded"
	)

	for creature: CreatureStateScript in creatures.creatures:
		creature.id += 10000
	renderer.update_creatures()
	var replacement_profile: Dictionary = renderer.get_motion_profile()
	_check(
		int(replacement_profile.get("visual_pool_size", -1)) == 1000
		and int(replacement_profile.get("visual_dictionary_size", -1)) == 1000
		and int(replacement_profile.get("visual_pool_capacity", -1)) == 1000,
		"replacing creature IDs prunes stale slots without dictionary growth"
	)
	renderer.dispose()
	renderer.free()


func _create_culling_fixture() -> Dictionary:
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
	creatures.creatures.append(
		_new_creature(1, Vector2(0.5, 0.5), 0.72, 0.35)
	)
	creatures.creatures.append(
		_new_creature(2, Vector2(24.0, 24.0), 1.2, 0.50)
	)

	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 60.0
	camera.near = 0.1
	camera.far = 500.0
	camera.position = Vector3(1.0, 100.0, 1.0)
	camera.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	root.add_child(camera)
	camera.make_current()

	var renderer: World3DScript = World3DScript.new()
	root.add_child(renderer)
	renderer.configure(world, creatures, 4242, 2.0)
	return {
		"world": world,
		"creatures": creatures,
		"camera": camera,
		"renderer": renderer,
	}


func _new_creature(
	p_id: int,
	p_position: Vector2,
	p_body_size: float,
	p_fat_reserve: float
) -> CreatureStateScript:
	var genome: GenomeScript = GenomeScript.new(null, false)
	genome.sex = 0.0
	genome.phenotype = PhenotypeScript.new({
		"body_size": p_body_size,
		"hue": 0.12,
		"markings": 0.25,
		"leg_ratio": 1.0,
		"tail": 0.40,
		"ear": 0.55,
		"horn": 0.10,
		"coat": 0.45,
		"skull": 0.50,
		"thermal_adaptation": 0.0,
		"fat_reserve": p_fat_reserve,
	})
	var creature: CreatureStateScript = CreatureStateScript.new(
		p_id,
		p_position,
		genome,
		0
	)
	creature.last_movement = Vector2.RIGHT
	creature.energy = 90.0
	return creature


func _movement_for_yaw(p_yaw: float) -> Vector2:
	return Vector2(sin(p_yaw), cos(p_yaw))


func _dispose_fixture(p_fixture: Dictionary) -> void:
	var renderer: World3DScript = p_fixture.get("renderer") as World3DScript
	var camera: Camera3D = p_fixture.get("camera") as Camera3D
	if renderer != null:
		renderer.dispose()
		renderer.free()
	if camera != null:
		camera.free()


func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		print("PASS: " + p_label)
	else:
		_failures += 1
		push_error("FAIL: " + p_label)
