extends RefCounted

# Ferramentas compartilhadas pelas etapas de geração de terreno.

static func noise(p_seed: int, p_frequency: float) -> FastNoiseLite:
	var field := FastNoiseLite.new()
	field.seed = p_seed & 0x7FFFFFFF
	field.frequency = p_frequency
	field.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	field.fractal_type = FastNoiseLite.FRACTAL_FBM
	field.fractal_octaves = 3
	field.fractal_gain = 0.42
	return field

# Two cardinal passes propagate the lowest allowed upper bound from each cell.
# With unit steps and zeroes at sea this also gives distance to the coast.
static func limit_steps(p_values: PackedFloat32Array, p_width: int, p_step: float) -> void:
	for i in range(p_values.size()):
		if i % p_width > 0:
			p_values[i] = minf(p_values[i], p_values[i - 1] + p_step)
		if i >= p_width:
			p_values[i] = minf(p_values[i], p_values[i - p_width] + p_step)
	for i in range(p_values.size() - 1, -1, -1):
		if i % p_width < p_width - 1:
			p_values[i] = minf(p_values[i], p_values[i + 1] + p_step)
		if i + p_width < p_values.size():
			p_values[i] = minf(p_values[i], p_values[i + p_width] + p_step)
