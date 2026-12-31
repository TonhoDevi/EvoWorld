extends RefCounted

# Ruído de valor determinístico por posição. Só estética: nunca alimenta regras da simulação.


static func hash_unit(p_seed: int, p_x: int, p_y: int, p_salt: int) -> float:
	var value: int = (p_seed & 0x7FFFFFFF) ^ p_salt
	value = (value ^ ((p_x * 374761393) & 0x7FFFFFFF)) & 0x7FFFFFFF
	value = (value ^ ((p_y * 668265263) & 0x7FFFFFFF)) & 0x7FFFFFFF
	value = ((value * 1274126177) + 0x5F356495) & 0x7FFFFFFF
	value = (value ^ (value >> 16)) & 0x7FFFFFFF
	return float(value) / 2147483647.0


static func smooth_noise2d(p_seed: int, p_x: float, p_y: float, p_salt: int) -> float:
	var x0: int = floori(p_x)
	var y0: int = floori(p_y)
	var tx: float = p_x - float(x0)
	var ty: float = p_y - float(y0)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)

	var top_left: float = hash_unit(p_seed, x0, y0, p_salt)
	var top_right: float = hash_unit(p_seed, x0 + 1, y0, p_salt)
	var bottom_left: float = hash_unit(p_seed, x0, y0 + 1, p_salt)
	var bottom_right: float = hash_unit(p_seed, x0 + 1, y0 + 1, p_salt)
	var top: float = lerpf(top_left, top_right, tx)
	var bottom: float = lerpf(bottom_left, bottom_right, tx)
	return lerpf(top, bottom, ty)


## Soma de oitavas de ruído suave, normalizada em 0..1.
static func fbm2d(
	p_seed: int,
	p_x: float,
	p_y: float,
	p_salt: int,
	p_octaves: int = 3
) -> float:
	var total: float = 0.0
	var amplitude: float = 0.5
	var norm: float = 0.0
	var frequency: float = 1.0
	for octave: int in range(p_octaves):
		total += amplitude * smooth_noise2d(
			p_seed, p_x * frequency, p_y * frequency, p_salt + octave * 7919
		)
		norm += amplitude
		amplitude *= 0.5
		frequency *= 2.03
	return total / maxf(norm, 0.0001)
