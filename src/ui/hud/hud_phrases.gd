extends RefCounted

# Tradução de ids da simulação para frases curtas em português. Só leitura:
# nada aqui altera estado.

const GameEvents = preload("res://src/gameplay/game_events.gd")
const Style = preload("res://src/ui/hud/hud_style.gd")
const Icons = preload("res://src/ui/hud/hud_icons.gd")

enum Tone { NEUTRAL, GOOD, WARN, BAD }

const SILENT_EVENTS: Array[String] = [
	"mode_changed", "scenario_started", "influence_spent", "rest_started",
	"encounter", "new_decision_observed", "pressure_chosen", "photo_taken",
]

# GoalId -> intenção em português simples (BehaviorTypes.GoalId).
const GOAL_PHRASES: Dictionary = {
	1: "Fugindo de perigo",
	2: "Procurando água",
	3: "Procurando comida",
	4: "Descansando",
	5: "Procurando abrigo",
	6: "Buscando conforto térmico",
	7: "Procurando companhia",
	8: "Cuidando da família",
	9: "Explorando o vale",
	10: "Brincando",
}

# ActionId -> intenção quando a ação diz mais que a meta (BehaviorTypes.ActionId).
const ACTION_PHRASES: Dictionary = {
	3: "Aproveitando o que achou",
	4: "Descansando",
	5: "Fugindo de perigo",
	6: "Escondido",
	8: "Conversando",
	10: "Acasalando",
	11: "Cuidando do filhote",
	12: "Muito fraco",
}

const DAY_PARTS: Array[String] = ["Noite", "Manhã", "Tarde", "Entardecer"]
const WEATHER_NAMES: Array[String] = ["Céu aberto", "Nublado", "Chuva", "Seca"]

static func toast(p_event: Dictionary) -> Dictionary:
	var id: String = str(p_event.get("id", ""))
	var data: Dictionary = p_event.get("data", {}) as Dictionary
	if id in SILENT_EVENTS:
		return {}
	match id:
		"birth":
			var count: int = int(data.get("count", 1))
			return _toast("Nasceu um filhote" if count <= 1 else "Nasceram %d filhotes" % count, Tone.GOOD, Icons.Kind.SPARK)
		"death":
			var lost: int = int(data.get("count", 1))
			return _toast("Uma criatura se foi" if lost <= 1 else "%d criaturas se foram" % lost, Tone.BAD, Icons.Kind.CLOSE)
		"thirst_critical":
			return _toast("Uma criatura está com muita sede", Tone.WARN, Icons.Kind.DROP)
		"hunger_critical":
			return _toast("Uma criatura está com muita fome", Tone.WARN, Icons.Kind.LEAF)
		"divergence_candidate":
			return _toast("Algo diferente surgiu na linhagem", Tone.NEUTRAL, Icons.Kind.BOOK)
		"divergence_confirmed":
			return _toast("Uma linhagem divergiu", Tone.GOOD, Icons.Kind.BOOK)
		"lineage_extinct":
			return _toast("Uma linhagem se extinguiu", Tone.BAD, Icons.Kind.BOOK)
		"influence_gained":
			var amount: int = int(data.get("amount", 1))
			return _toast("+%d Influência" % amount, Tone.GOOD, Icons.Kind.SPARK)
		"objective_advanced":
			return _toast("Objetivo concluído", Tone.GOOD, Icons.Kind.CHECK)
		"scenario_completed":
			return _toast("Cenário concluído", Tone.GOOD, Icons.Kind.CHECK)
		"scenario_failed":
			return _toast("O cenário terminou", Tone.BAD, Icons.Kind.CLOSE)
		"whisper_accepted":
			return _toast("Sussurro aceito", Tone.GOOD, Icons.Kind.WHISPER)
		"whisper_refused":
			return _toast("Sussurro recusado", Tone.WARN, Icons.Kind.WHISPER)
		"whisper_blocked":
			return _toast("Sussurro bloqueado", Tone.WARN, Icons.Kind.WHISPER)
		"whisper_interrupted":
			return _toast("Sussurro interrompido", Tone.WARN, Icons.Kind.WHISPER)
		"whisper_completed":
			return _toast("Ele chegou ao lugar sussurrado", Tone.GOOD, Icons.Kind.WHISPER)
		"pressure_birth":
			return _toast("A pressão escolhida gerou um filhote", Tone.GOOD, Icons.Kind.SPARK)
		"pressure_ended":
			return _toast("A pressão evolutiva terminou", Tone.NEUTRAL, Icons.Kind.SPARK)
	return {}

static func _toast(p_text: String, p_tone: int, p_icon: int) -> Dictionary:
	return {"text": p_text, "tone": p_tone, "icon": p_icon}

static func tone_color(p_tone: int) -> Color:
	match p_tone:
		Tone.GOOD:
			return Style.MINT
		Tone.WARN:
			return Style.AMBER
		Tone.BAD:
			return Style.CORAL
	return Style.MUTED

static func intention(p_goal: int, p_action: int) -> String:
	if ACTION_PHRASES.has(p_action) and p_action != 3:
		return str(ACTION_PHRASES[p_action])
	if GOAL_PHRASES.has(p_goal):
		return str(GOAL_PHRASES[p_goal])
	return "Observando em volta"

static func day_part(p_phase: float) -> String:
	# DayCycle: fase 0 = meia-noite, 0.25 = amanhecer, 0.5 = meio-dia, 0.75 = poente.
	var phase: float = fposmod(p_phase, 1.0)
	if phase < 0.15 or phase >= 0.88:
		return DAY_PARTS[0]
	if phase < 0.42:
		return DAY_PARTS[1]
	if phase < 0.68:
		return DAY_PARTS[2]
	return DAY_PARTS[3]

static func is_night(p_phase: float) -> bool:
	return day_part(p_phase) == DAY_PARTS[0]

static func weather_name(p_weather: int) -> String:
	return WEATHER_NAMES[clampi(p_weather, 0, WEATHER_NAMES.size() - 1)]

static func weather_icon(p_weather: int, p_night: bool) -> int:
	match p_weather:
		1:
			return Icons.Kind.CLOUD
		2:
			return Icons.Kind.RAIN
		3:
			return Icons.Kind.DROUGHT
	return Icons.Kind.MOON if p_night else Icons.Kind.SUN

static func life_stage(p_stage: String) -> String:
	match p_stage:
		"Young":
			return "Jovem"
		"Old":
			return "Idoso"
		"Adult":
			return "Adulto"
	return ""
