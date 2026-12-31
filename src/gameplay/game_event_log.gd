extends RefCounted

const GameEvents = preload("res://src/gameplay/game_events.gd")
const PlainValues = preload("res://src/gameplay/persistence/plain_values.gd")

const MAX_EVENTS: int = 256
const EVENT_KEYS: Array = ["id", "step", "creature_id", "seq", "data"]

var events: Array[Dictionary] = []
var last_seq: int = 0
# Totais acumulados por id: sobrevivem à rotação do buffer circular, então
# objetivos como "2 sussurros" não se perdem depois de 256 eventos.
var totals: Dictionary = {}

# Anexa o evento e devolve a cópia registrada, já com `seq` crescente.
# Consumidores guardam o último `seq` lido e só processam eventos novos.
func append(p_event: Dictionary) -> Dictionary:
	last_seq += 1
	var stored: Dictionary = p_event.duplicate(true)
	stored["seq"] = last_seq
	events.append(stored)
	var key: String = str(stored.get("id", ""))
	totals[key] = int(totals.get(key, 0)) + 1
	if events.size() > MAX_EVENTS:
		events.pop_front()
	return stored

func record(
	p_id: StringName,
	p_step: int,
	p_creature_id: int = -1,
	p_data: Dictionary = {}
) -> Dictionary:
	return append(GameEvents.make(p_id, p_step, p_creature_id, p_data))

func since(p_seq: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for event: Dictionary in events:
		if int(event["seq"]) > p_seq:
			result.append(event)
	return result

func count(p_id: StringName) -> int:
	return int(totals.get(String(p_id), 0))

func serialize() -> Dictionary:
	return {"last_seq": last_seq, "events": events.duplicate(true), "totals": totals.duplicate()}

func restore(p_data: Dictionary, p_current_step: int = -1) -> bool:
	if not validate_state(p_data, p_current_step).is_empty():
		return false
	var restored: Array[Dictionary] = []
	for item: Dictionary in p_data["events"]:
		var event: Dictionary = item.duplicate(true)
		for key: String in ["seq", "step", "creature_id"]:
			event[key] = int(event[key])
		restored.append(event)
	var restored_totals: Dictionary = {}
	for key: Variant in (p_data["totals"] as Dictionary):
		restored_totals[str(key)] = int((p_data["totals"] as Dictionary)[key])
	events = restored
	totals = restored_totals
	last_seq = int(p_data["last_seq"])
	return true

# Valida o dicionário de `serialize()` sem tocar no estado vivo; devolve "" quando
# coerente ou o código do primeiro defeito. Cada `append` soma 1 em `last_seq` e
# em exatamente um total, então a soma dos totais tem de ser igual a `last_seq`.
static func validate_state(p_data: Variant, p_current_step: int = -1) -> String:
	if not p_data is Dictionary:
		return "events_not_dictionary"
	var data: Dictionary = p_data
	var missing: String = PlainValues.missing_key(data, ["events", "last_seq", "totals"])
	if not missing.is_empty():
		return "events_missing_" + missing
	if not data["events"] is Array or (data["events"] as Array).size() > MAX_EVENTS:
		return "events_invalid_list"
	if not PlainValues.is_int(data["last_seq"]) or not data["totals"] is Dictionary:
		return "events_invalid_counters"
	var counted: Dictionary = {}
	var previous_seq: int = 0
	for item: Variant in data["events"]:
		if not item is Dictionary or not PlainValues.missing_key(item, EVENT_KEYS).is_empty():
			return "events_invalid_entry"
		var event: Dictionary = item
		if typeof(event["id"]) != TYPE_STRING or not GameEvents.is_known(StringName(event["id"])):
			return "events_unknown_id"
		if (
			not PlainValues.is_int(event["seq"], previous_seq + 1)
			or not PlainValues.is_int(event["step"])
			or not PlainValues.is_int(event["creature_id"], -1)
			or not event["data"] is Dictionary
		):
			return "events_invalid_entry"
		if p_current_step >= 0 and int(event["step"]) > p_current_step:
			return "events_in_future"
		previous_seq = int(event["seq"])
		counted[event["id"]] = int(counted.get(event["id"], 0)) + 1
	var last: int = int(data["last_seq"])
	if last < previous_seq:
		return "events_last_seq_behind"
	var total_sum: int = 0
	for key: Variant in (data["totals"] as Dictionary):
		var amount: Variant = (data["totals"] as Dictionary)[key]
		if typeof(key) != TYPE_STRING or not GameEvents.is_known(StringName(key)):
			return "events_unknown_total_id"
		if not PlainValues.is_int(amount):
			return "events_invalid_total"
		total_sum += int(amount)
	for key: String in counted:
		if int((data["totals"] as Dictionary).get(key, 0)) < int(counted[key]):
			return "events_total_below_retained"
	if total_sum != last:
		return "events_totals_mismatch"
	return ""
