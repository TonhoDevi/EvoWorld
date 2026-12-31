class_name CreatureBehaviorController
extends RefCounted

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const WorldGridScript = preload("res://src/world/world_grid.gd")
const SensorSystemScript = preload("res://src/evolution/sensor_system.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")
const BehaviorInputScript = preload("res://src/creatures/behavior/behavior_input.gd")
const GoalScoredScript = preload("res://src/creatures/behavior/goal_scored.gd")
const UtilityGoalSelectorScript = preload("res://src/creatures/behavior/utility_goal_selector.gd")
const ActionStateScript = preload("res://src/creatures/behavior/action_state.gd")
const ActionStateMachineScript = preload("res://src/creatures/behavior/action_state_machine.gd")
const MemoryTypesScript = preload("res://src/creatures/memory/memory_types.gd")
const MemoryRecordScript = preload("res://src/creatures/memory/memory_record.gd")
const TerritorySystemScript = preload("res://src/ecology/territory/territory_system.gd")
const NavigationFieldSystemScript = preload("res://src/navigation/navigation_field_system.gd")
const NavigationGridScript = preload("res://src/navigation/navigation_grid.gd")
const InstinctProfileScript = preload("res://src/creatures/behavior/instincts/instinct_profile.gd")
const InstinctCatalogScript = preload("res://src/creatures/behavior/instincts/instinct_catalog.gd")
const InstinctModifiersScript = preload("res://src/creatures/behavior/instincts/instinct_modifiers.gd")

# Phase-1 query radii preserve the prior CreatureSystem resource selection:
# food 14, fresh water 16, forest shelter 18, and opposite-sex partner 16.
const FOOD_QUERY_RADIUS: float = 14.0
const WATER_QUERY_RADIUS: float = 16.0
const SHELTER_QUERY_RADIUS: float = 18.0
const MATE_QUERY_RADIUS: float = 16.0
const CREATURE_BUCKET_SIZE: float = 4.0
const TARGET_REACHED_DISTANCE: float = 0.45
const MATE_REACHED_DISTANCE: float = 2.5
const TARGET_NEURAL_MODULATION: float = 0.25
const MIN_REEVALUATION_SECONDS: float = 3.0
const MAX_REEVALUATION_SECONDS: float = 6.0
const REPRODUCTION_MIN_AGE: float = 10.0
const REPRODUCTION_MIN_ENERGY: float = 75.0
const REPRODUCTION_MAX_THIRST: float = 45.0
const REPRODUCTION_MAX_HUNGER: float = 45.0
const REPRODUCTION_MAX_TIREDNESS: float = 55.0
const CRITICAL_NEED: float = 0.95
const FOOD_SATISFIED_THRESHOLD: float = 15.0
const WATER_SATISFIED_THRESHOLD: float = 12.0
const REST_SATISFIED_THRESHOLD: float = 25.0
const INVALID_TARGET: Vector2 = Vector2(-INF, -INF)
const TARGET_SOURCE_NONE: StringName = &"none"
const TARGET_SOURCE_DIRECT: StringName = &"direct"
const TARGET_SOURCE_MEMORY: StringName = &"memory"
const MEMORY_SUCCESS_CONFIDENCE_BASE: float = 0.62
const MEMORY_SUCCESS_CONFIDENCE_GAIN: float = 0.26
const MEMORY_SUCCESS_STRENGTH_BASE: float = 0.42
const MEMORY_SUCCESS_STRENGTH_GAIN: float = 0.28
const MEMORY_SUCCESS_USEFULNESS_BASE: float = 0.52
const MEMORY_SUCCESS_USEFULNESS_GAIN: float = 0.30
const MEMORY_FAILURE_CONFIDENCE: float = 0.42
const MEMORY_FAILURE_STRENGTH: float = 0.30
const MEMORY_FAILURE_USEFULNESS: float = 0.48
const MEMORY_POSITION_TOLERANCE: float = 0.05
const DANGER_AVOIDANCE_RADIUS: float = 8.0
const NAVIGATION_STUCK_REPATH_SECONDS: float = 1.25
const SOCIAL_ATTENTION_RADIUS: float = 2.8
const SOCIAL_ATTENTION_MIN_SECONDS: float = 0.85
const SOCIAL_ATTENTION_MAX_SECONDS: float = 1.35
const SOCIAL_ATTENTION_COOLDOWN: float = 5.0

var _sensor_system: SensorSystemScript = null
var _territory_system: TerritorySystemScript = null
var _navigation_fields: NavigationFieldSystemScript = null
var _creature_buckets: Array[Array] = []
var _selector: UtilityGoalSelectorScript = UtilityGoalSelectorScript.new()
var _state_machine: ActionStateMachineScript = ActionStateMachineScript.new()
var _input: BehaviorInputScript = BehaviorInputScript.new()
var _candidate_food: Vector2 = INVALID_TARGET
var _candidate_water: Vector2 = INVALID_TARGET
var _candidate_shelter: Vector2 = INVALID_TARGET
var _candidate_food_is_memory: bool = false
var _candidate_water_is_memory: bool = false
var _candidate_shelter_is_memory: bool = false
var _candidate_food_memory_id: int = 0
var _candidate_water_memory_id: int = 0
var _candidate_shelter_memory_id: int = 0
var _candidate_food_quality: float = 1.0
var _candidate_water_quality: float = 1.0
var _candidate_shelter_quality: float = 1.0
var _candidate_food_familiarity: float = 0.0
var _candidate_water_familiarity: float = 0.0
var _candidate_shelter_familiarity: float = 0.0
var _candidate_food_avoidance: float = 0.0
var _candidate_water_avoidance: float = 0.0
var _candidate_shelter_avoidance: float = 0.0
var _candidate_mate: Vector2 = INVALID_TARGET
var _candidate_mate_id: int = -1
var _profile_enabled: bool = false
var _profile_goal_evaluations: int = 0
var _profile_partner_queries: int = 0
var _profile_partner_candidate_visits: int = 0
var _ecology: InstinctProfileScript = InstinctCatalogScript.neutral()

func _init(
	p_sensor_system: SensorSystemScript,
	p_creature_buckets: Array[Array],
	p_territory_system: TerritorySystemScript = null,
	p_navigation_fields: NavigationFieldSystemScript = null
) -> void:
	_sensor_system = p_sensor_system
	_territory_system = p_territory_system
	_creature_buckets = p_creature_buckets
	_navigation_fields = p_navigation_fields
	_selector.hysteresis_bonus = _state_machine.goal_hysteresis

func set_ecology(p_profile: InstinctProfileScript) -> void:
	_ecology = p_profile if p_profile != null else InstinctCatalogScript.neutral()

func begin_step_profile(p_enabled: bool) -> void:
	_profile_enabled = p_enabled
	_profile_goal_evaluations = 0
	_profile_partner_queries = 0
	_profile_partner_candidate_visits = 0

func get_goal_evaluations() -> int:
	return _profile_goal_evaluations

func get_partner_queries() -> int:
	return _profile_partner_queries

func get_partner_candidate_visits() -> int:
	return _profile_partner_candidate_visits

func get_shared_object_ids() -> Array[int]:
	var score_entry: GoalScoredScript = _selector.get_score_entry(
		BehaviorTypesScript.GoalId.SEEK_WATER
	)
	return [
		_selector.get_instance_id(),
		_state_machine.get_instance_id(),
		_input.get_instance_id(),
		score_entry.get_instance_id(),
	]

func get_behavior_input() -> BehaviorInputScript:
	return _input

func set_navigation_fields(
	p_navigation_fields: NavigationFieldSystemScript
) -> void:
	_navigation_fields = p_navigation_fields

func get_navigation_fields() -> NavigationFieldSystemScript:
	return _navigation_fields

func record_action_success(
	p_creature: CreatureStateScript,
	p_kind: int,
	p_position: Vector2,
	p_evidence: float = 1.0
) -> bool:
	return record_successful_action(
		p_creature,
		p_kind,
		p_position,
		p_evidence
	) > 0

func record_successful_action(
	p_creature: CreatureStateScript,
	p_kind: int,
	p_position: Vector2,
	p_evidence: float = 1.0
) -> int:
	if (
		p_creature == null
		or not MemoryTypesScript.is_valid_kind(p_kind)
		or not MemoryTypesScript.is_valid_position(p_position)
	):
		return 0

	var evidence: float = clampf(
		p_evidence if is_finite(p_evidence) else 0.0,
		0.0,
		1.0
	)
	var store = p_creature.memory
	var target_record_id: int = p_creature.behavior_target_memory_id
	var target_record: MemoryRecordScript = store.get_record(target_record_id)
	if target_record == null or target_record.kind != p_kind:
		target_record_id = _find_existing_memory_at(
			p_creature,
			p_kind,
			p_position
		)
		target_record = store.get_record(target_record_id)

	if target_record != null:
		return target_record_id if store.record_success(target_record_id) else 0

	var record_id: int = store.remember(
		p_kind,
		p_position,
		null,
		MEMORY_SUCCESS_CONFIDENCE_BASE
			+ MEMORY_SUCCESS_CONFIDENCE_GAIN * evidence,
		MEMORY_SUCCESS_STRENGTH_BASE
			+ MEMORY_SUCCESS_STRENGTH_GAIN * evidence,
		MEMORY_SUCCESS_USEFULNESS_BASE
			+ MEMORY_SUCCESS_USEFULNESS_GAIN * evidence,
		1.0
	)
	if record_id <= 0 or not store.record_success(record_id):
		return 0
	return record_id

func record_action_failure(p_creature: CreatureStateScript) -> bool:
	return record_failed_action(p_creature)

func record_failed_action(p_creature: CreatureStateScript) -> bool:
	if (
		p_creature == null
		or not p_creature.behavior_target_available
	):
		return false
	var kind: int = _memory_kind_for_goal(
		p_creature.behavior_target_goal
	)
	if not MemoryTypesScript.is_valid_kind(kind):
		return false

	var store = p_creature.memory
	var record_id: int = p_creature.behavior_target_memory_id
	var record: MemoryRecordScript = store.get_record(record_id)
	if record == null or record.kind != kind:
		record_id = _find_existing_memory_at(
			p_creature,
			kind,
			p_creature.behavior_target_position
		)
		record = store.get_record(record_id)
	if record == null:
		record_id = store.remember(
			kind,
			p_creature.behavior_target_position,
			null,
			MEMORY_FAILURE_CONFIDENCE,
			MEMORY_FAILURE_STRENGTH,
			MEMORY_FAILURE_USEFULNESS,
			1.0
		)
	if record_id <= 0 or not store.record_failure(record_id):
		return false
	p_creature.behavior_target_memory_id = record_id
	return true

func complete_failed_action(p_creature: CreatureStateScript) -> bool:
	if p_creature == null or not p_creature.alive:
		return false
	record_failed_action(p_creature)
	var state: ActionStateScript = _ensure_action_state(p_creature)
	_state_machine.apply_event(
		state,
		BehaviorTypesScript.ActionEventId.ACTION_COMPLETED
	)
	_clear_target(p_creature)
	p_creature.behavior_reevaluation_remaining = 0.0
	_sync_public_state(p_creature)
	return true

func prepare_creature(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript,
	p_population_has_room: bool,
	p_delta: float
) -> void:
	if p_creature == null or p_world == null or not p_creature.alive:
		return

	var state: ActionStateScript = _ensure_action_state(p_creature)
	state.advance(maxf(p_delta, 0.0))
	p_creature.behavior_reevaluation_remaining = clampf(
		p_creature.behavior_reevaluation_remaining - maxf(p_delta, 0.0),
		0.0,
		MAX_REEVALUATION_SECONDS
	)

	var action_completed: bool = _should_complete_action(p_creature, p_world)
	if action_completed:
		_state_machine.apply_event(
			state,
			BehaviorTypesScript.ActionEventId.ACTION_COMPLETED
		)
		_clear_target(p_creature)
		p_creature.behavior_reevaluation_remaining = 0.0

	var target_lost: bool = _active_target_lost(p_creature, p_world)
	if target_lost:
		record_failed_action(p_creature)
		_clear_target(p_creature)
		p_creature.behavior_reevaluation_remaining = 0.0

	var emergency: bool = _is_emergency(p_creature)
	var should_reevaluate: bool = (
		state.goal_id == BehaviorTypesScript.GoalId.NONE
		or p_creature.behavior_reevaluation_remaining <= 0.0
		or emergency
		or target_lost
		or action_completed
	)
	if should_reevaluate:
		_reevaluate(
			p_creature,
			p_world,
			p_population_has_room,
			emergency,
			target_lost
		)

	_apply_target_transitions(p_creature, p_world)
	_sync_public_state(p_creature)
	_update_social_attention(p_creature, p_world, p_delta)

func update_after_movement(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript
) -> void:
	if p_creature == null or p_world == null or not p_creature.alive:
		return
	_apply_target_transitions(p_creature, p_world)
	_sync_public_state(p_creature)

func complete_action(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript,
	p_population_has_room: bool
) -> void:
	if p_creature == null or p_world == null or not p_creature.alive:
		return
	var state: ActionStateScript = _ensure_action_state(p_creature)
	_state_machine.apply_event(
		state,
		BehaviorTypesScript.ActionEventId.ACTION_COMPLETED
	)
	_clear_target(p_creature)
	p_creature.behavior_reevaluation_remaining = 0.0
	_reevaluate(
		p_creature,
		p_world,
		p_population_has_room,
		_is_emergency(p_creature),
		false
	)
	_sync_public_state(p_creature)

func mark_dead(p_creature: CreatureStateScript) -> void:
	if p_creature == null:
		return
	var state: ActionStateScript = _ensure_action_state(p_creature)
	_state_machine.apply_event(state, BehaviorTypesScript.ActionEventId.DEATH)
	_clear_target(p_creature)
	_sync_public_state(p_creature)

func get_movement_direction(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript
) -> Vector2:
	if p_creature == null or p_world == null or not p_creature.alive:
		return Vector2.ZERO

	var state: ActionStateScript = _ensure_action_state(p_creature)
	if p_creature.attention_remaining > 0.0:
		p_creature.navigation_trace = {
			"uses_path": false,
			"observation_available": true,
			"status": "observing",
			"reason": "nearby_creature",
			"obstacle_source": "none",
			"target": p_creature.attention_creature_id,
		}
		return Vector2.ZERO
	var neural_direction: Vector2 = Vector2(
		p_creature.neural_decision.x,
		p_creature.neural_decision.y
	)
	if neural_direction.length_squared() > 0.0001:
		neural_direction = neural_direction.normalized()
	else:
		neural_direction = Vector2.ZERO

	match state.action_id:
		BehaviorTypesScript.ActionId.EXPLORE:
			_record_direct_navigation_trace(p_creature, &"exploration")
			return neural_direction
		BehaviorTypesScript.ActionId.SEEK, \
		BehaviorTypesScript.ActionId.TRAVEL, \
		BehaviorTypesScript.ActionId.SOCIALIZE, \
		BehaviorTypesScript.ActionId.FOLLOW_PARTNER:
			return _routed_targeted_direction(
				p_creature,
				p_world,
				neural_direction
			)
		BehaviorTypesScript.ActionId.FLEE:
			var danger_direction: Vector2 = _danger_repulsion_direction(
				p_creature
			)
			if danger_direction.length_squared() > 0.0001:
				_record_direct_navigation_trace(p_creature, &"danger_avoidance")
				return _blend_with_neural(
					danger_direction,
					neural_direction
				)
			var center: Vector2 = Vector2(
				float(p_world.width) * 0.5,
				float(p_world.height) * 0.5
			)
			_record_direct_navigation_trace(p_creature, &"world_center")
			return _blend_with_neural(
				(center - p_creature.position),
				neural_direction
			)
		_:
			return Vector2.ZERO

func note_movement_result(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript,
	p_distance_moved: float,
	p_blocked_reason: StringName,
	p_delta: float
) -> void:
	if p_creature == null or p_world == null or not p_creature.alive:
		return

	var state_action: BehaviorTypesScript.ActionId = p_creature.current_action
	if state_action not in [
		BehaviorTypesScript.ActionId.EXPLORE,
		BehaviorTypesScript.ActionId.SEEK,
		BehaviorTypesScript.ActionId.TRAVEL,
		BehaviorTypesScript.ActionId.FLEE,
		BehaviorTypesScript.ActionId.SOCIALIZE,
		BehaviorTypesScript.ActionId.FOLLOW_PARTNER,
	]:
		p_creature.navigation_stuck_seconds = 0.0
		return

	var movement_threshold: float = 0.002
	if (
		p_blocked_reason == &"none"
		and p_distance_moved > movement_threshold
	):
		p_creature.navigation_stuck_seconds = 0.0
		return

	p_creature.navigation_stuck_seconds += maxf(p_delta, 0.0)
	var trace: Dictionary = p_creature.navigation_trace.duplicate(true)
	trace["status"] = "blocked"
	trace["reason"] = String(p_blocked_reason)
	trace["obstacle_source"] = String(p_blocked_reason)
	p_creature.navigation_trace = trace

	if (
		p_creature.navigation_stuck_seconds
		< NAVIGATION_STUCK_REPATH_SECONDS
	):
		return
	p_creature.navigation_stuck_seconds = 0.0
	p_creature.navigation_repath_count += 1
	p_creature.behavior_reevaluation_remaining = 0.0

func build_decision_trace(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript,
	p_population_has_room: bool
) -> Dictionary:
	if p_creature == null or p_world == null:
		return {}

	_fill_input(p_creature, p_world, p_population_has_room)
	var scores: Array[GoalScoredScript] = (
		UtilityGoalSelectorScript.create_score_buffer()
	)
	_selector.score_goals_into(_input, scores)
	var score_rows: Array[Dictionary] = []
	for entry: GoalScoredScript in scores:
		if entry.raw_score <= 0.0:
			continue
		score_rows.append({
			"goal": String(
				BehaviorTypesScript.goal_name(entry.goal_id)
			),
			"score": entry.raw_score,
			"effective_score": (
				entry.raw_score + _selector.hysteresis_bonus
				if entry.goal_id == int(p_creature.current_goal)
				else entry.raw_score
			),
			"reason": String(
				BehaviorTypesScript.score_reason_name(entry.reason_id)
			),
			"selected": entry.goal_id == int(p_creature.current_goal),
		})
	score_rows.sort_custom(_trace_score_before)
	if score_rows.size() > 3:
		score_rows.resize(3)

	var state: ActionStateScript = _ensure_action_state(p_creature)
	var trace: Dictionary = {
		"decision": {
			"goal": String(
				BehaviorTypesScript.goal_name(state.goal_id)
			),
			"action": String(
				BehaviorTypesScript.action_name(state.action_id)
			),
			"selected_score": state.goal_score,
			"selection_reason": String(
				BehaviorTypesScript.selection_reason_name(
					state.last_selection_reason_id
				)
			),
			"top_scores": score_rows,
			"hysteresis": {
				"active": (
					state.last_selection_reason_id
					== BehaviorTypesScript.SelectionReasonId.HYSTERESIS
				),
				"bonus": _selector.hysteresis_bonus,
			},
			"commitment": {
				"goal_remaining": state.goal_commit_remaining,
				"action_remaining": state.action_commit_remaining,
			},
			"path": p_creature.navigation_trace.duplicate(true),
		},
		"evolution": {
			"swim_capacity": p_creature.genome.get_swimming_capacity(),
			"personality_status": "fixed MVP constants; not inherited yet",
			"personality_traits": [
				{"id": "curiosity", "label": "Curiosity", "value": _input.curiosity},
				{"id": "sociality", "label": "Sociality", "value": _input.sociality},
				{"id": "playfulness", "label": "Playfulness", "value": _input.playfulness},
			],
		},
	}
	var territory_state = (
		_territory_system.get_owner_state(p_creature.id)
		if _territory_system != null
		else null
	)
	if territory_state != null and territory_state.has_claim:
		trace["territory"] = {
			"status": "observed",
			"anchor": territory_state.anchor,
			"radius": territory_state.radius,
			"confidence": territory_state.confidence,
			"claim_strength": territory_state.claim_strength,
			"familiarity": territory_state.familiarity,
		}
	return trace

func is_resting_now(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript
) -> bool:
	if p_creature == null or p_world == null:
		return false
	var state: ActionStateScript = _ensure_action_state(p_creature)
	return (
		state.action_id == BehaviorTypesScript.ActionId.REST
		and _is_suitable_rest_position(p_world, p_creature.position)
	)

func is_parent_reproduction_ready(p_creature: CreatureStateScript) -> bool:
	# Mirrors try_reproduce's exact parent gates, including cooldown and tiredness.
	return (
		p_creature != null
		and p_creature.reproduction_cooldown <= 0.0
		and p_creature.age >= REPRODUCTION_MIN_AGE
		and p_creature.energy >= REPRODUCTION_MIN_ENERGY
		and p_creature.thirst < REPRODUCTION_MAX_THIRST
		and p_creature.hunger < REPRODUCTION_MAX_HUNGER
		and p_creature.tiredness < REPRODUCTION_MAX_TIREDNESS
	)

func is_partner_reproduction_eligible(p_creature: CreatureStateScript) -> bool:
	# Mirrors _find_partner_for_reproduction for both mating and selection.
	return (
		p_creature != null
		and p_creature.alive
		and p_creature.reproduction_cooldown <= 0.0
		and p_creature.age >= REPRODUCTION_MIN_AGE
		and p_creature.energy >= REPRODUCTION_MIN_ENERGY
		and p_creature.thirst < REPRODUCTION_MAX_THIRST
		and p_creature.hunger < REPRODUCTION_MAX_HUNGER
		and p_creature.tiredness < REPRODUCTION_MAX_TIREDNESS
	)

func _reevaluate(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript,
	p_population_has_room: bool,
	p_emergency: bool,
	p_target_lost: bool
) -> void:
	_fill_input(p_creature, p_world, p_population_has_room)
	var state: ActionStateScript = _ensure_action_state(p_creature)
	var selected_goal: BehaviorTypesScript.GoalId = _selector.select_goal(
		_input,
		state.goal_id,
		state.goal_commit_remaining
	)
	var selected_entry: GoalScoredScript = _selector.get_score_entry(selected_goal)
	var selected_score: float = (
		selected_entry.raw_score
		if selected_entry != null
		else 0.0
	)
	state.last_selection_reason_id = _selector.get_last_selection_reason_id()

	if p_target_lost:
		_state_machine.update(
			state,
			selected_goal,
			selected_score,
			0.0,
			BehaviorTypesScript.ActionEventId.TARGET_LOST,
			p_emergency
		)
	else:
		_state_machine.apply_goal(
			state,
			selected_goal,
			selected_score,
			0.0,
			p_emergency
		)

	_resolve_target_for_current_goal(p_creature, p_world)
	_schedule_reevaluation(p_creature)
	if _profile_enabled:
		_profile_goal_evaluations += 1

func _fill_input(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript,
	p_population_has_room: bool
) -> void:
	_input.reset()
	_query_resource_targets(p_creature, p_world)
	_candidate_mate = INVALID_TARGET
	_candidate_mate_id = -1
	var parent_ready: bool = (
		p_population_has_room
		and is_parent_reproduction_ready(p_creature)
	)
	if parent_ready:
		_find_nearest_eligible_partner(p_creature, p_world)

	_input.threat = clampf(
		p_creature.memory.get_avoidance_score(p_creature.position),
		0.0,
		1.0
	)
	_input.health = clampf(p_creature.health, 0.0, 1.0)
	_input.energy = clampf(p_creature.energy / 100.0, 0.0, 1.0)
	# A well-fed juvenile can still lack energy. Food must be found and consumed.
	_input.hunger = clampf(maxf(p_creature.hunger / 100.0, _reserve_deficit(p_creature)), 0.0, 1.0)
	_input.thirst = clampf(p_creature.thirst / 100.0, 0.0, 1.0)
	_input.tiredness = clampf(p_creature.tiredness / 100.0, 0.0, 1.0)
	_input.mood = clampf(p_creature.mood, 0.0, 1.0)
	_input.temperature_stress = _temperature_stress(p_creature.body_temperature)
	_input.shelter = clampf(p_creature.shelter, 0.0, 1.0)
	# Phase 1 has no dedicated personality genotype yet. These are neutral,
	# deterministic drive constants; neural x/y remains movement modulation.
	_input.curiosity = _biome_curiosity(p_creature)
	_input.sociality = 0.80
	_input.playfulness = 0.20
	_input.rest_weight = 0.75 + 0.55 * clampf(p_creature.shelter, 0.0, 1.0)
	_input.food_target_available = _candidate_food != INVALID_TARGET
	_input.water_target_available = _candidate_water != INVALID_TARGET
	_input.shelter_target_available = _candidate_shelter != INVALID_TARGET
	_input.food_target_quality = clampf(_candidate_food_quality, 0.0, 1.0)
	_input.water_target_quality = clampf(_candidate_water_quality, 0.0, 1.0)
	_input.shelter_target_quality = clampf(_candidate_shelter_quality, 0.0, 1.0)
	_input.food_target_familiarity = clampf(_candidate_food_familiarity, 0.0, 1.0)
	_input.water_target_familiarity = clampf(_candidate_water_familiarity, 0.0, 1.0)
	_input.shelter_target_familiarity = clampf(_candidate_shelter_familiarity, 0.0, 1.0)
	_input.food_target_avoidance = clampf(_candidate_food_avoidance, 0.0, 1.0)
	_input.water_target_avoidance = clampf(_candidate_water_avoidance, 0.0, 1.0)
	_input.shelter_target_avoidance = clampf(_candidate_shelter_avoidance, 0.0, 1.0)
	_input.food_target_is_memory = _candidate_food_is_memory
	_input.water_target_is_memory = _candidate_water_is_memory
	_input.shelter_target_is_memory = _candidate_shelter_is_memory
	_input.food_target_memory_id = _candidate_food_memory_id
	_input.water_target_memory_id = _candidate_water_memory_id
	_input.shelter_target_memory_id = _candidate_shelter_memory_id
	_input.food_target_source = (
		TARGET_SOURCE_MEMORY if _candidate_food_is_memory else
		TARGET_SOURCE_DIRECT if _candidate_food != INVALID_TARGET else
		TARGET_SOURCE_NONE
	)
	_input.water_target_source = (
		TARGET_SOURCE_MEMORY if _candidate_water_is_memory else
		TARGET_SOURCE_DIRECT if _candidate_water != INVALID_TARGET else
		TARGET_SOURCE_NONE
	)
	_input.shelter_target_source = (
		TARGET_SOURCE_MEMORY if _candidate_shelter_is_memory else
		TARGET_SOURCE_DIRECT if _candidate_shelter != INVALID_TARGET else
		TARGET_SOURCE_NONE
	)
	_input.familiar_target_influence = maxf(
		_candidate_food_familiarity,
		maxf(_candidate_water_familiarity, _candidate_shelter_familiarity)
	)
	if _territory_system != null:
		_input.home_safety = clampf(
			maxf(
				_territory_system.get_familiarity_at(
					p_creature.id,
					p_creature.position
				),
				_territory_system.influence_at_position(
					p_creature.position,
					p_creature.id
				)
			),
			0.0,
			1.0
		)
		_input.territory_safety = _input.home_safety
	_input.rest_available = _is_suitable_rest_position(
		p_world,
		p_creature.position
	)
	_input.mate_available = _candidate_mate != INVALID_TARGET
	_input.reproduction_ready = parent_ready
	InstinctModifiersScript.apply_to_input(_input, _ecology)

func _query_resource_targets(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript
) -> void:
	_candidate_food = INVALID_TARGET
	_candidate_water = INVALID_TARGET
	_candidate_shelter = INVALID_TARGET
	_candidate_food_is_memory = false
	_candidate_water_is_memory = false
	_candidate_shelter_is_memory = false
	_candidate_food_memory_id = 0
	_candidate_water_memory_id = 0
	_candidate_shelter_memory_id = 0
	_candidate_food_quality = 0.0
	_candidate_water_quality = 0.0
	_candidate_shelter_quality = 0.0
	_candidate_food_familiarity = 0.0
	_candidate_water_familiarity = 0.0
	_candidate_shelter_familiarity = 0.0
	_candidate_food_avoidance = 0.0
	_candidate_water_avoidance = 0.0
	_candidate_shelter_avoidance = 0.0

	if _sensor_system != null:
		_candidate_food = _sensor_system.find_nearest_food(
			p_creature.position,
			FOOD_QUERY_RADIUS * _ecology.perception_range
		)
		_candidate_water = _sensor_system.find_nearest_fresh_water(
			p_creature.position,
			WATER_QUERY_RADIUS * _ecology.perception_range
		)
		_candidate_shelter = _sensor_system.find_nearest_shelter(
			p_creature.position,
			SHELTER_QUERY_RADIUS * _ecology.perception_range
		)
	if _water_is_available(p_world, p_creature.position):
		_candidate_water = p_creature.position
	if _food_is_available(p_world, p_creature.position):
		_candidate_food = p_creature.position
	if _shelter_is_available(p_world, p_creature.position):
		_candidate_shelter = p_creature.position
	if not _food_is_available(p_world, _candidate_food):
		_candidate_food = INVALID_TARGET
	if not _water_is_available(p_world, _candidate_water):
		_candidate_water = INVALID_TARGET
	if not _shelter_is_available(p_world, _candidate_shelter):
		_candidate_shelter = INVALID_TARGET

	if _candidate_food == INVALID_TARGET:
		var food_record: MemoryRecordScript = _query_memory_candidate(
			p_creature,
			p_world,
			MemoryTypesScript.MemoryKind.FOOD,
			FOOD_QUERY_RADIUS * _ecology.memory_reach
		)
		if food_record != null:
			_candidate_food = food_record.position
			_candidate_food_is_memory = true
			_candidate_food_memory_id = food_record.record_id
			_candidate_food_quality = _memory_quality(food_record)
	elif _world_contains_position(p_world, _candidate_food):
		_candidate_food_quality = 1.0

	if _candidate_water == INVALID_TARGET:
		var water_record: MemoryRecordScript = _query_memory_candidate(
			p_creature,
			p_world,
			MemoryTypesScript.MemoryKind.WATER,
			WATER_QUERY_RADIUS * _ecology.memory_reach
		)
		if water_record != null:
			_candidate_water = water_record.position
			_candidate_water_is_memory = true
			_candidate_water_memory_id = water_record.record_id
			_candidate_water_quality = _memory_quality(water_record)
	elif _world_contains_position(p_world, _candidate_water):
		_candidate_water_quality = 1.0

	if _candidate_shelter == INVALID_TARGET:
		var shelter_record: MemoryRecordScript = _query_memory_candidate(
			p_creature,
			p_world,
			MemoryTypesScript.MemoryKind.SHELTER,
			SHELTER_QUERY_RADIUS * _ecology.memory_reach
		)
		if shelter_record != null:
			_candidate_shelter = shelter_record.position
			_candidate_shelter_is_memory = true
			_candidate_shelter_memory_id = shelter_record.record_id
			_candidate_shelter_quality = _memory_quality(shelter_record)
	elif _world_contains_position(p_world, _candidate_shelter):
		_candidate_shelter_quality = 1.0
	_candidate_water = _resolve_water_target(
		p_world,
		_candidate_water
	)

	if _candidate_food != INVALID_TARGET:
		_candidate_food_familiarity = _target_familiarity(
			p_creature,
			_candidate_food
		)
		_candidate_food_avoidance = p_creature.memory.get_avoidance_score(
			_candidate_food
		)
	if _candidate_water != INVALID_TARGET:
		_candidate_water_familiarity = _target_familiarity(
			p_creature,
			_candidate_water
		)
		_candidate_water_avoidance = p_creature.memory.get_avoidance_score(
			_candidate_water
		)
	if _candidate_shelter != INVALID_TARGET:
		_candidate_shelter_familiarity = _target_familiarity(
			p_creature,
			_candidate_shelter
		)
		_candidate_shelter_avoidance = p_creature.memory.get_avoidance_score(
			_candidate_shelter
		)

func _resolve_target_for_current_goal(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript
) -> void:
	var state: ActionStateScript = _ensure_action_state(p_creature)
	_clear_target(p_creature)
	match state.goal_id:
		BehaviorTypesScript.GoalId.SEEK_FOOD:
			if (
				_candidate_food != INVALID_TARGET
				and (
					_candidate_food_is_memory
					or _food_is_available(p_world, _candidate_food)
				)
			):
				_set_target(
					p_creature,
					state.goal_id,
					_candidate_food,
					-1,
					_candidate_food_is_memory,
					_candidate_food_memory_id,
					TARGET_SOURCE_MEMORY
						if _candidate_food_is_memory
						else TARGET_SOURCE_DIRECT
				)
		BehaviorTypesScript.GoalId.SEEK_WATER:
			if (
				_candidate_water != INVALID_TARGET
				and (
					_candidate_water_is_memory
					or _water_is_available(p_world, _candidate_water)
				)
			):
				_set_target(
					p_creature,
					state.goal_id,
					_candidate_water,
					-1,
					_candidate_water_is_memory,
					_candidate_water_memory_id,
					TARGET_SOURCE_MEMORY
						if _candidate_water_is_memory
						else TARGET_SOURCE_DIRECT
				)
		BehaviorTypesScript.GoalId.SEEK_SHELTER:
			if (
				_candidate_shelter != INVALID_TARGET
				and (
					_candidate_shelter_is_memory
					or _shelter_is_available(p_world, _candidate_shelter)
				)
			):
				_set_target(
					p_creature,
					state.goal_id,
					_candidate_shelter,
					-1,
					_candidate_shelter_is_memory,
					_candidate_shelter_memory_id,
					TARGET_SOURCE_MEMORY
						if _candidate_shelter_is_memory
						else TARGET_SOURCE_DIRECT
				)
		BehaviorTypesScript.GoalId.REGULATE_TEMPERATURE:
			# Phase 1 reuses the forest cache as the thermal target. If no
			# shelter is in range, the current safe cell becomes a hide target.
			if (
				_candidate_shelter != INVALID_TARGET
				and (
					_candidate_shelter_is_memory
					or _shelter_is_available(p_world, _candidate_shelter)
				)
			):
				_set_target(
					p_creature,
					state.goal_id,
					_candidate_shelter,
					-1,
					_candidate_shelter_is_memory,
					_candidate_shelter_memory_id,
					TARGET_SOURCE_MEMORY
						if _candidate_shelter_is_memory
						else TARGET_SOURCE_DIRECT
				)
			else:
				_set_target(
					p_creature,
					state.goal_id,
					p_creature.position,
					-1
				)
		BehaviorTypesScript.GoalId.SEEK_MATE, BehaviorTypesScript.GoalId.REPRODUCE:
			if _candidate_mate != INVALID_TARGET:
				_set_target(
					p_creature,
					state.goal_id,
					_candidate_mate,
					_candidate_mate_id,
					false,
					0,
					TARGET_SOURCE_DIRECT
				)

func _apply_target_transitions(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript
) -> void:
	if not p_creature.behavior_target_available:
		return
	var state: ActionStateScript = _ensure_action_state(p_creature)
	if _action_accepts_target_found(state.action_id):
		_state_machine.apply_event(
			state,
			BehaviorTypesScript.ActionEventId.TARGET_FOUND
		)
		state = _ensure_action_state(p_creature)

	if (
		_action_tracks_target(state.action_id)
		and _target_reached(p_creature, p_world)
	):
		_state_machine.apply_event(
			state,
			BehaviorTypesScript.ActionEventId.TARGET_REACHED
		)

func _active_target_lost(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript
) -> bool:
	var state: ActionStateScript = _ensure_action_state(p_creature)
	if not _goal_requires_target(state.goal_id):
		return false
	if not p_creature.behavior_target_available:
		return true

	if p_creature.behavior_target_is_memory:
		var memory_record: MemoryRecordScript = p_creature.memory.get_record(
			p_creature.behavior_target_memory_id
		)
		if memory_record == null:
			return true

		if not _target_reached(p_creature, p_world):
			return false
		match state.goal_id:
			BehaviorTypesScript.GoalId.SEEK_FOOD:
				return not _food_is_available(
					p_world,
					p_creature.behavior_target_position
				)
			BehaviorTypesScript.GoalId.SEEK_WATER:
				return not _water_is_available(
					p_world,
					p_creature.behavior_target_position
				)
			BehaviorTypesScript.GoalId.SEEK_SHELTER, \
			BehaviorTypesScript.GoalId.REGULATE_TEMPERATURE:
				return not _shelter_is_available(
					p_world,
					p_creature.behavior_target_position
				)
		return false

	match state.goal_id:
		BehaviorTypesScript.GoalId.SEEK_FOOD:
			return not _food_is_available(p_world, p_creature.behavior_target_position)
		BehaviorTypesScript.GoalId.SEEK_WATER:
			return not _water_is_available(p_world, p_creature.behavior_target_position)
		BehaviorTypesScript.GoalId.SEEK_SHELTER:
			return not _shelter_is_available(p_world, p_creature.behavior_target_position)
		BehaviorTypesScript.GoalId.REGULATE_TEMPERATURE:
			return false
		BehaviorTypesScript.GoalId.SEEK_MATE, BehaviorTypesScript.GoalId.REPRODUCE:
			return not _refresh_partner_target(p_creature, p_world)
	return true

func _refresh_partner_target(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript
) -> bool:
	var partner: CreatureStateScript = _find_partner_by_id(
		p_creature.behavior_target_creature_id,
		p_creature.behavior_target_position,
		p_world
	)
	if partner == null:
		return false
	p_creature.behavior_target_position = partner.position
	return true

func _target_reached(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript
) -> bool:
	var state: ActionStateScript = _ensure_action_state(p_creature)
	var reach_distance: float = TARGET_REACHED_DISTANCE
	if (
		state.goal_id == BehaviorTypesScript.GoalId.SEEK_MATE
		or state.goal_id == BehaviorTypesScript.GoalId.REPRODUCE
	):
		reach_distance = MATE_REACHED_DISTANCE
		if not _refresh_partner_target(p_creature, p_world):
			return false
	return (
		p_creature.position.distance_squared_to(
			p_creature.behavior_target_position
		) <= reach_distance * reach_distance
	)

func _reserve_deficit(member: CreatureStateScript) -> float:
	var deficit: float = maxf(0.0, 1.0 - member.energy / member.get_energy_capacity())
	return 2.8 * deficit * deficit

func _should_complete_action(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript
) -> bool:
	var state: ActionStateScript = _ensure_action_state(p_creature)
	match state.action_id:
		BehaviorTypesScript.ActionId.CONSUME:
			if state.goal_id == BehaviorTypesScript.GoalId.SEEK_WATER:
				return p_creature.thirst < WATER_SATISFIED_THRESHOLD
			if state.goal_id == BehaviorTypesScript.GoalId.SEEK_FOOD:
				return p_creature.hunger < FOOD_SATISFIED_THRESHOLD and _reserve_deficit(p_creature) < 0.08
		BehaviorTypesScript.ActionId.REST:
			return (
				p_creature.tiredness < REST_SATISFIED_THRESHOLD
				or not _is_suitable_rest_position(p_world, p_creature.position)
			)
		BehaviorTypesScript.ActionId.HIDE:
			return _temperature_stress(p_creature.body_temperature) < 0.10
	return false

func _targeted_direction(
	p_creature: CreatureStateScript,
	p_neural_direction: Vector2
) -> Vector2:
	if not p_creature.behavior_target_available:
		return Vector2.ZERO
	return _blend_with_neural(
		p_creature.behavior_target_position - p_creature.position,
		p_neural_direction
	)

func _routed_targeted_direction(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript,
	p_neural_direction: Vector2
) -> Vector2:
	if not p_creature.behavior_target_available:
		_record_direct_navigation_trace(p_creature, &"no_target")
		return Vector2.ZERO

	var destination_kind: int = _navigation_destination_kind(
		p_creature.current_goal
	)
	if destination_kind < 0 or _navigation_fields == null:
		_record_direct_navigation_trace(p_creature, &"direct_target")
		return _targeted_direction(p_creature, p_neural_direction)

	var from_cell: Vector2i = Vector2i(
		floori(p_creature.position.x),
		floori(p_creature.position.y)
	)
	var swimming: float = p_creature.genome.get_swimming_capacity()
	var result: Dictionary = (
		_navigation_fields.query_food_step(from_cell, swimming)
		if destination_kind == NavigationFieldSystemScript.DestinationKind.FOOD
		else _navigation_fields.query_next_step(destination_kind, from_cell, swimming)
	)
	var blocked: bool = bool(result.get("blocked", true))
	var at_destination: bool = bool(
		result.get("at_destination", false)
	)
	p_creature.navigation_trace = {
		"uses_path": true,
		"observation_available": true,
		"status": (
			"blocked"
			if blocked
			else "at_destination"
			if at_destination
			else "routed"
		),
		"reason": String(result.get("blocked_reason", &"none")),
		"obstacle_source": String(
			result.get("blocked_reason", &"none")
		),
		"next_cell": result.get("next_cell", NavigationFieldSystemScript.INVALID_CELL),
		"next_direction": result.get(
			"next_direction_float",
			Vector2.ZERO
		),
		"distance": result.get("distance", INF),
		"target": p_creature.behavior_target_position,
		"destination_kind": String(
			_navigation_fields.destination_kind_name(destination_kind)
		),
	}
	if blocked:
		p_creature.behavior_reevaluation_remaining = minf(
			p_creature.behavior_reevaluation_remaining,
			NAVIGATION_STUCK_REPATH_SECONDS
		)
		return Vector2.ZERO
	if at_destination:
		var position_is_usable: bool = _resource_goal_available_at_position(
			p_world,
			p_creature,
			p_creature.position
		)
		if position_is_usable:
			_set_target(
				p_creature,
				p_creature.current_goal,
				p_creature.position,
				-1,
				false,
				0,
				TARGET_SOURCE_DIRECT
			)
			return Vector2.ZERO
		p_creature.behavior_reevaluation_remaining = 0.0
		p_creature.navigation_trace["status"] = "stale"
		p_creature.navigation_trace["reason"] = "destination_no_longer_available"
		p_creature.navigation_trace["obstacle_source"] = "resource_changed"
		return Vector2.ZERO

	var waypoint: Vector2i = (
		result.get(
			"next_cell",
			NavigationFieldSystemScript.INVALID_CELL
		) as Vector2i
	)
	if waypoint == NavigationFieldSystemScript.INVALID_CELL:
		return Vector2.ZERO
	var waypoint_center: Vector2 = Vector2(
		float(waypoint.x) + 0.5,
		float(waypoint.y) + 0.5
	)
	return _blend_with_neural(
		waypoint_center - p_creature.position,
		p_neural_direction
	)

func _navigation_destination_kind(
	p_goal_id: BehaviorTypesScript.GoalId
) -> int:
	match p_goal_id:
		BehaviorTypesScript.GoalId.SEEK_WATER:
			return NavigationFieldSystemScript.WATER
		BehaviorTypesScript.GoalId.SEEK_FOOD:
			return NavigationFieldSystemScript.FOOD
		BehaviorTypesScript.GoalId.SEEK_SHELTER, \
		BehaviorTypesScript.GoalId.REGULATE_TEMPERATURE:
			return NavigationFieldSystemScript.SHELTER
		_:
			return -1

func _resource_goal_available_at_position(
	p_world: WorldGridScript,
	p_creature: CreatureStateScript,
	p_position: Vector2
) -> bool:
	match p_creature.current_goal:
		BehaviorTypesScript.GoalId.SEEK_WATER:
			return _water_is_available(p_world, p_position)
		BehaviorTypesScript.GoalId.SEEK_FOOD:
			return _food_is_available(p_world, p_position)
		BehaviorTypesScript.GoalId.SEEK_SHELTER, \
		BehaviorTypesScript.GoalId.REGULATE_TEMPERATURE:
			return _shelter_is_available(p_world, p_position)
		_:
			return false

func _record_direct_navigation_trace(
	p_creature: CreatureStateScript,
	p_source: StringName
) -> void:
	if (
		str(p_creature.navigation_trace.get("status", "")) == "direct"
		and str(p_creature.navigation_trace.get("reason", "")) == str(p_source)
	):
		return
	p_creature.navigation_trace = {
		"uses_path": false,
		"observation_available": true,
		"status": "direct",
		"reason": String(p_source),
		"obstacle_source": "none",
		"target": (
			p_creature.behavior_target_position
			if p_creature.behavior_target_available
			else null
		),
	}

func _blend_with_neural(
	p_target_direction: Vector2,
	p_neural_direction: Vector2
) -> Vector2:
	if p_target_direction.length_squared() <= 0.0001:
		return Vector2.ZERO
	var target_direction: Vector2 = p_target_direction.normalized()
	var blended: Vector2 = (
		target_direction
		+ p_neural_direction * TARGET_NEURAL_MODULATION
	)
	return blended.normalized() if blended.length_squared() > 0.0001 else target_direction

func _find_nearest_eligible_partner(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript
) -> void:
	if _profile_enabled:
		_profile_partner_queries += 1
	var nearest_distance_squared: float = INF
	var bucket_columns: int = maxi(
		ceili(float(p_world.width) / CREATURE_BUCKET_SIZE),
		1
	)
	var bucket_rows: int = maxi(
		ceili(float(p_world.height) / CREATURE_BUCKET_SIZE),
		1
	)
	var bucket_x: int = clampi(
		floori(p_creature.position.x / CREATURE_BUCKET_SIZE),
		0,
		bucket_columns - 1
	)
	var bucket_y: int = clampi(
		floori(p_creature.position.y / CREATURE_BUCKET_SIZE),
		0,
		bucket_rows - 1
	)
	var bucket_radius: int = maxi(ceili(MATE_QUERY_RADIUS / CREATURE_BUCKET_SIZE), 1)
	var min_x: int = maxi(bucket_x - bucket_radius, 0)
	var max_x: int = mini(bucket_x + bucket_radius, bucket_columns - 1)
	var min_y: int = maxi(bucket_y - bucket_radius, 0)
	var max_y: int = mini(bucket_y + bucket_radius, bucket_rows - 1)
	if _creature_buckets.size() != bucket_columns * bucket_rows:
		return

	for neighbor_y in range(min_y, max_y + 1):
		for neighbor_x in range(min_x, max_x + 1):
			var bucket: Array = _creature_buckets[neighbor_y * bucket_columns + neighbor_x]
			for partner_variant in bucket:
				if _profile_enabled:
					_profile_partner_candidate_visits += 1
				var partner: CreatureStateScript = partner_variant as CreatureStateScript
				if (
					partner == p_creature
					or not is_partner_reproduction_eligible(partner)
					or partner.genome.sex == p_creature.genome.sex
				):
					continue
				var distance_squared: float = p_creature.position.distance_squared_to(
					partner.position
				)
				if distance_squared > MATE_QUERY_RADIUS * MATE_QUERY_RADIUS:
					continue
				var cost: float = distance_squared * (1.0 if partner.branch_id == p_creature.branch_id else 4.0)
				if cost < nearest_distance_squared:
					nearest_distance_squared = cost
					_candidate_mate = partner.position
					_candidate_mate_id = partner.id

func _find_partner_by_id(
	p_partner_id: int,
	p_last_position: Vector2,
	p_world: WorldGridScript
) -> CreatureStateScript:
	if p_partner_id < 0:
		return null
	var bucket_columns: int = maxi(
		ceili(float(p_world.width) / CREATURE_BUCKET_SIZE),
		1
	)
	var bucket_rows: int = maxi(
		ceili(float(p_world.height) / CREATURE_BUCKET_SIZE),
		1
	)
	var bucket_x: int = clampi(
		floori(p_last_position.x / CREATURE_BUCKET_SIZE),
		0,
		bucket_columns - 1
	)
	var bucket_y: int = clampi(
		floori(p_last_position.y / CREATURE_BUCKET_SIZE),
		0,
		bucket_rows - 1
	)
	if _creature_buckets.size() != bucket_columns * bucket_rows:
		return null

	for neighbor_y in range(maxi(bucket_y - 1, 0), mini(bucket_y + 1, bucket_rows - 1) + 1):
		for neighbor_x in range(maxi(bucket_x - 1, 0), mini(bucket_x + 1, bucket_columns - 1) + 1):
			var bucket: Array = _creature_buckets[neighbor_y * bucket_columns + neighbor_x]
			for partner_variant in bucket:
				if _profile_enabled:
					_profile_partner_candidate_visits += 1
				var partner: CreatureStateScript = partner_variant as CreatureStateScript
				if (
					partner != null
					and partner.id == p_partner_id
					and is_partner_reproduction_eligible(partner)
				):
					return partner
	return null

func _is_emergency(p_creature: CreatureStateScript) -> bool:
	return (
		p_creature.thirst / 100.0 >= CRITICAL_NEED
		or p_creature.hunger / 100.0 >= CRITICAL_NEED
		or p_creature.tiredness / 100.0 >= CRITICAL_NEED
		or _temperature_stress(p_creature.body_temperature) >= CRITICAL_NEED
		or (1.0 - clampf(p_creature.health, 0.0, 1.0)) >= CRITICAL_NEED
	)

func _temperature_stress(p_temperature: float) -> float:
	return clampf(_ecology.thermal_stress(p_temperature), 0.0, 1.0)

func _query_memory_candidate(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript,
	p_kind: int,
	p_max_distance: float
) -> MemoryRecordScript:
	if p_creature == null or p_world == null:
		return null
	var record: MemoryRecordScript = p_creature.memory.query_best(
		p_kind,
		p_creature.position,
		p_max_distance
	)
	if (
		record != null
		and _world_contains_position(p_world, record.position)
		and (record.failures == 0 or record.failures < record.successes)
	):
		return record

	var fallback: MemoryRecordScript = null
	var fallback_score: float = -1.0
	for slot in range(p_creature.memory.get_capacity()):
		var candidate: MemoryRecordScript = (
			p_creature.memory.get_record_in_slot(slot)
		)
		if (
			candidate == null
			or not candidate.is_active
			or candidate.kind != p_kind
			or (
				candidate.failures > 0
				and candidate.failures >= candidate.successes
			)
			or not _world_contains_position(p_world, candidate.position)
		):
			continue
		var distance: float = p_creature.position.distance_to(
			candidate.position
		)
		if distance > p_max_distance:
			continue
		var proximity: float = 1.0 - clampf(
			distance / maxf(p_max_distance, 0.000001),
			0.0,
			1.0
		)
		var candidate_score: float = (
			_memory_quality(candidate) * 0.85
			+ proximity * 0.15
		)
		if (
			candidate_score > fallback_score + 0.000001
			or (
				absf(candidate_score - fallback_score) <= 0.000001
				and (
					fallback == null
					or candidate.record_id < fallback.record_id
				)
			)
		):
			fallback = candidate
			fallback_score = candidate_score
	return fallback

func _find_existing_memory_at(
	p_creature: CreatureStateScript,
	p_kind: int,
	p_position: Vector2
) -> int:
	if (
		p_creature == null
		or not MemoryTypesScript.is_valid_position(p_position)
	):
		return 0
	var record: MemoryRecordScript = p_creature.memory.query_best(
		p_kind,
		p_position,
		MEMORY_POSITION_TOLERANCE
	)
	if (
		record == null
		or record.position.distance_squared_to(p_position)
		> MEMORY_POSITION_TOLERANCE * MEMORY_POSITION_TOLERANCE
	):
		return 0
	return record.record_id

func _memory_quality(p_record: MemoryRecordScript) -> float:
	if p_record == null:
		return 0.0
	return clampf(
		p_record.confidence * 0.35
		+ p_record.usefulness * 0.35
		+ p_record.strength * 0.20
		+ p_record.safety * 0.10,
		0.0,
		1.0
	)

func _danger_repulsion_direction(
	p_creature: CreatureStateScript
) -> Vector2:
	if p_creature == null:
		return Vector2.ZERO
	var repulsion: Vector2 = Vector2.ZERO
	var total_weight: float = 0.0
	for slot in range(p_creature.memory.get_capacity()):
		var record: MemoryRecordScript = (
			p_creature.memory.get_record_in_slot(slot)
		)
		if (
			record == null
			or not record.is_active
			or not MemoryTypesScript.is_hazard_kind(record.kind)
		):
			continue
		var delta: Vector2 = p_creature.position - record.position
		var distance: float = delta.length()
		if distance > DANGER_AVOIDANCE_RADIUS:
			continue
		var proximity: float = (
			1.0
			if distance <= 0.000001
			else 1.0 - clampf(distance / DANGER_AVOIDANCE_RADIUS, 0.0, 1.0)
		)
		var weight: float = (
			(record.confidence * 0.55
			+ record.strength * 0.25
			+ (1.0 - record.safety) * 0.20)
			* proximity
		)
		if weight <= 0.000001:
			continue
		var away: Vector2
		if distance > 0.000001:
			away = delta / distance
		else:
			var angle_slot: int = absi(
				p_creature.id * 31 + record.record_id * 17
			) % 360
			away = Vector2.from_angle(
				float(angle_slot) * PI / 180.0
			)
		repulsion += away * weight
		total_weight += weight
	return (
		repulsion / total_weight
		if total_weight > 0.000001 and repulsion.length_squared() > 0.000001
		else Vector2.ZERO
	)

func _target_familiarity(
	p_creature: CreatureStateScript,
	p_position: Vector2
) -> float:
	if _territory_system == null or p_creature == null:
		return 0.0
	return clampf(
		_territory_system.get_familiarity_at(
			p_creature.id,
			p_position
		),
		0.0,
		1.0
	)

func _memory_kind_for_goal(p_goal_id: int) -> int:
	match p_goal_id:
		BehaviorTypesScript.GoalId.SEEK_FOOD:
			return MemoryTypesScript.MemoryKind.FOOD
		BehaviorTypesScript.GoalId.SEEK_WATER:
			return MemoryTypesScript.MemoryKind.WATER
		BehaviorTypesScript.GoalId.SEEK_SHELTER, \
		BehaviorTypesScript.GoalId.REGULATE_TEMPERATURE:
			return MemoryTypesScript.MemoryKind.SHELTER
		BehaviorTypesScript.GoalId.SEEK_MATE, \
		BehaviorTypesScript.GoalId.REPRODUCE:
			return MemoryTypesScript.MemoryKind.MATE
	return -1

func _world_contains_position(
	p_world: WorldGridScript,
	p_position: Vector2
) -> bool:
	return (
		p_world != null
		and is_finite(p_position.x)
		and is_finite(p_position.y)
		and p_position.x >= 0.0
		and p_position.y >= 0.0
		and p_position.x < float(p_world.width)
		and p_position.y < float(p_world.height)
	)

func _food_is_available(
	p_world: WorldGridScript,
	p_position: Vector2
) -> bool:
	if not _world_contains_position(p_world, p_position):
		return false
	var index: int = p_world.get_index_at_position(p_position)
	return index >= 0 and p_world.get_food(index) > 0.3

func _water_is_available(
	p_world: WorldGridScript,
	p_position: Vector2
) -> bool:
	if not _world_contains_position(p_world, p_position):
		return false
	if _navigation_fields != null:
		var cell: Vector2i = Vector2i(
			floori(p_position.x),
			floori(p_position.y)
		)
		return _navigation_fields.get_navigation_grid().is_drinkable_access(
			cell.x,
			cell.y,
			0.0
		)
	return p_world.is_fresh_water_at_position(p_position)

func _resolve_water_target(
	p_world: WorldGridScript,
	p_target: Vector2
) -> Vector2:
	if not _world_contains_position(p_world, p_target):
		return INVALID_TARGET
	if _water_is_available(p_world, p_target):
		return p_target
	if (
		_navigation_fields == null
		or not p_world.is_fresh_water_at_position(p_target)
	):
		return p_target
	var resolved: Vector2i = (
		_navigation_fields
		.get_navigation_grid()
		.find_water_access_cell(
			Vector2i(floori(p_target.x), floori(p_target.y)),
			0.0
		)
	)
	return (
		Vector2(float(resolved.x) + 0.5, float(resolved.y) + 0.5)
		if resolved != NavigationGridScript.INVALID_CELL
		else INVALID_TARGET
	)

func _trace_score_before(
	p_left: Dictionary,
	p_right: Dictionary
) -> bool:
	var left_score: float = float(
		p_left.get("effective_score", 0.0)
	)
	var right_score: float = float(
		p_right.get("effective_score", 0.0)
	)
	if not is_equal_approx(left_score, right_score):
		return left_score > right_score
	return str(p_left.get("goal", "")) < str(
		p_right.get("goal", "")
	)

func _shelter_is_available(
	p_world: WorldGridScript,
	p_position: Vector2
) -> bool:
	if not _world_contains_position(p_world, p_position):
		return false
	var index: int = p_world.get_index_at_position(p_position)
	return (
		index >= 0
		and p_world.get_terrain(index) == WorldGridScript.TerrainType.FOREST
	)

func _is_suitable_rest_position(
	p_world: WorldGridScript,
	p_position: Vector2
) -> bool:
	return _shelter_is_available(p_world, p_position)

func _goal_requires_target(p_goal_id: int) -> bool:
	return (
		p_goal_id == BehaviorTypesScript.GoalId.SEEK_WATER
		or p_goal_id == BehaviorTypesScript.GoalId.SEEK_FOOD
		or p_goal_id == BehaviorTypesScript.GoalId.SEEK_SHELTER
		or p_goal_id == BehaviorTypesScript.GoalId.REGULATE_TEMPERATURE
		or p_goal_id == BehaviorTypesScript.GoalId.SEEK_MATE
		or p_goal_id == BehaviorTypesScript.GoalId.REPRODUCE
	)

func _action_accepts_target_found(p_action_id: int) -> bool:
	return (
		p_action_id == BehaviorTypesScript.ActionId.SEEK
		or p_action_id == BehaviorTypesScript.ActionId.SOCIALIZE
		or p_action_id == BehaviorTypesScript.ActionId.EXPLORE
	)

func _action_tracks_target(p_action_id: int) -> bool:
	return (
		p_action_id == BehaviorTypesScript.ActionId.SEEK
		or p_action_id == BehaviorTypesScript.ActionId.TRAVEL
		or p_action_id == BehaviorTypesScript.ActionId.SOCIALIZE
		or p_action_id == BehaviorTypesScript.ActionId.FOLLOW_PARTNER
	)

func _schedule_reevaluation(p_creature: CreatureStateScript) -> void:
	var creature_id: int = maxi(absi(p_creature.id), 1)
	var evaluation_count: int = maxi(p_creature.behavior_reevaluation_count, 0)
	var slot: int = (creature_id * 37 + evaluation_count * 11) % 31
	p_creature.behavior_reevaluation_remaining = clampf(
		MIN_REEVALUATION_SECONDS + float(slot) / 10.0,
		MIN_REEVALUATION_SECONDS,
		MAX_REEVALUATION_SECONDS
	)
	p_creature.behavior_reevaluation_count += 1

func _set_target(
	p_creature: CreatureStateScript,
	p_goal_id: BehaviorTypesScript.GoalId,
	p_position: Vector2,
	p_creature_id: int,
	p_is_memory: bool = false,
	p_memory_id: int = 0,
	p_source: StringName = TARGET_SOURCE_DIRECT
) -> void:
	p_creature.behavior_target_available = true
	p_creature.behavior_target_goal = p_goal_id
	p_creature.behavior_target_position = p_position
	p_creature.behavior_target_creature_id = p_creature_id
	p_creature.behavior_target_is_memory = p_is_memory
	p_creature.behavior_target_memory_id = (
		maxi(p_memory_id, 0)
		if p_source != TARGET_SOURCE_NONE
		else 0
	)
	p_creature.behavior_target_source = p_source

func _clear_target(p_creature: CreatureStateScript) -> void:
	p_creature.behavior_target_available = false
	p_creature.behavior_target_goal = BehaviorTypesScript.GoalId.NONE
	p_creature.behavior_target_position = INVALID_TARGET
	p_creature.behavior_target_creature_id = -1
	p_creature.behavior_target_is_memory = false
	p_creature.behavior_target_memory_id = 0
	p_creature.behavior_target_source = TARGET_SOURCE_NONE

func _sync_public_state(p_creature: CreatureStateScript) -> void:
	var state: ActionStateScript = _ensure_action_state(p_creature)
	p_creature.current_goal = state.goal_id
	p_creature.current_action = state.action_id

func _update_social_attention(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript,
	p_delta: float
) -> void:
	p_creature.attention_remaining = maxf(
		p_creature.attention_remaining - maxf(p_delta, 0.0),
		0.0
	)
	p_creature.attention_cooldown = maxf(
		p_creature.attention_cooldown - maxf(p_delta, 0.0),
		0.0
	)
	if p_creature.attention_remaining <= 0.0:
		p_creature.attention_creature_id = -1
	if (
		p_creature.attention_cooldown > 0.0
		or _is_emergency(p_creature)
		or p_creature.current_action not in [
			BehaviorTypesScript.ActionId.IDLE,
			BehaviorTypesScript.ActionId.EXPLORE,
		]
	):
		return

	var partner: CreatureStateScript = _find_nearest_observable_partner(
		p_creature,
		p_world
	)
	if partner == null:
		return
	var duration: float = lerpf(
		SOCIAL_ATTENTION_MIN_SECONDS,
		SOCIAL_ATTENTION_MAX_SECONDS,
		0.5 + 0.5 * sin(float(p_creature.id) * 12.9898)
	)
	p_creature.attention_creature_id = partner.id
	p_creature.attention_remaining = duration
	var attention_cooldown: float = SOCIAL_ATTENTION_COOLDOWN / _ecology.sociability
	p_creature.attention_cooldown = attention_cooldown
	partner.attention_creature_id = p_creature.id
	partner.attention_remaining = duration
	partner.attention_cooldown = attention_cooldown

func _find_nearest_observable_partner(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript
) -> CreatureStateScript:
	var nearest: CreatureStateScript = null
	var attention_radius: float = SOCIAL_ATTENTION_RADIUS * _ecology.sociability
	var nearest_distance: float = attention_radius * attention_radius
	var bucket_columns: int = maxi(
		ceili(float(p_world.width) / CREATURE_BUCKET_SIZE),
		1
	)
	var bucket_rows: int = maxi(
		ceili(float(p_world.height) / CREATURE_BUCKET_SIZE),
		1
	)
	var bucket_x: int = clampi(
		floori(p_creature.position.x / CREATURE_BUCKET_SIZE),
		0,
		bucket_columns - 1
	)
	var bucket_y: int = clampi(
		floori(p_creature.position.y / CREATURE_BUCKET_SIZE),
		0,
		bucket_rows - 1
	)
	if _creature_buckets.size() != bucket_columns * bucket_rows:
		return null
	for neighbor_y in range(maxi(bucket_y - 1, 0), mini(bucket_y + 1, bucket_rows - 1) + 1):
		for neighbor_x in range(maxi(bucket_x - 1, 0), mini(bucket_x + 1, bucket_columns - 1) + 1):
			var bucket: Array = _creature_buckets[
				neighbor_y * bucket_columns + neighbor_x
			]
			for candidate_variant in bucket:
				var candidate: CreatureStateScript = (
					candidate_variant as CreatureStateScript
				)
				if (
					candidate == null
					or candidate == p_creature
					or not candidate.alive
					or candidate.attention_cooldown > 0.0
					or _is_emergency(candidate)
					or candidate.current_action not in [
						BehaviorTypesScript.ActionId.IDLE,
						BehaviorTypesScript.ActionId.EXPLORE,
					]
				):
					continue
				var distance: float = p_creature.position.distance_squared_to(
					candidate.position
				)
				if distance < nearest_distance:
					nearest_distance = distance
					nearest = candidate
	return nearest

func _biome_curiosity(p_creature: CreatureStateScript) -> float:
	var shelter: float = clampf(p_creature.shelter, 0.0, 1.0)
	return 0.04 + 0.12 * (1.0 - shelter)

func _ensure_action_state(
	p_creature: CreatureStateScript
) -> ActionStateScript:
	if p_creature.behavior_state == null:
		p_creature.behavior_state = ActionStateScript.new()
	return p_creature.behavior_state
