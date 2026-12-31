extends RefCounted

const ObjectiveProgress = preload("res://src/gameplay/objectives/objective_progress.gd")

# Regra "água, alimento e abrigo mantidos" (objetivo `sustain_resources`).
#
# Fato medido por indivíduo em cada amostra (nunca por pontuação inventada):
#   provido = sede < SUSTAIN_THIRST_MAX  e  fome < SUSTAIN_HUNGER_MAX
#             e  abrigo >= SUSTAIN_SHELTER_MIN
# onde sede/fome vão de 0 a 100 e abrigo é `CreatureState.shelter` (0 a 1, definido
# pelo terreno sob a criatura: floresta 1.0, grama 0.35, praia 0.10).
# Um dia é "sustentado" quando a média das frações de indivíduos providos nas
# amostras do dia ≥ SUSTAIN_DAY_SCORE. A sequência (`streak`) conta dias
# consecutivos sustentados; um dia ruim, ou sem amostra, zera a sequência.
const SUSTAIN_THIRST_MAX: float = 70.0
const SUSTAIN_HUNGER_MAX: float = 70.0
const SUSTAIN_SHELTER_MIN: float = 0.30
const SUSTAIN_DAY_SCORE: float = 0.80

static func is_provided(p_creature: Object) -> bool:
	return (
		float(p_creature.get("thirst")) < SUSTAIN_THIRST_MAX
		and float(p_creature.get("hunger")) < SUSTAIN_HUNGER_MAX
		and float(p_creature.get("shelter")) >= SUSTAIN_SHELTER_MIN
	)

# Acumula uma amostra do dia `p_day`. Ao detectar a virada do dia, fecha o dia
# anterior (aprova ou zera a sequência). População zero não gera amostra.
static func sample(p_progress: Dictionary, p_day: int, p_provided: int, p_population: int) -> void:
	if p_population <= 0:
		return
	var tracked_day: int = int(p_progress.get(ObjectiveProgress.KEY_SUSTAIN_DAY, 0))
	if p_day != tracked_day:
		_close_day(p_progress, tracked_day, p_day)
	p_progress[ObjectiveProgress.KEY_SUSTAIN_SUM] = (
		float(p_progress.get(ObjectiveProgress.KEY_SUSTAIN_SUM, 0.0))
		+ float(p_provided) / float(p_population)
	)
	p_progress[ObjectiveProgress.KEY_SUSTAIN_SAMPLES] = (
		int(p_progress.get(ObjectiveProgress.KEY_SUSTAIN_SAMPLES, 0)) + 1
	)

# Média parcial do dia em andamento (para HUD e calibração); -1 sem amostras.
static func current_day_score(p_progress: Dictionary) -> float:
	var samples: int = int(p_progress.get(ObjectiveProgress.KEY_SUSTAIN_SAMPLES, 0))
	if samples <= 0:
		return -1.0
	return float(p_progress.get(ObjectiveProgress.KEY_SUSTAIN_SUM, 0.0)) / float(samples)

static func _close_day(p_progress: Dictionary, p_closed_day: int, p_new_day: int) -> void:
	var score: float = current_day_score(p_progress)
	var streak: int = ObjectiveProgress.sustain_streak(p_progress)
	if score >= SUSTAIN_DAY_SCORE:
		streak += 1
	else:
		streak = 0
	# Dias inteiros sem nenhuma amostra não podem ser certificados.
	if p_new_day > p_closed_day + 1:
		streak = 0
	p_progress[ObjectiveProgress.KEY_SUSTAIN_STREAK] = streak
	p_progress[ObjectiveProgress.KEY_SUSTAIN_DAY] = p_new_day
	p_progress[ObjectiveProgress.KEY_SUSTAIN_SUM] = 0.0
	p_progress[ObjectiveProgress.KEY_SUSTAIN_SAMPLES] = 0
