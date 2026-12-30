class_name PlaceFamiliarity
extends RefCounted

const STATE_SCHEMA: int = 1
const DEFAULT_CELL_SIZE: float = 1.0
const DEFAULT_MAX_RECORDS: int = 32
const MAX_CONFIGURED_RECORDS: int = 256
const DEFAULT_GAIN_PER_SUCCESS: float = 0.35
const MAX_SUCCESS_VALUE: float = 16.0
const DEFAULT_DECAY_PER_SECOND: float = 0.0125

var owner_id: int = 0
var cell_size: float = DEFAULT_CELL_SIZE
var max_records: int = DEFAULT_MAX_RECORDS
var _records: Dictionary = {}


func _init(
	p_owner_id: int = 0,
	p_cell_size: float = DEFAULT_CELL_SIZE,
	p_max_records: int = DEFAULT_MAX_RECORDS
) -> void:
	owner_id = maxi(p_owner_id, 0)
	cell_size = (
		p_cell_size
		if is_finite(p_cell_size) and p_cell_size > 0.0
		else DEFAULT_CELL_SIZE
	)
	max_records = clampi(p_max_records, 1, MAX_CONFIGURED_RECORDS)


func record_successful_visit(
	p_position: Vector2,
	p_success: float = 1.0,
	p_simulation_time: float = 0.0
) -> bool:
	if not _is_valid_input(p_position, p_success, p_simulation_time):
		return false

	var gain: float = minf(p_success, MAX_SUCCESS_VALUE)
	var cell: Vector2i = get_cell_at(p_position)
	var record: Dictionary = _records.get(cell, {}) as Dictionary
	var previous_value: float = float(record.get("value", 0.0))
	var rise: float = clampf(
		DEFAULT_GAIN_PER_SUCCESS * gain,
		0.0,
		1.0
	)
	record["value"] = clampf(
		previous_value + (1.0 - previous_value) * rise,
		0.0,
		1.0
	)
	record["last_update"] = p_simulation_time
	record["visits"] = maxi(int(record.get("visits", 0)), 0) + 1
	record["successful_value"] = (
		maxf(float(record.get("successful_value", 0.0)), 0.0) + gain
	)
	_records[cell] = record
	_trim_to_limit()
	return true


func familiarity_at(p_position: Vector2) -> float:
	if not _is_finite_position(p_position):
		return 0.0
	var record: Dictionary = _records.get(get_cell_at(p_position), {}) as Dictionary
	var value: float = float(record.get("value", 0.0))
	return clampf(value, 0.0, 1.0) if is_finite(value) else 0.0


func get_familiarity(p_position: Vector2) -> float:
	return familiarity_at(p_position)


func get_record_count() -> int:
	return _records.size()


func has_record_at(p_position: Vector2) -> bool:
	return _is_finite_position(p_position) and _records.has(get_cell_at(p_position))


func get_cell_at(p_position: Vector2) -> Vector2i:
	return Vector2i(
		floori(p_position.x / cell_size),
		floori(p_position.y / cell_size)
	)


func decay(
	p_delta: float,
	p_decay_per_second: float = DEFAULT_DECAY_PER_SECOND
) -> int:
	if (
		not is_finite(p_delta)
		or p_delta < 0.0
		or not is_finite(p_decay_per_second)
		or p_decay_per_second < 0.0
		or _records.is_empty()
	):
		return 0

	var amount: float = p_decay_per_second * p_delta
	if amount <= 0.0:
		return 0

	var cells: Array[Vector2i] = _sorted_cells()
	var processed: int = 0
	for cell: Vector2i in cells:
		var record: Dictionary = _records.get(cell, {}) as Dictionary
		var value: float = maxf(float(record.get("value", 0.0)) - amount, 0.0)
		record["value"] = value
		processed += 1
		if value <= 0.0000001:
			_records.erase(cell)
		else:
			_records[cell] = record
	return processed


func advance(
	p_delta: float,
	p_decay_per_second: float = DEFAULT_DECAY_PER_SECOND
) -> int:
	return decay(p_delta, p_decay_per_second)


func get_cells() -> Array[Vector2i]:
	return _sorted_cells()


func capture_state() -> Dictionary:
	var records: Array = []
	for cell: Vector2i in _sorted_cells():
		var record: Dictionary = _records[cell] as Dictionary
		records.append(
			{
				"cell": [cell.x, cell.y],
				"value": float(record.get("value", 0.0)),
				"last_update": float(record.get("last_update", 0.0)),
				"visits": maxi(int(record.get("visits", 0)), 0),
				"successful_value": maxf(
					float(record.get("successful_value", 0.0)),
					0.0
				),
			}
		)
	return {
		"schema": STATE_SCHEMA,
		"owner_id": owner_id,
		"cell_size": cell_size,
		"max_records": max_records,
		"records": records,
	}


func capture_data() -> Dictionary:
	return capture_state()


func to_dictionary() -> Dictionary:
	return capture_state()


func restore_state(p_data: Dictionary) -> bool:
	if int(p_data.get("schema", 0)) != STATE_SCHEMA:
		return false

	var restored_owner_id: int = int(p_data.get("owner_id", -1))
	var restored_cell_size: float = float(p_data.get("cell_size", 0.0))
	var restored_max_records: int = int(p_data.get("max_records", 0))
	var raw_records: Variant = p_data.get("records", null)
	if (
		restored_owner_id < 0
		or not is_finite(restored_cell_size)
		or restored_cell_size <= 0.0
		or restored_max_records < 1
		or restored_max_records > MAX_CONFIGURED_RECORDS
		or typeof(raw_records) != TYPE_ARRAY
	):
		return false

	var records: Dictionary = {}
	var seen_cells: Dictionary = {}
	for raw_value: Variant in raw_records as Array:
		if typeof(raw_value) != TYPE_DICTIONARY:
			return false
		var raw_record: Dictionary = raw_value
		var raw_cell: Variant = raw_record.get("cell", null)
		var value: float = float(raw_record.get("value", NAN))
		var last_update: float = float(raw_record.get("last_update", NAN))
		var visits: int = int(raw_record.get("visits", -1))
		var successful_value: float = float(
			raw_record.get("successful_value", NAN)
		)
		var cell: Vector2i = _parse_cell(raw_cell)
		if (
			cell == Vector2i(0x7FFFFFFF, 0x7FFFFFFF)
			or seen_cells.has(cell)
			or not is_finite(value)
			or value < 0.0
			or value > 1.0
			or not is_finite(last_update)
			or last_update < 0.0
			or visits < 0
			or not is_finite(successful_value)
			or successful_value < 0.0
		):
			return false
		seen_cells[cell] = true
		records[cell] = {
			"value": value,
			"last_update": last_update,
			"visits": visits,
			"successful_value": successful_value,
		}

	owner_id = restored_owner_id
	cell_size = restored_cell_size
	max_records = restored_max_records
	_records = records
	_trim_to_limit()
	return true


func restore_data(p_data: Dictionary) -> bool:
	return restore_state(p_data)


func clear() -> void:
	_records.clear()


func _is_valid_input(
	p_position: Vector2,
	p_success: float,
	p_simulation_time: float
) -> bool:
	return (
		_is_finite_position(p_position)
		and is_finite(p_success)
		and p_success > 0.0
		and is_finite(p_simulation_time)
		and p_simulation_time >= 0.0
	)


func _is_finite_position(p_position: Vector2) -> bool:
	return is_finite(p_position.x) and is_finite(p_position.y)


func _trim_to_limit() -> void:
	while _records.size() > max_records:
		var cells: Array[Vector2i] = _sorted_cells()
		cells.sort_custom(_eviction_before)
		_records.erase(cells[0])


func _eviction_before(p_left: Vector2i, p_right: Vector2i) -> bool:
	var left: Dictionary = _records[p_left] as Dictionary
	var right: Dictionary = _records[p_right] as Dictionary
	var left_value: float = float(left.get("value", 0.0))
	var right_value: float = float(right.get("value", 0.0))
	if not is_equal_approx(left_value, right_value):
		return left_value < right_value

	var left_update: float = float(left.get("last_update", 0.0))
	var right_update: float = float(right.get("last_update", 0.0))
	if not is_equal_approx(left_update, right_update):
		return left_update < right_update
	return _cell_before(p_left, p_right)


func _sorted_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for raw_cell: Variant in _records.keys():
		if raw_cell is Vector2i:
			cells.append(raw_cell as Vector2i)
	cells.sort_custom(_cell_before)
	return cells


func _cell_before(p_left: Vector2i, p_right: Vector2i) -> bool:
	if p_left.x != p_right.x:
		return p_left.x < p_right.x
	return p_left.y < p_right.y


func _parse_cell(p_raw: Variant) -> Vector2i:
	if typeof(p_raw) != TYPE_ARRAY:
		return Vector2i(0x7FFFFFFF, 0x7FFFFFFF)
	var values: Array = p_raw
	if values.size() != 2:
		return Vector2i(0x7FFFFFFF, 0x7FFFFFFF)
	return Vector2i(int(values[0]), int(values[1]))
