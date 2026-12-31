extends RefCounted

const GameEvents = preload("res://src/gameplay/game_events.gd")

# ENCONTRO: o par de indivíduos que se percebem pela primeira vez. Usa o próprio
# sinal de atenção social da simulação (`attention_creature_id`, definido quando
# um parceiro entra no raio de atenção), então custa O(1) por indivíduo, sem
# comparar pares. Idempotente por par (chave ordenada). O conjunto de pares é
# limitado: ao encher, descarta o quarto mais antigo (a inserção mantém ordem).

const MAX_PAIRS: int = 2048
const EVICT_COUNT: int = MAX_PAIRS / 4

var _pairs: Dictionary = {}

func tracked_count() -> int:
	return _pairs.size()

func observe(p_creature: Object, p_state: RefCounted, p_step: int) -> void:
	var other: int = int(p_creature.get("attention_creature_id"))
	if other < 0 or float(p_creature.get("attention_remaining")) <= 0.0:
		return
	var creature_id: int = int(p_creature.get("id"))
	var key: int = (mini(creature_id, other) << 32) | maxi(creature_id, other)
	if _pairs.has(key):
		return
	if _pairs.size() >= MAX_PAIRS:
		_evict_oldest()
	_pairs[key] = true
	p_state.events.record(GameEvents.ENCOUNTER, p_step, creature_id, {"other": other})

func _evict_oldest() -> void:
	var evicted: int = 0
	for key: Variant in _pairs.keys():
		_pairs.erase(key)
		evicted += 1
		if evicted >= EVICT_COUNT:
			return
