extends RefCounted

# Traduz o contrato somente-leitura de CreaturePresentation (+ temperatura corporal)
# em parâmetros de pose alvo do rig. Nunca altera nem decide estado de simulação.
# Convenção: pitch positivo = cabeça/peito para baixo; presentation.head_pitch < 0 = baixo.

const DEFAULTS: Dictionary = {
	"drop": 0.0,
	"chest_pitch": 0.0,
	"neck_pitch": 0.0,
	"neck_yaw": 0.0,
	"jaw": 0.0,
	"chew": 0.0,
	"sniff": 0.0,
	"peck": 0.0,
	"tail_raise": 0.0,
	"tail_sway": 0.0,
	"tail_rate": 2.0,
	"ear_alert": 0.0,
	"ear_back": 0.0,
	"breath_rate": 1.5,
	"breath_amp": 1.0,
	"shiver": 0.0,
	"eyelid": 0.0,
	"wing_open": 0.0,
	"crest": 0.0,
	"sway": 0.0,
}

const COLD_BELOW: float = 14.0
const HEAT_ABOVE: float = 31.0


static func defaults() -> Dictionary:
	return DEFAULTS.duplicate()


static func targets(
	p_presentation: Dictionary,
	p_temperature: float,
	p_time: float,
	p_seed: float,
	p_form: int
) -> Dictionary:
	var intent: StringName = p_presentation.get("intent", &"idle")
	var body_height: float = float(p_presentation.get("body_height", 1.0))
	var pitch_down: float = -float(p_presentation.get("head_pitch", 0.0))
	var turn: float = float(p_presentation.get("head_turn", 0.0))
	var energy: float = float(p_presentation.get("tail_energy", 0.0))
	var moving: bool = bool(p_presentation.get("moving", false))
	var t: float = p_time + p_seed
	var out: Dictionary = DEFAULTS.duplicate()
	out["drop"] = clampf((1.0 - body_height) * 0.85, 0.0, 0.6)
	out["tail_sway"] = energy
	out["tail_rate"] = 1.6 + energy * 4.0
	out["neck_pitch"] = pitch_down * 0.6
	out["neck_yaw"] = sin(t * 0.42) * 0.30 * turn
	var sniff_wave: float = clampf(sin(fmod(t * 0.62, TAU)) * 2.6 - 1.1, 0.0, 1.0)

	match intent:
		&"idle":
			out["sniff"] = sniff_wave
			out["neck_pitch"] = pitch_down * 0.6 + 0.10 * sniff_wave
			out["ear_alert"] = 0.25 + 0.2 * sin(t * 0.9)
		&"observe":
			out["neck_yaw"] = sin(t * 0.55) * 0.62 * maxf(turn, 0.4)
			out["neck_pitch"] = -0.12 + sin(t * 0.8) * 0.04
			out["ear_alert"] = 1.0
			out["crest"] = 0.8
			out["breath_rate"] = 1.9
		&"walk":
			out["ear_alert"] = 0.35
			out["neck_yaw"] = sin(t * 0.9) * 0.18
			out["crest"] = 0.3
			out["breath_rate"] = 2.4
		&"eat":
			out["neck_pitch"] = pitch_down
			out["chest_pitch"] = 0.12
			out["chew"] = 1.0
			out["jaw"] = 0.10
			out["ear_back"] = 0.25
			out["peck"] = 1.0 if p_form == 2 else 0.0
		&"drink":
			out["neck_pitch"] = pitch_down
			out["chest_pitch"] = 0.20
			out["chew"] = 0.45
			out["jaw"] = 0.06
			out["ear_back"] = 0.30
			out["peck"] = 0.6 if p_form == 2 else 0.0
		&"rest":
			out["neck_pitch"] = pitch_down * 0.8 + 0.22
			out["chest_pitch"] = 0.05
			out["eyelid"] = 0.9
			out["breath_rate"] = 0.75
			out["breath_amp"] = 1.5
			out["ear_back"] = 0.45
			out["tail_raise"] = -0.25
			out["neck_yaw"] = 0.25
		&"social":
			out["ear_alert"] = 0.8
			out["crest"] = 0.7
			out["tail_rate"] = 4.5
		&"escape":
			out["ear_back"] = 0.7
			out["tail_raise"] = 0.4
			out["breath_rate"] = 3.4
			out["breath_amp"] = 1.4
			out["crest"] = 1.0
			out["neck_pitch"] = -0.05

	var cold: float = clampf((COLD_BELOW - p_temperature) / 10.0, 0.0, 1.0)
	var heat: float = clampf((p_temperature - HEAT_ABOVE) / 8.0, 0.0, 1.0)
	if cold > 0.0:
		out["shiver"] = cold
		out["drop"] = float(out["drop"]) + 0.10 * cold
		out["ear_back"] = maxf(float(out["ear_back"]), 0.5 * cold)
		out["tail_raise"] = float(out["tail_raise"]) - 0.25 * cold
		out["tail_sway"] = float(out["tail_sway"]) * (1.0 - cold)
	if heat > 0.0:
		out["breath_rate"] = float(out["breath_rate"]) + 2.6 * heat
		out["breath_amp"] = float(out["breath_amp"]) + 0.8 * heat
		out["jaw"] = maxf(float(out["jaw"]), 0.30 * heat)
		out["wing_open"] = heat
		out["ear_alert"] = maxf(float(out["ear_alert"]), 0.5 * heat)
		out["neck_pitch"] = float(out["neck_pitch"]) - 0.08 * heat
	out["moving"] = 1.0 if moving else 0.0
	return out


# Aproximação exponencial independente de taxa de quadros.
static func smooth(p_current: Dictionary, p_target: Dictionary, p_delta: float, p_rate: float = 5.0) -> void:
	var weight: float = 1.0 - exp(-p_rate * maxf(p_delta, 0.0))
	for key: String in p_target:
		p_current[key] = lerpf(float(p_current.get(key, 0.0)), float(p_target[key]), weight)
