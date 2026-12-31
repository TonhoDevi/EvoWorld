extends RefCounted

const GameSessionState = preload("res://src/gameplay/game_session_state.gd")
const DecisionTracker = preload("res://src/gameplay/observation/decision_tracker.gd")
const NeedEpisodeTracker = preload("res://src/gameplay/observation/need_episode_tracker.gd")
const EncounterTracker = preload("res://src/gameplay/observation/encounter_tracker.gd")
const ObjectiveProgress = preload("res://src/gameplay/objectives/objective_progress.gd")
const SustainResources = preload("res://src/gameplay/objectives/sustain_resources.gd")

# Um único passe de leitura por passo macro, O(população), que alimenta os
# rastreadores de eventos (decisões, necessidades, encontros) e o progresso dos
# objetivos (tipos de atenção, recursos sustentados). Só LÊ a simulação: não toca
# RNG nem estado biológico. Chamar de novo no mesmo passo não faz nada.

const PRUNE_SLACK: int = 32

var _decisions: DecisionTracker = DecisionTracker.new()
var _needs: NeedEpisodeTracker = NeedEpisodeTracker.new()
var _encounters: EncounterTracker = EncounterTracker.new()
var _last_step: int = -1

func observe(p_core: RefCounted, p_state: GameSessionState, p_day: int) -> void:
	var step: int = p_core.step_count
	if step == _last_step:
		return
	_last_step = step
	var creatures: Array = p_core.creatures.creatures
	var living: int = 0
	var provided: int = 0
	var attention_bits: int = 0
	for creature: Object in creatures:
		if not bool(creature.get("alive")):
			continue
		living += 1
		_decisions.observe(creature, p_state, step)
		_needs.observe(creature, p_state, step)
		_encounters.observe(creature, p_state, step)
		attention_bits |= _attention_bits(creature)
		if SustainResources.is_provided(creature):
			provided += 1
	_decisions.flush(p_state, step, p_day)
	_prune_if_needed(creatures, living)
	if p_state.is_scenario() and p_state.scenario_status == GameSessionState.ScenarioStatus.RUNNING:
		ObjectiveProgress.merge_attention(p_state.objective_progress, attention_bits)
		SustainResources.sample(p_state.objective_progress, p_day, provided, living)

static func _attention_bits(p_creature: Object) -> int:
	var bits: int = ObjectiveProgress.goal_bit(int(p_creature.get("current_goal")))
	if int(p_creature.get("attention_creature_id")) >= 0 and float(p_creature.get("attention_remaining")) > 0.0:
		bits |= ObjectiveProgress.social_bit()
	return bits

# Mortos saem da lista da simulação; só então vale podar a memória por indivíduo.
func _prune_if_needed(p_creatures: Array, p_living: int) -> void:
	if _decisions.tracked_count() <= p_living + PRUNE_SLACK and _needs.tracked_count() <= p_living + PRUNE_SLACK:
		return
	var live_ids: Dictionary = {}
	for creature: Object in p_creatures:
		live_ids[int(creature.get("id"))] = true
	_decisions.prune(live_ids)
	_needs.prune(live_ids)
