extends RefCounted

const DefinitionsScript = preload(
	"res://src/ui/neural_lab/snapshot/snapshot_definitions.gd"
)

static func format_number(p_value: Variant, p_decimals: int = 2) -> String:
	if not is_finite_number(p_value):
		return DefinitionsScript.NO_OBSERVATION
	var decimals: int = clampi(p_decimals, 0, 4)
	var format: String = "%." + str(decimals) + "f"
	return format % float(p_value)

static func is_finite_number(p_value: Variant) -> bool:
	if not (p_value is int or p_value is float):
		return false
	return is_finite(float(p_value))

static func finite_or_null(p_value: Variant) -> Variant:
	return float(p_value) if is_finite_number(p_value) else null

static func dictionary_value(p_value: Variant) -> Dictionary:
	return p_value as Dictionary if p_value is Dictionary else {}

static func trace_value(
	p_trace: Dictionary,
	p_nested: Dictionary,
	p_key: String,
	p_default: Variant
) -> Variant:
	if p_nested.has(p_key):
		return p_nested[p_key]
	return p_trace.get(p_key, p_default)

static func string_array(p_raw: Variant) -> Array:
	var result: Array = []
	if not p_raw is Array:
		return result
	for item: Variant in p_raw as Array:
		var text: String = str(item).strip_edges()
		if not text.is_empty():
			result.append(text)
	return result

static func number_array(p_raw: Variant) -> Array:
	var result: Array = []
	if not p_raw is Array:
		return result
	for value: Variant in p_raw as Array:
		if is_finite_number(value):
			result.append(float(value))
	return result

static func null_array(p_size: int) -> Array:
	var result: Array = []
	result.resize(p_size)
	result.fill(null)
	return result

static func copy_float_array(
	p_source: PackedFloat32Array,
	p_expected_size: int
) -> Array:
	var result: Array = null_array(p_expected_size)
	for index in range(mini(p_source.size(), p_expected_size)):
		result[index] = finite_or_null(p_source[index])
	return result

static func normalize_numeric_array(
	p_raw: Variant,
	p_expected_size: int
) -> Array:
	var raw: Array = p_raw as Array if p_raw is Array else []
	var result: Array = []
	result.resize(p_expected_size)
	result.fill(null)
	for index in range(mini(raw.size(), p_expected_size)):
		if is_finite_number(raw[index]):
			result[index] = float(raw[index])
	return result

static func append_dictionary(p_raw: Variant, p_item: Dictionary) -> Array:
	var result: Array = (
		(p_raw as Array).duplicate(true)
		if p_raw is Array
		else []
	)
	result.append(p_item)
	return result

static func position_to_array(p_raw: Variant) -> Variant:
	if p_raw is Vector2:
		var position: Vector2 = p_raw
		return [position.x, position.y] \
			if is_finite(position.x) and is_finite(position.y) \
			else null
	if p_raw is Vector2i:
		var position_i: Vector2i = p_raw
		return [position_i.x, position_i.y]
	if p_raw is Array:
		var coordinates: Array = p_raw
		if (
			coordinates.size() == 2
			and is_finite_number(coordinates[0])
			and is_finite_number(coordinates[1])
		):
			return [float(coordinates[0]), float(coordinates[1])]
	return null
