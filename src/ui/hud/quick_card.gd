extends PanelContainer

# Cartão rápido da criatura selecionada: nome, forma/fase, três necessidades
# como barras, intenção em português simples e o botão Sussurrar. Sem tabelas
# nem números crus. O seletor do Sussurrar ocupa o lugar do corpo do cartão.

const Style = preload("res://src/ui/hud/hud_style.gd")
const Icons = preload("res://src/ui/hud/hud_icons.gd")
const Summaries = preload("res://src/ui/hud/hud_summaries.gd")
const IconButton = preload("res://src/ui/hud/icon_button.gd")
const NeedBar = preload("res://src/ui/hud/need_bar.gd")
const HudIcon = preload("res://src/ui/hud/hud_icon.gd")
const WhisperFlow = preload("res://src/ui/hud/whisper_flow.gd")
const InfluenceSystem = preload("res://src/gameplay/influence_system.gd")

signal close_requested
signal whisper_started(creature_id: int)
signal whisper_issued(creature_id: int, result: RefCounted)

const WIDTH: float = 284.0

var creature_id: int = -1
var whisper_button: IconButton = null
var close_button: IconButton = null
var flow: WhisperFlow = null
var reduced_motion: bool = false:
	set(value):
		reduced_motion = value
		for bar: NeedBar in _bars:
			bar.reduced_motion = value
var _session: RefCounted = null
var _summary_box: VBoxContainer = null
var _name_label: Label = null
var _identity_label: Label = null
var _intention_label: Label = null
var _note_label: Label = null
var _bars: Array[NeedBar] = []
var _note_text: String = ""
var _whisper_focus: bool = false

func _init() -> void:
	name = "QuickCard"
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(WIDTH, 0.0)
	visible = false
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	column.add_child(_build_header())
	_summary_box = VBoxContainer.new()
	_summary_box.name = "SummaryBox"
	_summary_box.add_theme_constant_override("separation", 6)
	column.add_child(_summary_box)
	_build_summary()
	flow = WhisperFlow.new()
	flow.visible = false
	flow.back_requested.connect(show_summary)
	flow.whisper_issued.connect(_on_whisper_issued)
	column.add_child(flow)

func _build_header() -> Control:
	var header := HBoxContainer.new()
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 0)
	header.add_child(titles)
	_name_label = Style.label(titles, "Criatura", "Title", "CreatureName")
	_identity_label = Style.label(titles, "", "Caption", "CreatureIdentity")
	close_button = IconButton.new()
	close_button.name = "CloseCardButton"
	close_button.icon_kind = Icons.Kind.CLOSE
	close_button.custom_minimum_size = Vector2(34.0, 34.0)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_button.accessibility_name = "Fechar cartão da criatura"
	close_button.tooltip_text = "Fechar cartão"
	close_button.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(close_button)
	return header

func _build_summary() -> void:
	for spec: Array in [
		["Sede", Icons.Kind.DROP, Style.SKY],
		["Fome", Icons.Kind.LEAF, Style.MINT],
		["Descanso", Icons.Kind.REST, Style.LILAC],
	]:
		var bar: NeedBar = NeedBar.new(str(spec[0]), int(spec[1]), spec[2] as Color)
		bar.name = "%sBar" % spec[0]
		_summary_box.add_child(bar)
		_bars.append(bar)
	var intention_row := HBoxContainer.new()
	intention_row.add_theme_constant_override("separation", 8)
	_summary_box.add_child(intention_row)
	intention_row.add_child(HudIcon.new(Icons.Kind.SPARK, Style.GOLD, 20.0))
	_intention_label = Style.label(intention_row, "", "", "CreatureIntention")
	_intention_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_intention_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	whisper_button = IconButton.new()
	whisper_button.name = "WhisperCuriosityButton"
	whisper_button.theme_type_variation = "Accent"
	whisper_button.icon_kind = Icons.Kind.WHISPER
	whisper_button.text = "Sussurrar curiosidade · %d" % InfluenceSystem.WHISPER_COST
	whisper_button.custom_minimum_size = Vector2(0.0, 38.0)
	whisper_button.accessibility_name = "Sussurrar curiosidade, custa %d Influência" % InfluenceSystem.WHISPER_COST
	whisper_button.pressed.connect(open_whisper)
	_summary_box.add_child(whisper_button)
	_note_label = Style.label(_summary_box, "", "Caption", "CreatureNote")
	_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_label.visible = false

func bind_session(p_session: RefCounted) -> void:
	_session = p_session
	select_creature(-1)

# Em Sussurrar, o cartão abre direto no seletor (docs/GAMEPLAY.md).
func set_whisper_focus(p_enabled: bool) -> void:
	_whisper_focus = p_enabled
	if not visible:
		return
	if p_enabled:
		open_whisper()
	else:
		show_summary()

func select_creature(p_creature_id: int) -> void:
	if p_creature_id != creature_id:
		_note_text = ""
	creature_id = p_creature_id
	visible = creature_id >= 0
	if visible and _whisper_focus:
		open_whisper()
	else:
		show_summary()
	refresh()

func is_whisper_open() -> bool:
	return flow.visible

func open_whisper() -> void:
	if creature_id < 0 or _session == null:
		return
	whisper_started.emit(creature_id)
	flow.open_for(_session, creature_id)
	flow.visible = true
	_summary_box.visible = false
	flow.first_focus().grab_focus()

func show_summary() -> void:
	var had_focus: bool = flow.visible
	flow.visible = false
	_summary_box.visible = true
	if had_focus and is_inside_tree() and visible:
		whisper_button.grab_focus()

# Atualiza o cartão a partir da sessão. Se a criatura sumiu, o cartão fecha.
func refresh() -> void:
	if creature_id < 0 or _session == null:
		visible = false
		return
	var summary: Dictionary = Summaries.creature(_session, creature_id)
	if summary.is_empty():
		creature_id = -1
		visible = false
		return
	_name_label.text = str(summary["name"])
	_identity_label.text = Summaries.identity_line(summary)
	_intention_label.text = str(summary["intention"])
	_bars[0].set_satisfaction(float(summary["thirst"]))
	_bars[1].set_satisfaction(float(summary["hunger"]))
	_bars[2].set_satisfaction(float(summary["rest"]))
	var gate: Dictionary = Summaries.whisper_state(_session)
	whisper_button.disabled = not bool(gate["enabled"])
	var note: String = _note_text if not _note_text.is_empty() else str(gate["reason"])
	_note_label.text = note
	_note_label.visible = not note.is_empty()
	whisper_button.tooltip_text = str(gate["reason"]) if not bool(gate["enabled"]) else "Sugerir um lugar conhecido"
	if flow.visible:
		flow.refresh_affordability()

func note_text() -> String:
	return _note_label.text if _note_label.visible else ""

func _on_whisper_issued(p_creature_id: int, p_result: RefCounted) -> void:
	_note_text = p_result.label()
	show_summary()
	refresh()
	whisper_issued.emit(p_creature_id, p_result)

# Esc fecha o seletor antes de qualquer outra coisa.
func handle_cancel() -> bool:
	if visible and flow.visible:
		show_summary()
		return true
	return false
