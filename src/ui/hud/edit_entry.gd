extends "res://src/ui/hud/icon_button.gd"

# Botão separado "Editar mundo": a única porta de entrada para os pincéis.

func _init() -> void:
	super._init()
	name = "EditWorldButton"
	text = "Editar mundo"
	icon_kind = Icons.Kind.BRUSH
	key_hint = "M"
	custom_minimum_size = Vector2(0.0, 40.0)
	tooltip_text = "Editar mundo: esculpir terreno, água e alimento (M)"
	accessibility_name = "Editar mundo, atalho M"
