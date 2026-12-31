extends PanelContainer

# Contador de Influência (canto superior direito). A lógica de ganhar e gastar
# está em InfluenceSystem; aqui só se mostra o saldo e se destaca o ganho.

const Style = preload("res://src/ui/hud/hud_style.gd")
const Icons = preload("res://src/ui/hud/hud_icons.gd")
const HudIcon = preload("res://src/ui/hud/hud_icon.gd")

var reduced_motion: bool = false
var balance: int = 0
var _value_label: Label = null
var _tween: Tween = null

func _init() -> void:
	name = "InfluenceChip"
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = "Influência: cada Sussurro custa 2. Ganha-se ao observar descobertas."
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	row.add_child(HudIcon.new(Icons.Kind.SPARK, Style.GOLD, 26.0))
	_value_label = Style.label(row, "0", "Title", "InfluenceValue")
	_value_label.add_theme_color_override("font_color", Style.GOLD)
	Style.label(row, "Influência", "Caption", "InfluenceCaption")
	accessibility_name = "Influência: 0"

func set_balance(p_balance: int) -> void:
	if _value_label.text == str(p_balance):
		return
	var gained: bool = p_balance > balance
	balance = p_balance
	_value_label.text = str(p_balance)
	accessibility_name = "Influência: %d" % p_balance
	if gained and not reduced_motion and is_inside_tree():
		_pulse()

func _pulse() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	modulate = Color(1.0, 0.95, 0.7, 1.0)
	_tween = create_tween()
	_tween.tween_property(self, "modulate", Color.WHITE, 0.6)
