extends SceneTree

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")
const CreaturePresentationScript = preload("res://src/creatures/presentation/creature_presentation.gd")
const DetailedCreatureRigScript = preload("res://src/3d/detailed_creature_rig.gd")
const LifeFormScript = preload("res://src/creatures/life_form.gd")

var _passed: int = 0
var _failures: int = 0
var _rig: DetailedCreatureRigScript = null

func _initialize() -> void:
	await _run()

func _run() -> void:
	await process_frame
	_rig = DetailedCreatureRigScript.new()
	root.add_child(_rig)
	await process_frame
	var creature: CreatureStateScript = CreatureStateScript.new(
		5,
		Vector2(8.0, 8.0),
		null
	)
	var idle: Dictionary = CreaturePresentationScript.describe(creature)
	_rig.sync_pose(creature, Transform3D.IDENTITY, idle, 0.0)
	var idle_state: Dictionary = _rig.get_animation_debug_state()
	_check(int(idle_state.mesh_count) >= 18, "detailed mammal owns a visible multipart silhouette")
	_check(idle_state.visible, "living creature activates the detailed rig")
	_check(
		(idle_state.legs as Array).all(func(value: float) -> bool: return absf(value) < 0.0001),
		"idle keeps the four legs still"
	)

	creature.current_action = BehaviorTypesScript.ActionId.EXPLORE
	creature.last_movement = Vector2.RIGHT
	var walk: Dictionary = CreaturePresentationScript.describe(creature)
	_rig.sync_pose(creature, Transform3D.IDENTITY, walk, 0.37)
	var walk_state: Dictionary = _rig.get_animation_debug_state()
	_check(
		(walk_state.legs as Array).any(func(value: float) -> bool: return absf(value) > 0.05),
		"walking moves articulated leg pivots"
	)
	_check(
		absf(float(walk_state.legs[0]) - float(walk_state.legs[1])) > 0.05,
		"diagonal legs use alternating stride phases"
	)

	creature.current_action = BehaviorTypesScript.ActionId.REST
	creature.last_movement = Vector2.ZERO
	var rest: Dictionary = CreaturePresentationScript.describe(creature)
	_rig.sync_pose(creature, Transform3D.IDENTITY, rest, 0.6)
	var rest_state: Dictionary = _rig.get_animation_debug_state()
	_check(
		float(rest_state.body_y) < -0.08,
		"resting lowers the articulated spine"
	)

	creature.current_action = BehaviorTypesScript.ActionId.SOCIALIZE
	creature.attention_remaining = 0.8
	creature.attention_creature_id = 9
	var social: Dictionary = CreaturePresentationScript.describe(creature)
	_rig.sync_pose(
		creature,
		Transform3D.IDENTITY,
		social,
		0.8,
		Vector3(2.0, 0.0, 3.0)
	)
	var social_state: Dictionary = _rig.get_animation_debug_state()
	_check(
		absf(float(social_state.neck_yaw)) > 0.2,
		"attention turns the neck toward the other creature"
	)

	creature.alive = false
	_rig.sync_pose(creature, Transform3D.IDENTITY, {}, 1.0)
	_check(not bool(_rig.get_animation_debug_state().visible), "dead creature leaves the detailed pool")

	_rig.queue_free()
	await process_frame
	var bird: DetailedCreatureRigScript = DetailedCreatureRigScript.new()
	bird.life_form = LifeFormScript.Kind.BIRD
	root.add_child(bird)
	await process_frame
	bird.sync_pose(
		creature,
		Transform3D.IDENTITY,
		CreaturePresentationScript.describe(creature),
		0.2
	)
	var bird_state: Dictionary = bird.get_animation_debug_state()
	_check((bird_state.legs as Array).size() == 2, "bird form uses two articulated legs")
	bird.queue_free()
	await process_frame
	var reptile: DetailedCreatureRigScript = DetailedCreatureRigScript.new()
	reptile.life_form = LifeFormScript.Kind.REPTILE
	root.add_child(reptile)
	await process_frame
	_check(
		(reptile.get_animation_debug_state().legs as Array).size() == 4,
		"reptile form keeps a low four-legged plan"
	)
	reptile.queue_free()
	await process_frame
	print(
		"Creature rig rendering: %d passed, %d failures"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		return
	_failures += 1
	push_error("FAIL: " + p_label)

