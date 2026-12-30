class_name SeededRandom
extends RefCounted

var state: int = 1

func _init(p_seed: int = 1) -> void:
	reseed(p_seed)

func reseed(p_seed: int) -> void:
	state = p_seed & 0x7FFFFFFF
	if state == 0:
		state = 1

func next_u32() -> int:
	state = (1103515245 * state + 12345) & 0x7FFFFFFF
	return state

func randi() -> int:
	return next_u32()

func randi_range(p_minimum: int, p_maximum: int) -> int:
	var minimum: int = mini(p_minimum, p_maximum)
	var maximum: int = maxi(p_minimum, p_maximum)
	if minimum == maximum:
		return minimum
	var span: int = maximum - minimum + 1
	return minimum + (next_u32() % span)

func randf() -> float:
	return float(next_u32()) / 2147483647.0

func randf_range(p_minimum: float, p_maximum: float) -> float:
	var minimum: float = minf(p_minimum, p_maximum)
	var maximum: float = maxf(p_minimum, p_maximum)
	return minimum + (maximum - minimum) * self.randf()
