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
		"Creature phenotype rendering: %d passed, %d failures"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)


func _run() -> void:
	var fixture: Dictionary = _create_fixture()
	_test_instancing_and_roles(fixture)
	_test_distinct_phenotypes(fixture)
	_test_every_trait_reaches_visual_data(fixture)
	_test_trait_bounds_stay_renderable(fixture)
	_test_sex_is_secondary(fixture)
	_test_renderer_does_not_mutate_valid_phenotypes(fixture)
	_test_null_phenotype_uses_defaults(fixture)
	_dispose_fixture(fixture)


func _create_fixture() -> Dictionary:
	var world: WorldGridScript = WorldGridScript.new(24, 24, 4242, "temperate")
	var creatures: CreatureSystemScript = CreatureSystemScript.new(4242, 0, 2)

	var genome_a: GenomeScript = GenomeScript.new(null, false)
	var genome_b: GenomeScript = GenomeScript.new(null, false)
	genome_a.sex = 0.0
	genome_b.sex = 0.0

	var position: Vector2 = Vector2(9.5, 9.5)
	var creature_a: CreatureStateScript = CreatureStateScript.new(
		1,
		position,
		genome_a,
		0
	)
	var creature_b: CreatureStateScript = CreatureStateScript.new(
		2,
		position,
		genome_b,
		0
	)
	creature_a.last_movement = Vector2.RIGHT
	creature_b.last_movement = Vector2.RIGHT
	creatures.creatures.append(creature_a)
	creatures.creatures.append(creature_b)

	_set_distinct_phenotypes(creature_a, creature_b)

	var world_3d: World3DScript = World3DScript.new()
	root.add_child(world_3d)
	world_3d.configure(world, creatures, 4242, 2.0)

	var instances: MultiMeshInstance3D = (
		world_3d.find_child("CreatureInstances", true, false)
		as MultiMeshInstance3D
	)
	return {
		"world": world,
		"creatures": creatures,
		"creature_a": creature_a,
		"creature_b": creature_b,
		"world_3d": world_3d,
		"instances": instances,
		"multimesh": instances.multimesh if instances != null else null,
	}


func _dispose_fixture(p_fixture: Dictionary) -> void:
	var world_3d: World3DScript = p_fixture.get("world_3d") as World3DScript
	if world_3d == null:
		return
	world_3d.dispose()
	world_3d.free()


func _test_instancing_and_roles(p_fixture: Dictionary) -> void:
	var world_3d: World3DScript = p_fixture.get("world_3d") as World3DScript
	var instances: MultiMeshInstance3D = (
		p_fixture.get("instances") as MultiMeshInstance3D
	)
	var multimesh: MultiMesh = p_fixture.get("multimesh") as MultiMesh
	var creature_nodes: Array[Node] = world_3d.find_children(
		"CreatureInstances",
		"MultiMeshInstance3D",
		true,
		false
	)

	_check(
		creature_nodes.size() == 1 and instances != null,
		"LOD0 has one shared creature MultiMeshInstance"
	)
	_check(
		multimesh != null
			and multimesh.use_colors
			and multimesh.use_custom_data
			and multimesh.transform_format == MultiMesh.TRANSFORM_3D,
		"creature MultiMesh carries transforms, colors and custom traits"
	)
	_check(
		multimesh != null
			and multimesh.instance_count >= 2
			and multimesh.visible_instance_count == 2,
		"all fixture creatures use reserved LOD0 capacity in one MultiMesh"
	)
	var lod1: MultiMeshInstance3D = (
		world_3d.find_child("CreatureInstancesLOD1", true, false)
		as MultiMeshInstance3D
	)
	var lod2: MultiMeshInstance3D = (
		world_3d.find_child("CreatureInstancesLOD2", true, false)
		as MultiMeshInstance3D
	)
	_check(
		lod1 != null
		and lod2 != null
		and lod1.multimesh.visible_instance_count == 0
		and lod2.multimesh.visible_instance_count == 0,
		"empty LOD1 and LOD2 stay inactive when no camera is present"
	)
	_check(
		multimesh != null
			and multimesh.mesh != null
			and multimesh.mesh.get_surface_count() == 1,
		"creature geometry remains one mesh surface"
	)

	if multimesh == null or multimesh.mesh == null:
		return
	var arrays: Array = multimesh.mesh.surface_get_arrays(0)
	var uv2s: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var found_roles: Dictionary = {}
	for uv: Vector2 in uv2s:
		found_roles[roundi(uv.y)] = true
	for role: int in range(0, 9):
		_check(
			found_roles.has(role),
			"creature mesh contains role tag %d" % role
		)


func _test_distinct_phenotypes(p_fixture: Dictionary) -> void:
	_set_distinct_phenotypes(
		p_fixture.get("creature_a") as CreatureStateScript,
		p_fixture.get("creature_b") as CreatureStateScript
	)
	var world_3d: World3DScript = p_fixture.get("world_3d") as World3DScript
	world_3d.update_creatures()

	var signature_a: Dictionary = _visual_signature(
		world_3d,
		p_fixture.get("creature_a") as CreatureStateScript
	)
	var signature_b: Dictionary = _visual_signature(
		world_3d,
		p_fixture.get("creature_b") as CreatureStateScript
	)
	var transform_a: Transform3D = signature_a.get("transform") as Transform3D
	var transform_b: Transform3D = signature_b.get("transform") as Transform3D
	var color_a: Color = signature_a.get("color") as Color
	var color_b: Color = signature_b.get("color") as Color

	_check(transform_a.basis != transform_b.basis, "phenotype changes creature transform")
	_check(
		_color_distance_rgb(color_a, color_b) > 0.35,
		"phenotype hue produces distinct coat color"
	)
	_check(
		signature_a.get("custom") != signature_b.get("custom"),
		"phenotype traits produce distinct custom data"
	)


func _test_every_trait_reaches_visual_data(p_fixture: Dictionary) -> void:
	var creature: CreatureStateScript = (
		p_fixture.get("creature_a") as CreatureStateScript
	)
	var world_3d: World3DScript = p_fixture.get("world_3d") as World3DScript
	var baseline_data: Dictionary = _baseline_phenotype_data()
	creature.genome.phenotype = PhenotypeScript.new(baseline_data)
	world_3d.update_creatures()
	var baseline: Dictionary = _visual_signature(world_3d, creature)

	for trait_name: String in PhenotypeScript.TRAIT_NAMES:
		var phenotype: PhenotypeScript = PhenotypeScript.new(baseline_data)
		var bounds: Vector2 = PhenotypeScript.trait_bounds(trait_name)
		var baseline_value: float = float(baseline_data.get(trait_name, bounds.x))
		phenotype.set_trait(
			trait_name,
			bounds.x
			if absf(baseline_value - bounds.x) > absf(baseline_value - bounds.y)
			else bounds.y
		)
		creature.genome.phenotype = phenotype
		world_3d.update_creatures()
		_check(
			_visual_signature(world_3d, creature) != baseline,
			"trait maps to visual data: " + trait_name
		)


func _test_trait_bounds_stay_renderable(p_fixture: Dictionary) -> void:
	var creature_a: CreatureStateScript = (
		p_fixture.get("creature_a") as CreatureStateScript
	)
	var creature_b: CreatureStateScript = (
		p_fixture.get("creature_b") as CreatureStateScript
	)
	for creature_pair: Array in [
		[creature_a, 0],
		[creature_b, 1],
	]:
		var creature: CreatureStateScript = creature_pair[0] as CreatureStateScript
		var boundary_index: int = int(creature_pair[1])
		var phenotype: PhenotypeScript = PhenotypeScript.new()
		for trait_name: String in PhenotypeScript.TRAIT_NAMES:
			var bounds: Vector2 = PhenotypeScript.trait_bounds(trait_name)
			phenotype.set_trait(
				trait_name,
				bounds.x if boundary_index == 0 else bounds.y
			)
		creature.genome.phenotype = phenotype

	var world_3d: World3DScript = p_fixture.get("world_3d") as World3DScript
	world_3d.update_creatures()

	_check(
		_valid_creature_data(world_3d, creature_a),
		"minimum phenotype bounds produce finite render data"
	)
	_check(
		_valid_creature_data(world_3d, creature_b),
		"maximum phenotype bounds produce finite render data"
	)


func _test_sex_is_secondary(p_fixture: Dictionary) -> void:
	var creature_a: CreatureStateScript = (
		p_fixture.get("creature_a") as CreatureStateScript
	)
	var creature_b: CreatureStateScript = (
		p_fixture.get("creature_b") as CreatureStateScript
	)
	var baseline: Dictionary = _baseline_phenotype_data()
	creature_a.genome.phenotype = PhenotypeScript.new(baseline)
	creature_b.genome.phenotype = PhenotypeScript.new(baseline)
	creature_a.genome.sex = 0.0
	creature_b.genome.sex = 1.0

	var world_3d: World3DScript = p_fixture.get("world_3d") as World3DScript
	world_3d.update_creatures()
	var signature_a: Dictionary = _visual_signature(world_3d, creature_a)
	var signature_b: Dictionary = _visual_signature(world_3d, creature_b)
	var color_a: Color = signature_a.get("color") as Color
	var color_b: Color = signature_b.get("color") as Color

	_check(
		_color_distance_rgb(color_a, color_b) < 0.0001,
		"sex does not change the base coat palette"
	)
	_check(
		absf(color_a.a - color_b.a) > 0.99,
		"sex is encoded only as a secondary accent signal"
	)
	_check(
		signature_a.get("custom") == signature_b.get("custom"),
		"sex does not replace phenotype custom data"
	)


func _test_renderer_does_not_mutate_valid_phenotypes(p_fixture: Dictionary) -> void:
	var creature: CreatureStateScript = (
		p_fixture.get("creature_a") as CreatureStateScript
	)
	var phenotype_data: Dictionary = _baseline_phenotype_data()
	creature.genome.phenotype = PhenotypeScript.new(phenotype_data)
	var position_before: Vector2 = creature.position
	var movement_before: Vector2 = creature.last_movement
	var energy_before: float = creature.energy

	var world_3d: World3DScript = p_fixture.get("world_3d") as World3DScript
	world_3d.update_creatures()

	_check(
		creature.genome.get_phenotype().to_data() == phenotype_data,
		"renderer leaves valid phenotype data unchanged"
	)
	_check(
		creature.position == position_before
			and creature.last_movement == movement_before
			and is_equal_approx(creature.energy, energy_before),
		"renderer leaves biological state unchanged"
	)


func _test_null_phenotype_uses_defaults(p_fixture: Dictionary) -> void:
	var creature: CreatureStateScript = (
		p_fixture.get("creature_a") as CreatureStateScript
	)
	var world_3d: World3DScript = p_fixture.get("world_3d") as World3DScript
	creature.genome.phenotype = null
	world_3d.update_creatures()

	_check(
		creature.genome.phenotype == null,
		"renderer does not mutate a missing domain phenotype"
	)
	_check(
		_valid_creature_data(world_3d, creature),
		"render-only fallback phenotype produces valid visual data"
	)


func _set_distinct_phenotypes(
	p_a: CreatureStateScript,
	p_b: CreatureStateScript
) -> void:
	p_a.genome.phenotype = PhenotypeScript.new({
		"body_size": 0.72,
		"hue": 0.05,
		"markings": 0.10,
		"leg_ratio": 0.70,
		"tail": 0.15,
		"ear": 0.20,
		"horn": 0.05,
		"coat": 0.20,
		"skull": 0.15,
		"thermal_adaptation": -0.85,
		"fat_reserve": 0.10,
	})
	p_b.genome.phenotype = PhenotypeScript.new({
		"body_size": 1.42,
		"hue": 0.68,
		"markings": 0.90,
		"leg_ratio": 1.40,
		"tail": 0.90,
		"ear": 0.85,
		"horn": 0.95,
		"coat": 0.90,
		"skull": 0.85,
		"thermal_adaptation": 0.85,
		"fat_reserve": 0.90,
	})


func _baseline_phenotype_data() -> Dictionary:
	return {
		"body_size": 1.0,
		"hue": 0.12,
		"markings": 0.25,
		"leg_ratio": 1.0,
		"tail": 0.40,
		"ear": 0.55,
		"horn": 0.10,
		"coat": 0.45,
		"skull": 0.50,
		"thermal_adaptation": 0.0,
		"fat_reserve": 0.35,
	}


func _visual_signature(
	p_world_3d: World3DScript,
	p_creature: CreatureStateScript
) -> Dictionary:
	var phenotype: PhenotypeScript = (
		p_world_3d.call("_creature_phenotype", p_creature) as PhenotypeScript
	)
	# The dummy renderer cannot read back MultiMesh instance buffers in headless mode.
	return {
		"transform": p_world_3d.call(
			"_creature_transform",
			p_creature,
			phenotype,
			0.0
		) as Transform3D,
		"color": p_world_3d.call(
			"_creature_color",
			p_creature,
			phenotype
		) as Color,
		"custom": p_world_3d.call(
			"_creature_custom_data",
			phenotype
		) as Color,
	}


func _valid_creature_data(
	p_world_3d: World3DScript,
	p_creature: CreatureStateScript
) -> bool:
	if p_world_3d == null or p_creature == null:
		return false
	var signature: Dictionary = _visual_signature(p_world_3d, p_creature)
	var transform: Transform3D = signature.get("transform") as Transform3D
	var determinant: float = transform.basis.determinant()
	if not is_finite(determinant) or determinant <= 0.0:
		return false
	for value: float in [
		transform.origin.x,
		transform.origin.y,
		transform.origin.z,
	]:
		if not is_finite(value):
			return false
	return (
		_valid_color(signature.get("color") as Color)
		and _valid_color(signature.get("custom") as Color)
	)


func _valid_color(p_color: Color) -> bool:
	for value: float in [p_color.r, p_color.g, p_color.b, p_color.a]:
		if not is_finite(value) or value < 0.0 or value > 1.0:
			return false
	return true


func _color_distance_rgb(p_a: Color, p_b: Color) -> float:
	return absf(p_a.r - p_b.r) + absf(p_a.g - p_b.g) + absf(p_a.b - p_b.b)


func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		print("PASS: " + p_label)
	else:
		_failures += 1
		push_error("FAIL: " + p_label)
