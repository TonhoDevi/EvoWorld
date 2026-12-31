extends RefCounted

# Progresso persistido dos objetivos que dependem de observação contínua. Vive em
# `GameSessionState.objective_progress` (dados simples, sobrevive ao JSON do save).
# Funções puras: quem observa a simulação é `CreatureObserver`.

const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")

const KEY_ATTENTION_MASK: String = "attention_mask"
const KEY_SUSTAIN_DAY: String = "sustain_day"
const KEY_SUSTAIN_SUM: String = "sustain_sum"
const KEY_SUSTAIN_SAMPLES: String = "sustain_samples"
const KEY_SUSTAIN_STREAK: String = "sustain_streak"

# Tipos de atenção: bit 0 = atenção social (olhar outro indivíduo);
# bits 1..10 = cada `BehaviorTypes.GoalId` (NONE nunca conta).
const SOCIAL_BIT: int = 0
const KIND_BITS: int = 11

static func goal_bit(p_goal: int) -> int:
	if p_goal <= BehaviorTypesScript.GoalId.NONE or p_goal >= BehaviorTypesScript.GOAL_COUNT:
		return 0
	return 1 << p_goal

static func social_bit() -> int:
	return 1 << SOCIAL_BIT

static func merge_attention(p_progress: Dictionary, p_bits: int) -> void:
	if p_bits == 0:
		return
	p_progress[KEY_ATTENTION_MASK] = int(p_progress.get(KEY_ATTENTION_MASK, 0)) | p_bits

static func attention_kind_count(p_progress: Dictionary) -> int:
	var mask: int = int(p_progress.get(KEY_ATTENTION_MASK, 0))
	var count: int = 0
	for bit in range(KIND_BITS):
		if mask & (1 << bit) != 0:
			count += 1
	return count

# Nomes legíveis para HUD/Diário: "social" ou o nome do objetivo comportamental.
static func attention_kind_names(p_progress: Dictionary) -> Array[String]:
	var mask: int = int(p_progress.get(KEY_ATTENTION_MASK, 0))
	var names: Array[String] = []
	if mask & social_bit() != 0:
		names.append("social")
	for goal in range(1, BehaviorTypesScript.GOAL_COUNT):
		if mask & (1 << goal) != 0:
			names.append(String(BehaviorTypesScript.goal_name(goal)))
	return names

static func sustain_streak(p_progress: Dictionary) -> int:
	return int(p_progress.get(KEY_SUSTAIN_STREAK, 0))
