extends RefCounted

# Ícones simples desenhados em _draw: não dependem de fonte nem de textura.
# Cada ícone cabe num quadrado `rect` e usa só `color`.

enum Kind {
	SUN, MOON, CLOUD, RAIN, DROUGHT,
	DROP, LEAF, REST, SPARK, PAUSE, PLAY,
	EYE, WHISPER, BOOK, CAMERA, BRUSH, MENU, CLOSE,
	WATER_TOOL, FOOD_TOOL, RAISE, LOWER, FLATTEN, HOME, PAIR, CHECK,
}

static func paint(p_canvas: CanvasItem, p_kind: int, p_rect: Rect2, p_color: Color) -> void:
	var side: float = minf(p_rect.size.x, p_rect.size.y)
	var center: Vector2 = p_rect.position + p_rect.size * 0.5
	var u: float = side / 24.0
	var line: float = maxf(1.6, u * 1.7)
	match p_kind:
		Kind.SUN, Kind.DROUGHT:
			_sun(p_canvas, center, u, line, p_color, p_kind == Kind.DROUGHT)
		Kind.MOON:
			_moon(p_canvas, center, u, p_color)
		Kind.CLOUD:
			_cloud(p_canvas, center + Vector2(0.0, -1.5) * u, u, p_color)
		Kind.RAIN:
			_cloud(p_canvas, center + Vector2(0.0, -4.0) * u, u, p_color)
			for x: float in [-5.0, 0.0, 5.0]:
				p_canvas.draw_line(center + Vector2(x, 5.0) * u, center + Vector2(x - 1.6, 9.0) * u, p_color, line)
		Kind.DROP, Kind.WATER_TOOL:
			p_canvas.draw_circle(center + Vector2(0.0, 3.0) * u, 6.2 * u, p_color)
			p_canvas.draw_colored_polygon(PackedVector2Array([
				center + Vector2(0.0, -9.5) * u, center + Vector2(-5.4, 1.5) * u, center + Vector2(5.4, 1.5) * u,
			]), p_color)
		Kind.LEAF, Kind.FOOD_TOOL:
			_leaf(p_canvas, center, u, p_color)
		Kind.REST:
			for k: int in range(2):
				var origin: Vector2 = center + Vector2(-4.0 + k * 6.0, -4.0 + k * 5.0) * u
				var half: float = (3.5 - k * 1.0) * u
				p_canvas.draw_polyline(PackedVector2Array([
					origin + Vector2(-half, -half), origin + Vector2(half, -half),
					origin + Vector2(-half, half), origin + Vector2(half, half),
				]), p_color, line)
		Kind.SPARK:
			var star: PackedVector2Array = PackedVector2Array()
			for i: int in range(8):
				var angle: float = float(i) * PI / 4.0 - PI / 2.0
				var radius: float = (10.0 if i % 2 == 0 else 3.4) * u
				star.append(center + Vector2(cos(angle), sin(angle)) * radius)
			p_canvas.draw_colored_polygon(star, p_color)
		Kind.PAUSE:
			p_canvas.draw_rect(Rect2(center + Vector2(-6.0, -7.0) * u, Vector2(4.2, 14.0) * u), p_color)
			p_canvas.draw_rect(Rect2(center + Vector2(1.8, -7.0) * u, Vector2(4.2, 14.0) * u), p_color)
		Kind.PLAY:
			p_canvas.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-5.0, -8.0) * u, center + Vector2(7.5, 0.0) * u, center + Vector2(-5.0, 8.0) * u,
			]), p_color)
		Kind.EYE:
			_eye(p_canvas, center, u, line, p_color)
		Kind.WHISPER:
			for radius: float in [4.0, 7.5, 11.0]:
				p_canvas.draw_arc(center + Vector2(-6.0, 0.0) * u, radius * u, -0.8, 0.8, 12, p_color, line)
			p_canvas.draw_circle(center + Vector2(-6.0, 0.0) * u, 1.8 * u, p_color)
		Kind.BOOK:
			p_canvas.draw_polyline(PackedVector2Array([
				center + Vector2(0.0, -6.0) * u, center + Vector2(-9.0, -7.0) * u, center + Vector2(-9.0, 7.0) * u,
				center + Vector2(0.0, 8.0) * u, center + Vector2(9.0, 7.0) * u, center + Vector2(9.0, -7.0) * u,
				center + Vector2(0.0, -6.0) * u, center + Vector2(0.0, 8.0) * u,
			]), p_color, line)
		Kind.CAMERA:
			p_canvas.draw_rect(Rect2(center + Vector2(-10.0, -5.0) * u, Vector2(20.0, 14.0) * u), p_color, false, line)
			p_canvas.draw_rect(Rect2(center + Vector2(-4.0, -8.5) * u, Vector2(8.0, 3.5) * u), p_color)
			p_canvas.draw_circle(center + Vector2(0.0, 2.0) * u, 3.8 * u, p_color)
		Kind.BRUSH:
			p_canvas.draw_line(center + Vector2(-8.0, 8.0) * u, center + Vector2(5.0, -5.0) * u, p_color, line * 1.6)
			p_canvas.draw_circle(center + Vector2(7.0, -7.0) * u, 3.2 * u, p_color)
		Kind.MENU:
			for y: float in [-6.0, 0.0, 6.0]:
				p_canvas.draw_line(center + Vector2(-8.0, y) * u, center + Vector2(8.0, y) * u, p_color, line)
		Kind.CLOSE:
			p_canvas.draw_line(center + Vector2(-6.0, -6.0) * u, center + Vector2(6.0, 6.0) * u, p_color, line)
			p_canvas.draw_line(center + Vector2(-6.0, 6.0) * u, center + Vector2(6.0, -6.0) * u, p_color, line)
		Kind.RAISE, Kind.LOWER, Kind.FLATTEN:
			_terrain_tool(p_canvas, p_kind, center, u, line, p_color)
		Kind.HOME:
			p_canvas.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-9.0, -1.0) * u, center + Vector2(0.0, -9.0) * u, center + Vector2(9.0, -1.0) * u,
			]), p_color)
			p_canvas.draw_rect(Rect2(center + Vector2(-6.0, -1.0) * u, Vector2(12.0, 9.0) * u), p_color)
		Kind.PAIR:
			p_canvas.draw_circle(center + Vector2(-4.5, 0.0) * u, 5.0 * u, p_color)
			p_canvas.draw_circle(center + Vector2(4.5, 0.0) * u, 5.0 * u, p_color)
		Kind.CHECK:
			p_canvas.draw_polyline(PackedVector2Array([
				center + Vector2(-7.0, 0.5) * u, center + Vector2(-2.0, 6.0) * u, center + Vector2(8.0, -6.0) * u,
			]), p_color, line * 1.2)

static func _sun(p_canvas: CanvasItem, p_center: Vector2, p_u: float, p_line: float, p_color: Color, p_dry: bool) -> void:
	p_canvas.draw_circle(p_center, 5.0 * p_u, p_color)
	var ray_end: float = 9.5 if p_dry else 11.0
	for i: int in range(8):
		var direction: Vector2 = Vector2.from_angle(float(i) * PI / 4.0)
		p_canvas.draw_line(p_center + direction * 8.0 * p_u, p_center + direction * ray_end * p_u, p_color, p_line)

static func _moon(p_canvas: CanvasItem, p_center: Vector2, p_u: float, p_color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in range(17):
		var angle: float = lerpf(-1.25, 1.25, float(i) / 16.0)
		points.append(p_center + Vector2(cos(angle) * 8.0 - 2.0, sin(angle) * 8.0) * p_u)
	for i: int in range(17):
		var angle: float = lerpf(1.1, -1.1, float(i) / 16.0)
		points.append(p_center + Vector2(cos(angle) * 5.0 + 1.2, sin(angle) * 6.2) * p_u)
	p_canvas.draw_colored_polygon(points, p_color)

static func _cloud(p_canvas: CanvasItem, p_center: Vector2, p_u: float, p_color: Color) -> void:
	p_canvas.draw_circle(p_center + Vector2(-5.0, 2.0) * p_u, 4.6 * p_u, p_color)
	p_canvas.draw_circle(p_center + Vector2(0.0, -1.5) * p_u, 6.0 * p_u, p_color)
	p_canvas.draw_circle(p_center + Vector2(5.5, 2.0) * p_u, 4.2 * p_u, p_color)
	p_canvas.draw_rect(Rect2(p_center + Vector2(-5.0, 2.0) * p_u, Vector2(10.5, 4.6) * p_u), p_color)

static func _leaf(p_canvas: CanvasItem, p_center: Vector2, p_u: float, p_color: Color) -> void:
	var outline: PackedVector2Array = PackedVector2Array()
	for i: int in range(21):
		var t: float = float(i) / 20.0
		outline.append(p_center + Vector2(lerpf(-8.0, 8.0, t), -sin(t * PI) * 6.5 - (t - 0.5) * 6.0) * p_u)
	for i: int in range(21):
		var t: float = 1.0 - float(i) / 20.0
		outline.append(p_center + Vector2(lerpf(-8.0, 8.0, t), sin(t * PI) * 6.5 - (t - 0.5) * 6.0) * p_u)
	p_canvas.draw_colored_polygon(outline, p_color)

static func _eye(p_canvas: CanvasItem, p_center: Vector2, p_u: float, p_line: float, p_color: Color) -> void:
	var lid: PackedVector2Array = PackedVector2Array()
	for i: int in range(17):
		var t: float = float(i) / 16.0
		lid.append(p_center + Vector2(lerpf(-10.0, 10.0, t), -sin(t * PI) * 6.5) * p_u)
	for i: int in range(1, 17):
		var t: float = 1.0 - float(i) / 16.0
		lid.append(p_center + Vector2(lerpf(-10.0, 10.0, t), sin(t * PI) * 6.5) * p_u)
	p_canvas.draw_polyline(lid, p_color, p_line)
	p_canvas.draw_circle(p_center, 3.4 * p_u, p_color)

static func _terrain_tool(p_canvas: CanvasItem, p_kind: int, p_center: Vector2, p_u: float, p_line: float, p_color: Color) -> void:
	p_canvas.draw_line(p_center + Vector2(-9.0, 8.0) * p_u, p_center + Vector2(9.0, 8.0) * p_u, p_color, p_line)
	match p_kind:
		Kind.RAISE:
			p_canvas.draw_colored_polygon(PackedVector2Array([
				p_center + Vector2(-8.0, 4.0) * p_u, p_center + Vector2(0.0, -8.0) * p_u, p_center + Vector2(8.0, 4.0) * p_u,
			]), p_color)
		Kind.LOWER:
			p_canvas.draw_colored_polygon(PackedVector2Array([
				p_center + Vector2(-8.0, -6.0) * p_u, p_center + Vector2(0.0, 5.0) * p_u, p_center + Vector2(8.0, -6.0) * p_u,
			]), p_color)
		_:
			p_canvas.draw_rect(Rect2(p_center + Vector2(-8.0, -3.0) * p_u, Vector2(16.0, 6.0) * p_u), p_color)
