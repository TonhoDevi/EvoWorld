extends RefCounted

const PlainValues = preload("res://src/gameplay/persistence/plain_values.gd")
const InfluenceStateValidator = preload("res://src/gameplay/persistence/influence_state_validator.gd")

# Economia de Influência. Recurso escasso: só entra por fontes raras e
# idempotentes (cada chave rende uma única vez) e sai por ações do jogador.
# Não há ganho por clique repetido, por tempo parado nem por evento duplicado.
#
# Decisões de robustez (revisão do contrato):
# - Recompensa que não cabe no saldo NÃO se perde: a chave é queimada (nunca paga
#   duas vezes) e o restante vira "devido" persistido, pago por `settle()` quando
#   houver espaço. Só o teto diário (FIRST_DECISION) e a fila de devidos cheia
#   recusam sem queimar a chave, para o chamador tentar de novo.
# - Gastos têm id de transação persistido; `refund` devolve no máximo o que
#   restou DAQUELA transação (nunca o gasto de outra).
# - O histórico de chaves é compactado: chaves de criaturas mortas são
#   esquecidas (`forget`) e, no limite, as mais antigas saem (`compacted_keys`),
#   então a economia nunca para de aceitar chaves novas.

enum Source {
	FIRST_DECISION,
	CONFIRMED_DIVERGENCE,
	PRESSURE_BIRTH,
}

enum ClaimStatus {
	INVALID,
	DUPLICATE,
	DAILY_CAP,
	BLOCKED,
	PAID,
	PARTIAL,
	DEFERRED,
}

const SOURCE_KEYS: Dictionary = {
	Source.FIRST_DECISION: "first_decision",
	Source.CONFIRMED_DIVERGENCE: "confirmed_divergence",
	Source.PRESSURE_BIRTH: "pressure_birth",
}

# Valores iniciais para calibrar com dados reais; ficam aqui, não espalhados.
const DEFAULT_REWARD: Dictionary = {
	Source.FIRST_DECISION: 1,
	Source.CONFIRMED_DIVERGENCE: 5,
	Source.PRESSURE_BIRTH: 2,
}
const WHISPER_COST: int = 2
const PRESSURE_COST: int = 4
const MAX_BALANCE: int = 30
const FIRST_DECISION_PER_DAY_CAP: int = 3
const MAX_LEDGER: int = 128
const MAX_REWARDED_KEYS: int = 4096
const COMPACT_KEYS_BATCH: int = 1024
const MAX_OWED: int = 32
const MAX_TRANSACTIONS: int = 64
const MAX_DAY_COUNTS: int = 8

var balance: int = 0
var lifetime_earned: int = 0
var lifetime_spent: int = 0
var released_keys: int = 0
var next_transaction_id: int = 1
var ledger: Array[Dictionary] = []

var _rewarded: Dictionary = {}
var _day_counts: Dictionary = {}
var _owed: Array[Dictionary] = []
var _spends: Array[Dictionary] = []

# Limites para o validador de persistência (evita preload cíclico).
static func limits() -> Dictionary:
	var max_reward: int = 0
	for reward: Variant in DEFAULT_REWARD.values():
		max_reward = maxi(max_reward, int(reward))
	return {
		"max_balance": MAX_BALANCE,
		"max_keys": MAX_REWARDED_KEYS,
		"max_ledger": MAX_LEDGER,
		"max_owed": MAX_OWED,
		"max_transactions": MAX_TRANSACTIONS,
		"day_cap": FIRST_DECISION_PER_DAY_CAP,
		"max_reward": max_reward,
		"sources": SOURCE_KEYS.values(),
		"first_source": SOURCE_KEYS[Source.FIRST_DECISION],
	}

# Concede Influência uma única vez por chave. Retorna o valor creditado agora;
# o que não coube no saldo fica devido (ver `claim`).
func grant(
	p_source: int,
	p_key: String,
	p_step: int,
	p_day: int,
	p_origin: String = ""
) -> int:
	return int(claim(p_source, p_key, p_step, p_day, p_origin)["paid"])

# Como `grant`, mas devolve {status: ClaimStatus, paid: int, owed: int}.
# DAILY_CAP e BLOCKED não queimam a chave (o chamador tenta de novo);
# PAID, PARTIAL e DEFERRED queimam a chave e o restante fica devido.
func claim(
	p_source: int,
	p_key: String,
	p_step: int,
	p_day: int,
	p_origin: String = ""
) -> Dictionary:
	if not SOURCE_KEYS.has(p_source) or p_key.is_empty():
		return _claim_result(ClaimStatus.INVALID, 0, 0)
	var unique_key: String = _unique_key(p_source, p_key)
	if _rewarded.has(unique_key):
		return _claim_result(ClaimStatus.DUPLICATE, 0, 0)
	var reward: int = int(DEFAULT_REWARD[p_source])
	var paid: int = mini(reward, MAX_BALANCE - balance)
	if paid < reward and _owed.size() >= MAX_OWED:
		return _claim_result(ClaimStatus.BLOCKED, 0, 0)
	if p_source == Source.FIRST_DECISION:
		var day_key: String = "%s:%d" % [SOURCE_KEYS[p_source], p_day]
		if int(_day_counts.get(day_key, 0)) >= FIRST_DECISION_PER_DAY_CAP:
			return _claim_result(ClaimStatus.DAILY_CAP, 0, 0)
		_day_counts[day_key] = int(_day_counts.get(day_key, 0)) + 1
		_trim_day_counts(p_day)
	_compact_keys()
	_rewarded[unique_key] = p_step
	if paid > 0:
		_credit(paid, SOURCE_KEYS[p_source], p_origin, p_step)
	var remaining: int = reward - paid
	if remaining > 0:
		_owed.append({"source": SOURCE_KEYS[p_source], "key": p_key, "remaining": remaining})
	var status: int = ClaimStatus.PAID
	if remaining > 0:
		status = ClaimStatus.PARTIAL if paid > 0 else ClaimStatus.DEFERRED
	return _claim_result(status, paid, remaining)

# Paga recompensas devidas (FIFO, parcial se preciso) enquanto houver espaço no
# saldo. Devolve [{amount, source, key}] para o chamador registrar os eventos.
func settle(p_step: int) -> Array[Dictionary]:
	var payouts: Array[Dictionary] = []
	while not _owed.is_empty() and balance < MAX_BALANCE:
		var entry: Dictionary = _owed[0]
		var amount: int = mini(int(entry["remaining"]), MAX_BALANCE - balance)
		_credit(amount, str(entry["source"]), "settled", p_step)
		payouts.append({"amount": amount, "source": str(entry["source"]), "key": str(entry["key"])})
		entry["remaining"] = int(entry["remaining"]) - amount
		if int(entry["remaining"]) <= 0:
			_owed.pop_front()
	return payouts

func owed_total() -> int:
	var total: int = 0
	for entry: Dictionary in _owed:
		total += int(entry["remaining"])
	return total

func can_afford(p_cost: int) -> bool:
	return p_cost >= 0 and balance >= p_cost

func spend(p_cost: int, p_reason: String, p_step: int, p_origin: String = "") -> bool:
	return spend_transaction(p_cost, p_reason, p_step, p_origin) > 0

# Gasta e devolve o id da transação (0 se não houve gasto). O id identifica o
# gasto para `refund`; só as últimas MAX_TRANSACTIONS ficam reembolsáveis.
func spend_transaction(p_cost: int, p_reason: String, p_step: int, p_origin: String = "") -> int:
	if p_cost <= 0 or balance < p_cost:
		return 0
	balance -= p_cost
	lifetime_spent += p_cost
	var transaction_id: int = next_transaction_id
	next_transaction_id += 1
	_spends.append({"id": transaction_id, "amount": p_cost, "remaining": p_cost, "origin": p_origin})
	if _spends.size() > MAX_TRANSACTIONS:
		_spends.pop_front()
	_log("spend", p_cost, p_reason, p_origin, p_step)
	return transaction_id

# Devolve o que restou de UMA transação cujo efeito não pôde ser aplicado.
# Idempotente por transação: devolvida por inteiro, retorna false. O saldo nunca
# passa do teto; o que não coube continua reembolsável.
func refund(p_transaction_id: int, p_reason: String, p_step: int) -> bool:
	for spend_entry: Dictionary in _spends:
		if int(spend_entry["id"]) != p_transaction_id:
			continue
		var amount: int = mini(int(spend_entry["remaining"]), MAX_BALANCE - balance)
		if amount <= 0:
			return false
		balance += amount
		lifetime_spent -= amount
		spend_entry["remaining"] = int(spend_entry["remaining"]) - amount
		_log("refund", amount, p_reason, str(spend_entry["origin"]), p_step)
		return true
	return false

# Transação reembolsável mais recente de uma origem (ex.: "command:7"); 0 se não há.
func transaction_for_origin(p_origin: String) -> int:
	for index in range(_spends.size() - 1, -1, -1):
		var spend_entry: Dictionary = _spends[index]
		if str(spend_entry["origin"]) == p_origin and int(spend_entry["remaining"]) > 0:
			return int(spend_entry["id"])
	return 0

func refundable(p_transaction_id: int) -> int:
	for spend_entry: Dictionary in _spends:
		if int(spend_entry["id"]) == p_transaction_id:
			return int(spend_entry["remaining"])
	return 0

func has_rewarded(p_source: int, p_key: String) -> bool:
	return _rewarded.has(_unique_key(p_source, p_key))

# Esquece a chave de um sujeito que não pode mais se repetir (criatura morta).
func forget(p_source: int, p_key: String) -> bool:
	if not _rewarded.erase(_unique_key(p_source, p_key)):
		return false
	released_keys += 1
	return true

func rewarded_count() -> int:
	return _rewarded.size()

func _credit(p_amount: int, p_reason: String, p_origin: String, p_step: int) -> void:
	balance += p_amount
	lifetime_earned += p_amount
	_log("gain", p_amount, p_reason, p_origin, p_step)

func _unique_key(p_source: int, p_key: String) -> String:
	return "%s:%s" % [SOURCE_KEYS.get(p_source, ""), p_key]

func _claim_result(p_status: int, p_paid: int, p_owed: int) -> Dictionary:
	return {"status": p_status, "paid": p_paid, "owed": p_owed}

# No limite as chaves mais antigas (ordem de inserção) saem: a economia nunca
# para de aceitar chaves novas. As chaves de criaturas mortas já saem antes por
# `forget`, então o limite só é atingido por histórico sem dono vivo.
func _compact_keys() -> void:
	if _rewarded.size() < MAX_REWARDED_KEYS:
		return
	var dropped: int = 0
	for key: Variant in _rewarded.keys():
		_rewarded.erase(key)
		dropped += 1
		if dropped >= COMPACT_KEYS_BATCH:
			break
	released_keys += dropped

# O dia só avança: contadores de dias antigos nunca mais são consultados.
func _trim_day_counts(p_day: int) -> void:
	if _day_counts.size() <= MAX_DAY_COUNTS:
		return
	var prefix: String = str(SOURCE_KEYS[Source.FIRST_DECISION]) + ":"
	for key: Variant in _day_counts.keys():
		if int((key as String).substr(prefix.length())) < p_day - 1:
			_day_counts.erase(key)

func serialize() -> Dictionary:
	return {
		"balance": balance,
		"lifetime_earned": lifetime_earned,
		"lifetime_spent": lifetime_spent,
		"ledger": ledger.duplicate(true),
		"rewarded": _rewarded.duplicate(),
		"day_counts": _day_counts.duplicate(),
		"owed": _owed.duplicate(true),
		"transactions": _spends.duplicate(true),
		"next_transaction_id": next_transaction_id,
		"released_keys": released_keys,
	}


# Falha fechada: não altera nada se qualquer parte estiver incoerente.
func restore(p_data: Dictionary, p_current_step: int = -1) -> bool:
	if not validate_state(p_data, p_current_step).is_empty():
		return false
	balance = int(p_data["balance"])
	lifetime_earned = int(p_data["lifetime_earned"])
	lifetime_spent = int(p_data["lifetime_spent"])
	_rewarded = (p_data["rewarded"] as Dictionary).duplicate()
	_day_counts = (p_data["day_counts"] as Dictionary).duplicate()
	_owed = (p_data.get("owed", []) as Array).duplicate(true)
	_spends = (p_data.get("transactions", []) as Array).duplicate(true)
	next_transaction_id = int(p_data.get("next_transaction_id", 1))
	released_keys = int(p_data.get("released_keys", 0))
	ledger.clear()
	for item: Dictionary in p_data["ledger"]:
		ledger.append(item.duplicate(true))
	return true

# Valida o dicionário de `serialize()` sem tocar no estado vivo; devolve "" quando
# coerente ou o código do primeiro defeito. `rewarded` e `day_counts` são
# obrigatórios: omiti-los reabriria recompensas já pagas e o teto diário.
# `p_current_step` >= 0 também rejeita registros do "futuro".
static func validate_state(p_data: Variant, p_current_step: int = -1) -> String:
	return InfluenceStateValidator.validate(p_data, p_current_step, limits())

func _log(p_kind: String, p_amount: int, p_reason: String, p_origin: String, p_step: int) -> void:
	ledger.append({
		"kind": p_kind,
		"amount": p_amount,
		"reason": p_reason,
		"origin": p_origin,
		"step": p_step,
		"balance": balance,
	})
	if ledger.size() > MAX_LEDGER:
		ledger.pop_front()
