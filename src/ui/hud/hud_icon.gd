extends Control

# Ícone solto (clima, Influência, objetivo) desenhado por hud_icons.gd.

const Icons = preload("res://src/ui/hud/hud_icons.gd")

var kind: int = Icons.Kind.SPARK:
	set(value):
		kind = value
		queue_redraw()
var tint: Color = Color.WHITE:
	set(value):
		tint = value
		queue_redraw()

func _init(p_kind: int = Icons.Kind.SPARK, p_tint: Color = Color.WHITE, p_size: float = 24.0) -> void:
	kind = p_kind
	tint = p_tint
	custom_minimum_size = Vector2(p_size, p_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER

func _draw() -> void:
	Icons.paint(self, kind, Rect2(Vector2.ZERO, size), tint)
