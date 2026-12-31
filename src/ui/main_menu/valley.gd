extends Control

# Ilustração fixa: não depende de uma seed, do relógio ou de um mundo carregado.
func _draw() -> void:
	var horizon := size.y * 0.59
	var sky := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, horizon), Vector2(0, horizon)])
	draw_polygon(sky, PackedColorArray([Color("061424"), Color("081b29"), Color("437777"), Color("4e9488")]))
	for index in range(48):
		var point := Vector2((index * 37 % 103) / 103.0, (index * index * 3 % 53) / 145.0)
		draw_circle(size * point, 0.8 + index % 2 * 0.5, Color("e1fff579"))

	var sun := size * Vector2(0.423, 0.462)
	for ring in [0.21, 0.16, 0.12, 0.097]:
		draw_circle(sun, size.y * ring, Color("ffdc9011"))
	draw_circle(sun, size.y * 0.078, Color("ffe1a1"), true, -1, true)
	_land([0,0.47, 0.13,0.406, 0.236,0.52, 0.34,0.44, 0.47,0.55, 0.58,0.38, 1,0.56], "42827d")
	_land([0,0.39, 0.1,0.49, 0.19,0.46, 0.33,0.59, 0.49,0.51, 0.585,0.43, 1,0.49], "276065")
	_land([0,0.52, 0.133,0.556, 0.28,0.626, 0.43,0.595, 0.6,0.506, 1,0.37], "15464c")
	_land([0,0.725, 0.31,0.634, 0.58,0.59, 1,0.665], "368887")
	for index in range(22):
		var start := size * Vector2(0.43 - index * 0.006 + sin(index) * 0.031, 0.624 + index * 0.011)
		draw_line(start, start + Vector2(size.x * (0.009 + (index % 5) * 0.005), 0), Color("ffe2ab9a"), 2)
	_land([0,0.53, 0.072,0.568, 0.153,0.62, 0.35,0.668, 0,0.732], "194f47")
	_land([1,0.45, 0.58,0.57, 0.484,0.641, 0.384,0.703, 0.45,0.714, 0.64,0.76, 1,0.8], "0f3d3c")
	for i in range(13):
		var ratio := i / 13.0
		_tree(size * Vector2(0.44 + ratio * 0.139, 0.68 - ratio * 0.1), size.y * (0.047 + (i % 5) * 0.013), Color("0f3d3c"))
	_land([0,0.705, 0.106,0.78, 0.267,0.784, 0.365,0.835, 0.48,0.943, 0.606,0.77, 1,0.64], "09262b")
	_land([0,0.83, 0.178,0.82, 0.31,0.878, 0.37,0.937, 0.59,0.82, 1,0.75], "061c23")
	for i in range(6):
		_tree(size * Vector2(i * 0.021, 0.811), size.y * (0.404 - i * 0.05 + sin(i * 2) * 0.053), Color("09262b"))
	_founder(size * Vector2(0.237, 0.792), size.y * 0.085)
	_founder(size * Vector2(0.307, 0.815), size.y * 0.058)

func _land(contour: Array, tint: String) -> void:
	var points := PackedVector2Array()
	for i in range(0, contour.size(), 2):
		points.append(size * Vector2(contour[i], contour[i + 1]))
	if points[-1].x != points[0].x:
		points.append(Vector2(points[-1].x, size.y))
		points.append(Vector2(points[0].x, size.y))
	draw_colored_polygon(points, Color(tint))

func _tree(base: Vector2, height: float, tint: Color) -> void:
	draw_line(base, base - Vector2(0, height * 0.55), tint, height * 0.055)
	for i in range(3):
		var trunk := base - Vector2(0, height * (0.11 + 0.20 * i))
		var half := Vector2(height * (0.21 - 0.03 * i), 0)
		draw_colored_polygon([trunk - half, trunk + half, trunk - Vector2(0, height * 0.49)], tint)

func _founder(feet: Vector2, height: float) -> void:
	var tint := Color("09262b")
	draw_set_transform(feet, 0, Vector2.ONE * height)
	for x: float in [-0.29, -0.18, 0.14, 0.23]:
		draw_line(Vector2(x, -0.44), Vector2(x * 1.2, 0.04), tint, 0.071)
	draw_line(Vector2(-0.52, -0.65), Vector2(-0.28, -0.44), tint, 0.09)
	draw_line(Vector2(-0.2, -0.5), Vector2(0.15, -0.5), tint, 0.49)
	draw_circle(Vector2(-0.2, -0.5), 0.25, tint)
	draw_circle(Vector2(0.17, -0.5), 0.24, tint)
	draw_line(Vector2(0.21, -0.47), Vector2(0.39, -0.86), tint, 0.23)
	draw_circle(Vector2(0.41, -0.82), 0.179, tint)
	draw_colored_polygon([Vector2(0.22,-1.16), Vector2(0.38,-1.02), Vector2(0.38,-0.83)], tint)
	draw_colored_polygon([Vector2(0.4,-0.89), Vector2(0.67,-0.84), Vector2(0.59,-0.7), Vector2(0.4,-0.68)], tint)
	draw_circle(Vector2(0.47, -0.855), 0.028, Color("ffe1a1"))
	draw_set_transform(Vector2.ZERO)
