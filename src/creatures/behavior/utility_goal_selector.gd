class_name UtilityGoalSelector
extends RefCounted

const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")
const BehaviorInputScript = preload("res://src/creatures/behavior/behavior_input.gd")
const GoalScoredScript = preload("res://src/creatures/behavior/goal_scored.gd")

const DEFAULT_HYSTERESIS_BONUS: float = 0.05
const SCORE_EPSILON: float = 0.000001
const CRITICAL_NEED_THRESHOLD: float = 0.95
const TARGET_QUALITY_SUPPORT: float = 0.05
const TARGET_AVOIDANCE_PENALTY: float = 0.10
const SHELTER_FAMILIARITY_SUPPORT: float = 0.08
const EXPLORE_FAMILIARITY_SUPPORT: float = 0.06
const EXPLORE_HOME_SUPPORT: float = 0.04
const MINIMUM_ACTIVE_SCORE: float = 0.13

var hysteresis_bonus: float = DEFAULT_HYSTERESIS_BONUS
var emergency_interrupts_commit: bool = true
var _scores: Array[GoalScoredScript] = []
var _last_selected_goal_id: BehaviorTypesScript.GoalId = BehaviorTypesScript.GoalId.NONE
var _last_selection_reason_id: BehaviorTypesScript.SelectionReasonId = BehaviorTypesScript.SelectionReasonId.NO_CANDIDATE

func _init() -> void:
	prepare_score_buffer(_scores)

static func create_score_buffer() -> Array[GoalScoredScript]:
	var result: Array[GoalScoredScript] = []
	prepare_score_buffer(result)
	return result

static func prepare_score_buffer(p_scores: Array[GoalScoredScript]) -> void:
	while p_scores.size() < BehaviorTypesScript.GOAL_COUNT:
		var goal_id: int = p_scores.size()
		p_scores.append(GoalScoredScript.new(goal_id))
	if p_scores.size() > BehaviorTypesScript.GOAL_COUNT:
		p_scores.resize(BehaviorTypesScript.GOAL_COUNT)
	for goal_id in range(BehaviorTypesScript.GOAL_COUNT):
		var entry: GoalScoredScript = p_scores[goal_id]
		entry.goal_id = goal_id
		entry.reset()

func score_goals_into(
	p_input: BehaviorInputScript,
	p_scores: Array[GoalScoredScript]
) -> void:
	prepare_score_buffer(p_scores)
	_score_goals(p_input, p_scores)

func select_goal(
	p_input: BehaviorInputScript,
	p_current_goal_id: BehaviorTypesScript.GoalId = BehaviorTypesScript.GoalId.NONE,
	p_commit_remaining: float = 0.0
) -> BehaviorTypesScript.GoalId:
	_score_goals(p_input, _scores)
	var selected_goal_id: int = BehaviorTypesScript.GoalId.NONE
	var current_goal_id: int = (
		p_current_goal_id
		if BehaviorTypesScript.is_goal_id(p_current_goal_id)
		else BehaviorTypesScript.GoalId.NONE
	)
	var commit_remaining: float = maxf(p_commit_remaining, 0.0)

	if (
		commit_remaining > 0.0
		and current_goal_id != BehaviorTypesScript.GoalId.NONE
		and _raw_score(current_goal_id) > 0.0
	):
		var emergency_goal_id: int = _best_emergency_goal()
		if (
			emergency_interrupts_commit
			and emergency_goal_id != BehaviorTypesScript.GoalId.NONE
			and emergency_goal_id != current_goal_id
		):
			selected_goal_id = emergency_goal_id
			_last_selection_reason_id = BehaviorTypesScript.SelectionReasonId.EMERGENCY_INTERRUPT
		else:
			selected_goal_id = current_goal_id
			_set_effective_scores(current_goal_id)
			_last_selection_reason_id = BehaviorTypesScript.SelectionReasonId.COMMITMENT
		_mark_selected(selected_goal_id, _last_selection_reason_id)
		_last_selected_goal_id = selected_goal_id
		return _last_selected_goal_id

	var best_raw_goal_id: int = _best_goal_id(false, BehaviorTypesScript.GoalId.NONE)
	selected_goal_id = _best_goal_id(true, current_goal_id)
	if selected_goal_id == BehaviorTypesScript.GoalId.NONE:
		_last_selection_reason_id = BehaviorTypesScript.SelectionReasonId.NO_CANDIDATE
	elif (
		selected_goal_id == current_goal_id
		and best_raw_goal_id != current_goal_id
	):
		_last_selection_reason_id = BehaviorTypesScript.SelectionReasonId.HYSTERESIS
	elif _has_effective_tie_at(selected_goal_id):
		_last_selection_reason_id = BehaviorTypesScript.SelectionReasonId.DETERMINISTIC_TIE
	else:
		_last_selection_reason_id = BehaviorTypesScript.SelectionReasonId.HIGHEST_SCORE

	_mark_selected(selected_goal_id, _last_selection_reason_id)
	_last_selected_goal_id = selected_goal_id
	return _last_selected_goal_id

func get_score_entries() -> Array[GoalScoredScript]:
	return _scores

func get_score_entry(p_goal_id: int) -> GoalScoredScript:
	if not BehaviorTypesScript.is_goal_id(p_goal_id):
		return null
	return _scores[p_goal_id]

func get_last_selected_goal_id() -> BehaviorTypesScript.GoalId:
	return _last_selected_goal_id

func get_last_selection_reason_id() -> BehaviorTypesScript.SelectionReasonId:
	return _last_selection_reason_id

func _score_goals(
	p_input: BehaviorInputScript,
	p_scores: Array[GoalScoredScript]
) -> void:
	for goal_id in range(BehaviorTypesScript.GOAL_COUNT):
		var entry: GoalScoredScript = p_scores[goal_id]
		entry.reset(goal_id)

	if p_input == null:
		return

	var threat: float = _clamp01(p_input.threat)
	var health: float = _clamp01(p_input.health)
	var energy: float = _clamp01(p_input.energy)
	var hunger: float = _clamp01(p_input.hunger)
	var thirst: float = _clamp01(p_input.thirst)
	var tiredness: float = _clamp01(p_input.tiredness)
	var mood: float = _clamp01(p_input.mood)
	var temperature_stress: float = _clamp01(p_input.temperature_stress)
	var shelter: float = _clamp01(p_input.shelter)
	var curiosity: float = _clamp01(p_input.curiosity)
	var sociality: float = _clamp01(p_input.sociality)
	var playfulness: float = _clamp01(p_input.playfulness)
	var need_pressure: float = maxf(maxf(hunger, thirst), maxf(tiredness, temperature_stress))

	_set_score(
		p_scores,
		BehaviorTypesScript.GoalId.ESCAPE,
		threat * (0.80 + 0.20 * (1.0 - health)) * p_input.safety_weight,
		BehaviorTypesScript.ScoreReasonId.IMMEDIATE_DANGER,
		threat >= 0.65
	)

	if p_input.water_target_available:
		_set_score(
			p_scores,
			BehaviorTypesScript.GoalId.SEEK_WATER,
			thirst
				* p_input.thirst_weight
				* (1.0 - TARGET_QUALITY_SUPPORT + TARGET_QUALITY_SUPPORT * _clamp01(p_input.water_target_quality))
				* (1.0 - TARGET_AVOIDANCE_PENALTY * _clamp01(p_input.water_target_avoidance)),
			BehaviorTypesScript.ScoreReasonId.THIRST,
			thirst >= CRITICAL_NEED_THRESHOLD
		)
	else:
		_set_unavailable(p_scores, BehaviorTypesScript.GoalId.SEEK_WATER)

	if p_input.food_target_available:
		_set_score(
			p_scores,
			BehaviorTypesScript.GoalId.SEEK_FOOD,
			hunger
				* p_input.hunger_weight
				* (1.0 - TARGET_QUALITY_SUPPORT + TARGET_QUALITY_SUPPORT * _clamp01(p_input.food_target_quality))
				* (1.0 - TARGET_AVOIDANCE_PENALTY * _clamp01(p_input.food_target_avoidance)),
			BehaviorTypesScript.ScoreReasonId.HUNGER,
			hunger >= CRITICAL_NEED_THRESHOLD
		)
	else:
		_set_unavailable(p_scores, BehaviorTypesScript.GoalId.SEEK_FOOD)

	if p_input.rest_available:
		_set_score(
			p_scores,
			BehaviorTypesScript.GoalId.REST,
			tiredness * p_input.rest_weight,
			BehaviorTypesScript.ScoreReasonId.FATIGUE,
			tiredness >= CRITICAL_NEED_THRESHOLD
		)
	else:
		_set_unavailable(p_scores, BehaviorTypesScript.GoalId.REST)

	if p_input.shelter_target_available:
		_set_score(
			p_scores,
			BehaviorTypesScript.GoalId.SEEK_SHELTER,
			(1.0 - shelter)
				* maxf(maxf(threat * 0.75, tiredness * 0.75), temperature_stress * 0.75)
				* p_input.shelter_weight
				* (1.0 - TARGET_QUALITY_SUPPORT + TARGET_QUALITY_SUPPORT * _clamp01(p_input.shelter_target_quality))
				* (1.0 + SHELTER_FAMILIARITY_SUPPORT * _clamp01(p_input.shelter_target_familiarity))
				* (1.0 - TARGET_AVOIDANCE_PENALTY * _clamp01(p_input.shelter_target_avoidance)),
			BehaviorTypesScript.ScoreReasonId.LOW_SHELTER,
			tiredness >= CRITICAL_NEED_THRESHOLD
		)
	else:
		_set_unavailable(p_scores, BehaviorTypesScript.GoalId.SEEK_SHELTER)

	_set_score(
		p_scores,
		BehaviorTypesScript.GoalId.REGULATE_TEMPERATURE,
		temperature_stress * p_input.temperature_weight,
		BehaviorTypesScript.ScoreReasonId.THERMAL_STRESS,
		temperature_stress >= CRITICAL_NEED_THRESHOLD
	)

	var social_freedom: float = 1.0 - maxf(need_pressure, threat)
	if p_input.mate_available:
		_set_score(
			p_scores,
			BehaviorTypesScript.GoalId.SEEK_MATE,
			sociality * energy * mood * social_freedom * p_input.social_weight,
			BehaviorTypesScript.ScoreReasonId.SOCIAL_NEED
		)
		_set_score(
			p_scores,
			BehaviorTypesScript.GoalId.REPRODUCE,
			(
				(1.0 if p_input.reproduction_ready else 0.0)
				* sociality
				* energy
				* mood
				* social_freedom
				* p_input.reproduction_weight
			),
			BehaviorTypesScript.ScoreReasonId.REPRODUCTION_READY
		)
	else:
		_set_unavailable(p_scores, BehaviorTypesScript.GoalId.SEEK_MATE)
		_set_unavailable(p_scores, BehaviorTypesScript.GoalId.REPRODUCE)

	_set_score(
		p_scores,
		BehaviorTypesScript.GoalId.EXPLORE,
		curiosity
			* energy
			* (1.0 - maxf(threat, need_pressure) * 0.85)
			* (
				1.0
				+ EXPLORE_FAMILIARITY_SUPPORT
				* _clamp01(p_input.familiar_target_influence)
				+ EXPLORE_HOME_SUPPORT
				* _clamp01(maxf(p_input.home_safety, p_input.territory_safety))
			),
		BehaviorTypesScript.ScoreReasonId.CURIOSITY
	)
	_set_score(
		p_scores,
		BehaviorTypesScript.GoalId.PLAY,
		playfulness * curiosity * energy * mood * (1.0 - maxf(threat, need_pressure)),
		BehaviorTypesScript.ScoreReasonId.PLAYFULNESS
	)

func _set_score(
	p_scores: Array[GoalScoredScript],
	p_goal_id: BehaviorTypesScript.GoalId,
	p_score: float,
	p_reason_id: BehaviorTypesScript.ScoreReasonId,
	p_is_emergency: bool = false
) -> void:
	var entry: GoalScoredScript = p_scores[p_goal_id]
	entry.set_score(_clamp01(p_score), p_reason_id, p_is_emergency)

func _set_unavailable(
	p_scores: Array[GoalScoredScript],
	p_goal_id: BehaviorTypesScript.GoalId
) -> void:
	var entry: GoalScoredScript = p_scores[p_goal_id]
	entry.set_score(0.0, BehaviorTypesScript.ScoreReasonId.TARGET_UNAVAILABLE)

func _best_emergency_goal() -> int:
	var best_goal_id: int = BehaviorTypesScript.GoalId.NONE
	var best_score: float = 0.0
	for goal_id in range(1, BehaviorTypesScript.GOAL_COUNT):
		var entry: GoalScoredScript = _scores[goal_id]
		if not entry.is_emergency or entry.raw_score <= 0.0:
			continue
		if (
			entry.raw_score > best_score + SCORE_EPSILON
			or (
				absf(entry.raw_score - best_score) <= SCORE_EPSILON
				and goal_id < best_goal_id
			)
		):
			best_goal_id = goal_id
			best_score = entry.raw_score
	_set_effective_scores(best_goal_id)
	return best_goal_id

func _best_goal_id(p_use_hysteresis: bool, p_current_goal_id: int) -> int:
	_set_effective_scores(p_current_goal_id if p_use_hysteresis else BehaviorTypesScript.GoalId.NONE)
	var best_goal_id: int = BehaviorTypesScript.GoalId.NONE
	var best_score: float = 0.0
	for goal_id in range(1, BehaviorTypesScript.GOAL_COUNT):
		var entry: GoalScoredScript = _scores[goal_id]
		var candidate_score: float = entry.score if p_use_hysteresis else entry.raw_score
		if candidate_score < MINIMUM_ACTIVE_SCORE:
			continue
		var is_better: bool = candidate_score > best_score + SCORE_EPSILON
		if absf(candidate_score - best_score) <= SCORE_EPSILON:
			is_better = _tie_wins(goal_id, best_goal_id, p_current_goal_id)
		if is_better:
			best_goal_id = goal_id
			best_score = candidate_score
	return best_goal_id

func _tie_wins(p_candidate: int, p_best: int, p_current_goal_id: int) -> bool:
	if p_best == BehaviorTypesScript.GoalId.NONE:
		return true
	if p_candidate == p_current_goal_id and p_best != p_current_goal_id:
		return true
	if p_best == p_current_goal_id and p_candidate != p_current_goal_id:
		return false
	if (
		p_candidate == BehaviorTypesScript.GoalId.REPRODUCE
		and p_best == BehaviorTypesScript.GoalId.SEEK_MATE
	):
		return true
	if (
		p_candidate == BehaviorTypesScript.GoalId.SEEK_MATE
		and p_best == BehaviorTypesScript.GoalId.REPRODUCE
	):
		return false
	return p_candidate < p_best

func _set_effective_scores(p_current_goal_id: int) -> void:
	for goal_id in range(BehaviorTypesScript.GOAL_COUNT):
		var entry: GoalScoredScript = _scores[goal_id]
		var effective_score: float = entry.raw_score
		if (
			goal_id == p_current_goal_id
			and entry.raw_score > 0.0
		):
			effective_score += hysteresis_bonus
		entry.set_effective_score(effective_score)

func _raw_score(p_goal_id: int) -> float:
	if not BehaviorTypesScript.is_goal_id(p_goal_id):
		return 0.0
	return _scores[p_goal_id].raw_score

func _has_effective_tie_at(p_goal_id: int) -> bool:
	if p_goal_id == BehaviorTypesScript.GoalId.NONE:
		return false
	var selected_score: float = _scores[p_goal_id].score
	if selected_score <= 0.0:
		return false
	for goal_id in range(1, BehaviorTypesScript.GOAL_COUNT):
		if goal_id == p_goal_id:
			continue
		var other: GoalScoredScript = _scores[goal_id]
		if other.score > 0.0 and absf(other.score - selected_score) <= SCORE_EPSILON:
			return true
	return false

func _mark_selected(
	p_goal_id: int,
	p_reason_id: BehaviorTypesScript.SelectionReasonId
) -> void:
	for goal_id in range(BehaviorTypesScript.GOAL_COUNT):
		var entry: GoalScoredScript = _scores[goal_id]
		entry.is_selected = false
		entry.selection_reason_id = BehaviorTypesScript.SelectionReasonId.NONE
	if BehaviorTypesScript.is_goal_id(p_goal_id):
		_scores[p_goal_id].mark_selected(p_reason_id)

func _clamp01(p_value: float) -> float:
	if is_nan(p_value):
		return 0.0
	if is_inf(p_value):
		return 1.0 if p_value > 0.0 else 0.0
	return clampf(p_value, 0.0, 1.0)
