extends RefCounted

# Pontos do mundo 3D usados pelo feedback. Usa so a API publica do renderer
# (`cell_size`, `ground_height`, `get_creature_visual_world_position`), entao
# a camada de feedback continua independente de como o terreno e desenhado.

const FALLBACK_SEA_LEVEL: float = -0.35
const GROUND_LIFT: float = 0.1
const BODY_LIFT: float = 0.55

static var _sea_level: float = NAN

# Ponto sobre o chao (ou sobre a agua) de uma posicao em unidades de grade.
static func ground_point(p_view: Object, p_grid: Vector2) -> Vector3:
	var cell_size: float = 2.0
	if p_view.get("cell_size") != null:
		cell_size = float(p_view.get("cell_size"))
	var height: float = maxf(float(p_view.call("ground_height", p_grid)), _sea(p_view))
	return Vector3(p_grid.x * cell_size, height + GROUND_LIFT, p_grid.y * cell_size)

static func _sea(p_view: Object) -> float:
	if is_nan(_sea_level):
		var constants: Dictionary = p_view.get_script().get_script_constant_map()
		_sea_level = float(constants.get("SEA_LEVEL", FALLBACK_SEA_LEVEL))
	return _sea_level

# Posicao visual atual da criatura (a que o jogador ve), ou o chao da posicao
# simulada quando o renderer ainda nao a conhece.
static func creature_point(p_view: Object, p_creature: Object) -> Vector3:
	var visual: Vector3 = p_view.call("get_creature_visual_world_position", int(p_creature.get("id")))
	if is_finite(visual.x) and is_finite(visual.y) and is_finite(visual.z):
		return visual
	return ground_point(p_view, p_creature.get("position"))

static func body_point(p_ground: Vector3) -> Vector3:
	return p_ground + Vector3(0.0, BODY_LIFT, 0.0)

static func cell_center(p_cell: Variant) -> Vector2:
	if p_cell is Array and (p_cell as Array).size() >= 2:
		return Vector2(float(p_cell[0]) + 0.5, float(p_cell[1]) + 0.5)
	if p_cell is Vector2i:
		return Vector2(float((p_cell as Vector2i).x) + 0.5, float((p_cell as Vector2i).y) + 0.5)
	return Vector2(-1.0, -1.0)
