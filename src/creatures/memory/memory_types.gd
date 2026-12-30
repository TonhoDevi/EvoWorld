class_name MemoryTypes
extends RefCounted

enum MemoryKind {
	FOOD = 0,
	WATER = 1,
	SHELTER = 2,
	DANGER = 3,
	MATE = 4,
	FAMILY = 5,
	FRIENDLY = 6,
	HOSTILE = 7,
}

const KIND_COUNT: int = 8
const KIND_NAMES: Array[StringName] = [
	&"food",
	&"water",
	&"shelter",
	&"danger",
	&"mate",
	&"family",
	&"friendly",
	&"hostile",
]

static func is_valid_kind(p_value: int) -> bool:
	return p_value >= MemoryKind.FOOD and p_value < KIND_COUNT

static func kind_name(p_kind: int) -> StringName:
	if not is_valid_kind(p_kind):
		return &""
	return KIND_NAMES[p_kind]

static func kind_from_name(p_value: StringName) -> int:
	for kind_id in range(KIND_COUNT):
		if KIND_NAMES[kind_id] == p_value:
			return kind_id
	return -1

static func is_hazard_kind(p_kind: int) -> bool:
	return p_kind == MemoryKind.DANGER or p_kind == MemoryKind.HOSTILE

static func is_valid_position(p_position: Vector2) -> bool:
	return is_finite(p_position.x) and is_finite(p_position.y)

static func clamp_unit(p_value: float) -> float:
	if is_nan(p_value):
		return 0.0
	if is_inf(p_value):
		return 1.0 if p_value > 0.0 else 0.0
	return clampf(p_value, 0.0, 1.0)

static func finite_non_negative(p_value: float, p_fallback: float = 0.0) -> float:
	if not is_finite(p_value):
		return maxf(p_fallback, 0.0)
	return maxf(p_value, 0.0)
