class_name SaveCodec
extends RefCounted

const SaveStateScript = preload("res://src/save/save_state.gd")
const SaveConfigScript = preload("res://src/config/save_config.gd")
const LIFE_FLOATS: Array[String] = [
	"ancestral_distance", "food_obtained", "water_obtained", "movement_energy", "distance_travelled",
]

var _state: SaveState = SaveStateScript.new()

func encode(p_core: Variant) -> Dictionary:
	return _state.capture(p_core)

func decode(p_core: Variant, p_data: Dictionary) -> bool:
	return _state.restore(p_core, p_data)

func capture_state(p_core: Variant) -> Dictionary:
	return encode(p_core)

func apply_state(p_core: Variant, p_data: Dictionary) -> bool:
	return decode(p_core, p_data)

func create_core(p_data: Dictionary) -> Variant:
	return _state.create_core(p_data)

func get_last_error() -> String:
	return _state.get_last_error()

# Godot's JSON parser can round even full-precision decimals by one ULP. Keep
# readable numbers and an exact binary64 copy for divergence and life metrics.
static func encode_json(data: Dictionary) -> String:
	var slots: Array = _evolution_slots(data)
	if slots.is_empty():
		return JSON.stringify(data, "", true, true)
	var bits := PackedByteArray()
	bits.resize(slots.size() * 8)
	for i in range(slots.size()):
		var slot: Array = slots[i]
		bits.encode_double(i * 8, float(slot[0][slot[1]]))
	var payload: Dictionary = data.duplicate()
	payload["evolution_f64"] = bits.hex_encode()
	return JSON.stringify(payload, "", true, true)

static func restore_json_precision(data: Dictionary) -> bool:
	if not data.has("evolution_f64"):
		return true
	var text: Variant = data["evolution_f64"]
	var slots: Array = _evolution_slots(data)
	if (
		not text is String or slots.is_empty() or text.length() != slots.size() * 16
		or text.begins_with("-") or text.begins_with("+") or not text.is_valid_hex_number()
	):
		return false
	var bits: PackedByteArray = text.hex_decode()
	for i in range(slots.size()):
		var slot: Array = slots[i]
		var value: float = bits.decode_double(i * 8)
		var decimal: float = float(slot[0][slot[1]])
		if not is_finite(value) or not is_finite(decimal) or absf(value - decimal) > maxf(absf(value), 1.0) * 1e-14:
			return false
		slot[0][slot[1]] = value
	data.erase("evolution_f64")
	return true

static func _evolution_slots(data: Dictionary) -> Array:
	var slots: Array = []
	if (
		data.get("format") != SaveConfigScript.SAVE_FORMAT
		or int(data.get("version", 0)) != SaveConfigScript.CURRENT_VERSION
	):
		return slots
	var system: Variant = data.get("creatures")
	if not system is Dictionary or not system.get("creatures") is Array:
		return slots
	for record: Variant in system["creatures"]:
		if record is Dictionary:
			for key: String in LIFE_FLOATS:
				if record.get(key) is float or record.get(key) is int:
					slots.append([record, key])
	if system.get("lineages") is Dictionary:
		_collect_lineage_numbers(system["lineages"], slots)
	return slots

static func _collect_lineage_numbers(container: Variant, slots: Array) -> void:
	var keys: Array
	if container is Dictionary:
		keys = container.keys()
		keys.sort()
	else:
		keys = range(container.size())
	for key: Variant in keys:
		var value: Variant = container[key]
		if value is Dictionary or value is Array:
			_collect_lineage_numbers(value, slots)
		elif value is float or value is int:
			slots.append([container, key])
