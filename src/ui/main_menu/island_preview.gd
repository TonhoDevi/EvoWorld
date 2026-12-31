extends Control

# Prévia da receita de ilha escolhida: silhueta, lagos, criaturas iniciais e seis
# medidores qualitativos. Só desenha dados de `WorldRecipe`; não gera o mundo.

const WorldRecipe = preload("res://src/world/world_recipe.gd")

const LAND_COLORS: Dictionary = {
	"temperate": Color("2c7a4f"),
	"tropical": Color("2f9a52"),
	"savanna": Color("b39a45"),
	"boreal": Color("5c8a78"),
	"desert": Color("c79a5d"),
}
const WATER_COLOR: Color = Color("2a8fb8")
const METERS: Array[Array] = [
	["temperature", "Temperatura"],
	["humidity", "Umidade"],
	["relief", "Relevo"],
	["water", "Água"],
	["food", "Alimento"],
	["shelter", "Abrigo"],
]
const ISLAND_HEIGHT: float = 128.0
const ROW_HEIGHT: float = 22.0
const PIPS: int = 5

var recipe: String = WorldRecipe.DEFAULT_ID
var population: int = 24
var seed_value: int = 4242

func _init() -> void:
	name = "IslandPreview"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(280.0, ISLAND_HEIGHT + ROW_HEIGHT * METERS.size() + 14.0)

func configure(p_recipe: String, p_population: int, p_seed: int) -> void:
	recipe = WorldRecipe.normalize(p_recipe)
	population = p_population
	seed_value = p_seed
	queue_redraw()

func _draw() -> void:
	_draw_island()
	_draw_meters()

func _draw_island() -> void:
	var center := Vector2(size.x * 0.5, ISLAND_HEIGHT * 0.5 + 2.0)
	var rx := minf(size.x * 0.46, 124.0)
	var ry := ISLAND_HEIGHT * 0.44
	var outline := PackedVector2Array([
		center + Vector2(0.0, -ry), center + Vector2(rx, 0.0),
		center + Vector2(0.0, ry), center + Vector2(-rx, 0.0),
	])
	draw_colored_polygon(outline, LAND_COLORS.get(recipe, LAND_COLORS["temperate"]))
	var lakes := clampi(int(WorldRecipe.resolve(recipe).get("lake_count", 2)), 0, 6)
	for index in range(lakes):
		var lake := center + Vector2(
			(float(posmod(index * 53 + 17, 100)) / 100.0 - 0.5) * rx * 1.0,
			(float(posmod(index * 37 + 11, 100)) / 100.0 - 0.5) * ry * 0.9
		)
		draw_circle(lake, 4.0 + float(index % 3) * 2.0, WATER_COLOR)
	for index in range(mini(population, 18)):
		var fx := float(posmod(seed_value + index * 37, 997)) / 997.0
		var fy := float(posmod(seed_value * 3 + index * 61, 991)) / 991.0
		var dot := center + Vector2((fx - 0.5) * rx * 1.2, (fy - 0.5) * ry * 1.2)
		if absf(dot.x - center.x) / rx + absf(dot.y - center.y) / ry <= 0.8:
			draw_circle(dot, 2.6, Color("ffd77f"))
	var closed := outline.duplicate()
	closed.append(outline[0])
	draw_polyline(closed, Color("9befd4", 0.7), 1.5, true)

func _draw_meters() -> void:
	var font := get_theme_default_font()
	var font_size := maxi(get_theme_default_font_size() - 3, 12)
	var levels := WorldRecipe.summary(recipe)
	for row in range(METERS.size()):
		var y := ISLAND_HEIGHT + 12.0 + ROW_HEIGHT * float(row)
		draw_string(font, Vector2(0.0, y + 14.0), METERS[row][1], HORIZONTAL_ALIGNMENT_LEFT, 110.0, font_size, Color("b3c9ca"))
		var filled := clampi(int(levels.get(METERS[row][0], 0)) + 1, 1, PIPS)
		for pip in range(PIPS):
			var rect := Rect2(116.0 + float(pip) * 30.0, y + 2.0, 24.0, 12.0)
			draw_rect(rect, Color("9befd4") if pip < filled else Color("1c4249"))
