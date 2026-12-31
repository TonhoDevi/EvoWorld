extends RefCounted

const PlainValues = preload("res://src/gameplay/persistence/plain_values.gd")

# Valida o dicionário de `InfluenceSystem.serialize()` sem tocar no estado vivo;
# devolve "" quando coerente ou o código do primeiro defeito. Os limites chegam
# por `p_limits` (ver `InfluenceSystem.limits()`) para evitar preload cíclico.
#
# `rewarded`, `day_counts` e `ledger` são obrigatórios: omiti-los reabriria
# recompensas já pagas e o teto diário. `owed`, `transactions`,
# `next_transaction_id` e `released_keys` são opcionais (saves anteriores).
# `p_current_step >= 0` também rejeita registros do "futuro".

const REQUIRED_KEYS: Array = ["balance", "lifetime_earned", "lifetime_spent", "ledger", "rewarded", "day_counts"]
const LEDGER_KEYS: Array = ["kind", "amount", "reason", "origin", "step", "balance"]
const LEDGER_KINDS: Array = ["gain", "spend", "refund"]
const OWED_KEYS: Array = ["source", "key", "remaining"]
const TRANSACTION_KEYS: Array = ["id", "amount", "remaining", "origin"]
const MAX_KEY_LENGTH: int = 96

static func validate(p_data: Variant, p_current_step: int, p_limits: Dictionary) -> String:
	if not p_data is Dictionary:
		return "influence_not_dictionary"
	var data: Dictionary = p_data
	var missing: String = PlainValues.missing_key(data, REQUIRED_KEYS)
	if not missing.is_empty():
		return "influence_missing_" + missing
	var max_balance: int = int(p_limits["max_balance"])
	if (
		not PlainValues.is_int(data["balance"], 0, max_balance)
		or not PlainValues.is_int(data["lifetime_earned"])
		or not PlainValues.is_int(data["lifetime_spent"])
	):
		return "influence_invalid_counter"
	var current: int = int(data["balance"])
	var earned: int = int(data["lifetime_earned"])
	var spent: int = int(data["lifetime_spent"])
	if earned - spent != current:
		return "influence_balance_mismatch"
	var owed_total: Array[int] = [0]
	var error: String = _validate_owed(data.get("owed", []), p_limits, owed_total)
	if not error.is_empty():
		return error
	error = _validate_transactions(data, spent, p_limits)
	if not error.is_empty():
		return error
	error = _validate_rewards(data, earned, owed_total[0], p_current_step, p_limits)
	if not error.is_empty():
		return error
	return _validate_ledger(data["ledger"], current, earned, spent, p_current_step, p_limits)

# Cada chave queimada rendeu (pago + devido) entre 1 e a maior recompensa. Chaves
# esquecidas ou compactadas continuam contadas em `released_keys`.
static func _validate_rewards(
	p_data: Dictionary,
	p_earned: int,
	p_owed: int,
	p_step: int,
	p_limits: Dictionary
) -> String:
	var rewarded: Variant = p_data["rewarded"]
	var days: Variant = p_data["day_counts"]
	if not rewarded is Dictionary or not days is Dictionary:
		return "influence_invalid_rewards"
	var reward_map: Dictionary = rewarded
	var day_map: Dictionary = days
	if reward_map.size() > int(p_limits["max_keys"]) or day_map.size() > int(p_limits["max_keys"]):
		return "influence_too_many_rewarded_keys"
	var released: Variant = p_data.get("released_keys", 0)
	if not PlainValues.is_int(released):
		return "influence_invalid_released_keys"
	for key: Variant in reward_map:
		if not PlainValues.is_string(key, MAX_KEY_LENGTH) or not _has_source_prefix(key, p_limits):
			return "influence_invalid_reward_key"
		if not PlainValues.is_int(reward_map[key]) or (p_step >= 0 and int(reward_map[key]) > p_step):
			return "influence_invalid_reward_step"
	var burned: int = reward_map.size() + int(released)
	var max_reward: int = int(p_limits["max_reward"])
	if burned > p_earned + p_owed or p_earned + p_owed > burned * max_reward:
		return "influence_rewards_mismatch"
	var first_prefix: String = str(p_limits["first_source"]) + ":"
	var counted: int = 0
	for key: Variant in day_map:
		if not PlainValues.is_string(key, MAX_KEY_LENGTH) or not (key as String).begins_with(first_prefix):
			return "influence_invalid_day_key"
		var day_text: String = (key as String).substr(first_prefix.length())
		if not day_text.is_valid_int() or int(day_text) < 0:
			return "influence_invalid_day_key"
		if not PlainValues.is_int(day_map[key], 1, int(p_limits["day_cap"])):
			return "influence_invalid_day_count"
		counted += int(day_map[key])
	if counted > burned:
		return "influence_day_counts_mismatch"
	return ""

static func _validate_owed(p_owed: Variant, p_limits: Dictionary, p_total: Array[int]) -> String:
	if not p_owed is Array or (p_owed as Array).size() > int(p_limits["max_owed"]):
		return "influence_invalid_owed"
	var total: int = 0
	for item: Variant in p_owed:
		if not item is Dictionary or not PlainValues.missing_key(item, OWED_KEYS).is_empty():
			return "influence_invalid_owed"
		var row: Dictionary = item
		if (
			not PlainValues.is_string(row["source"], MAX_KEY_LENGTH)
			or not (row["source"] as String) in (p_limits["sources"] as Array)
			or not PlainValues.is_string(row["key"], MAX_KEY_LENGTH)
			or (row["key"] as String).is_empty()
			or not PlainValues.is_int(row["remaining"], 1, int(p_limits["max_reward"]))
		):
			return "influence_invalid_owed"
		total += int(row["remaining"])
	p_total[0] = total
	return ""

# Só o que ainda é reembolsável precisa caber no gasto líquido.
static func _validate_transactions(p_data: Dictionary, p_spent: int, p_limits: Dictionary) -> String:
	var rows: Variant = p_data.get("transactions", [])
	if not rows is Array or (rows as Array).size() > int(p_limits["max_transactions"]):
		return "influence_invalid_transactions"
	var max_balance: int = int(p_limits["max_balance"])
	var previous_id: int = 0
	var refundable: int = 0
	for item: Variant in rows:
		if not item is Dictionary or not PlainValues.missing_key(item, TRANSACTION_KEYS).is_empty():
			return "influence_invalid_transactions"
		var row: Dictionary = item
		if (
			not PlainValues.is_int(row["id"], previous_id + 1)
			or not PlainValues.is_int(row["amount"], 1, max_balance)
			or not PlainValues.is_int(row["remaining"], 0, int(row["amount"]))
			or not PlainValues.is_string(row["origin"], MAX_KEY_LENGTH)
		):
			return "influence_invalid_transactions"
		previous_id = int(row["id"])
		refundable += int(row["remaining"])
	if not PlainValues.is_int(p_data.get("next_transaction_id", previous_id + 1), previous_id + 1):
		return "influence_invalid_transactions"
	if refundable > p_spent:
		return "influence_transactions_mismatch"
	return ""

static func _has_source_prefix(p_key: String, p_limits: Dictionary) -> bool:
	for source_key: Variant in (p_limits["sources"] as Array):
		if p_key.begins_with(str(source_key) + ":") and p_key.length() > str(source_key).length() + 1:
			return true
	return false

# `_log` grava o saldo depois da mutação: as linhas formam uma cadeia contínua
# que termina no saldo atual. Com o buffer cheio a cauda pode ter sido rotacionada,
# então a soma por tipo só é exigida quando nada foi descartado.
static func _validate_ledger(
	p_ledger: Variant,
	p_current: int,
	p_earned: int,
	p_spent: int,
	p_step: int,
	p_limits: Dictionary
) -> String:
	if not p_ledger is Array:
		return "influence_invalid_ledger"
	var rows: Array = p_ledger
	var max_ledger: int = int(p_limits["max_ledger"])
	var max_balance: int = int(p_limits["max_balance"])
	if rows.size() > max_ledger:
		return "influence_ledger_too_long"
	var gained: int = 0
	var paid: int = 0
	var returned: int = 0
	var previous_balance: int = -1
	var previous_step: int = 0
	for item: Variant in rows:
		if not item is Dictionary or not PlainValues.missing_key(item, LEDGER_KEYS).is_empty():
			return "influence_invalid_ledger_entry"
		var row: Dictionary = item
		if typeof(row["kind"]) != TYPE_STRING or not row["kind"] in LEDGER_KINDS:
			return "influence_invalid_ledger_kind"
		if (
			not PlainValues.is_int(row["amount"], 1, max_balance)
			or not PlainValues.is_int(row["balance"], 0, max_balance)
			or not PlainValues.is_int(row["step"], previous_step)
			or not PlainValues.is_string(row["reason"], MAX_KEY_LENGTH)
			or not PlainValues.is_string(row["origin"], MAX_KEY_LENGTH)
		):
			return "influence_invalid_ledger_entry"
		if p_step >= 0 and int(row["step"]) > p_step:
			return "influence_ledger_in_future"
		var amount: int = int(row["amount"])
		var delta: int = -amount if row["kind"] == "spend" else amount
		var expected_before: int = int(row["balance"]) - delta
		if (previous_balance >= 0 and expected_before != previous_balance) or expected_before < 0:
			return "influence_ledger_chain_broken"
		if previous_balance < 0 and rows.size() < max_ledger and expected_before != 0:
			return "influence_ledger_chain_broken"
		match row["kind"]:
			"gain":
				gained += amount
			"spend":
				paid += amount
			_:
				returned += amount
		previous_balance = int(row["balance"])
		previous_step = int(row["step"])
	if previous_balance >= 0 and previous_balance != p_current:
		return "influence_ledger_balance_mismatch"
	if rows.size() < max_ledger and (gained != p_earned or paid - returned != p_spent):
		return "influence_ledger_totals_mismatch"
	return ""
