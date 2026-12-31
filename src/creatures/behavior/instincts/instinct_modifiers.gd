extends RefCounted

# Aplicação dos instintos de Forma de vida às regras comuns. As prioridades de
# sobrevivência (sede, fome, frio/calor, medo, exaustão) não passam por aqui: só
# percepção, memória, curiosidade, sociabilidade, vínculo e procura de abrigo.

const InstinctProfileScript = preload("res://src/creatures/behavior/instincts/instinct_profile.gd")
const BehaviorInputScript = preload("res://src/creatures/behavior/behavior_input.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")

# Chamado ao final do preenchimento do BehaviorInput, antes da seleção de metas.
static func apply_to_input(
	p_input: BehaviorInputScript,
	p_profile: InstinctProfileScript
) -> void:
	p_input.curiosity = clampf(p_input.curiosity * p_profile.curiosity, 0.0, 1.0)
	p_input.sociality = clampf(p_input.sociality * p_profile.sociability, 0.0, 1.0)
	p_input.shelter_weight *= p_profile.shelter_seeking
	var pull: float = p_profile.familiarity_pull
	p_input.food_target_familiarity = clampf(p_input.food_target_familiarity * pull, 0.0, 1.0)
	p_input.water_target_familiarity = clampf(p_input.water_target_familiarity * pull, 0.0, 1.0)
	p_input.shelter_target_familiarity = clampf(p_input.shelter_target_familiarity * pull, 0.0, 1.0)
	p_input.familiar_target_influence = clampf(p_input.familiar_target_influence * pull, 0.0, 1.0)
	p_input.home_safety = clampf(p_input.home_safety * pull, 0.0, 1.0)
	p_input.territory_safety = clampf(p_input.territory_safety * pull, 0.0, 1.0)

# O passo maior ou menor vale só ao explorar; metas de sobrevivência andam igual.
static func movement_pace(p_profile: InstinctProfileScript, p_action_id: int) -> float:
	if p_action_id == BehaviorTypesScript.ActionId.EXPLORE:
		return p_profile.exploration_pace
	return 1.0
