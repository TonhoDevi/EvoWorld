extends VBoxContainer

signal focus_requested(creature_id: int)
signal photo_requested(creature_id: int)
signal nickname_requested(branch_id: int, nickname: String)
signal restart_requested
signal restore_requested
signal others_requested
signal comparison_changed(active: bool, branch_id: int)

const UI = preload("res://src/ui/evolution/evolution_style.gd")

var _branch: Dictionary = {}
var _ancestor: String
var _event_id: int = -1
var _scroll: ScrollContainer
var _entry: Label
var _title: Label
var _code: Label
var _summary: VBoxContainer
var _metrics: Label
var _origin: Label
var _evidence: Label
var _traits: Label
var _epitaph: Label
var _recovery: VBoxContainer
var _identity: HBoxContainer
var _nickname: LineEdit
var _save: Button
var _actions: HBoxContainer
var _focus: Button
var _photo: Button
var _compare: Button
var _comparison: VBoxContainer
var _samples: Label
var _difference: Label
var _efficiency: Label

func _ready() -> void:
	name = "SpeciesOverview"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll = UI.scroll(self)
	_scroll.accessibility_name = "Ficha da linhagem"
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(body)
	_entry = UI.label(body, "", "Note")
	_code = UI.label(body, "", "Caption")
	_title = UI.label(body, "", "Heading")
	_summary = VBoxContainer.new()
	body.add_child(_summary)
	_metrics = UI.label(_summary, "", "Data")
	_origin = UI.label(_summary, "")
	_epitaph = UI.label(_summary, "")
	_epitaph.add_theme_color_override("font_color", UI.CORAL)
	_recovery = VBoxContainer.new()
	_summary.add_child(_recovery)
	UI.button(_recovery, "OtherBranches", "Observar outros ramos", others_requested.emit)
	var restart := HBoxContainer.new()
	_recovery.add_child(restart)
	UI.button(restart, "Restart", "Reiniciar", restart_requested.emit)
	UI.button(restart, "Restore", "Restaurar checkpoint", restore_requested.emit)
	_evidence = UI.label(_summary, "", "Note")
	_traits = UI.label(_summary, "")
	_efficiency = UI.label(_summary, "", "Note")
	_identity = HBoxContainer.new()
	_summary.add_child(_identity)
	_nickname = LineEdit.new()
	_nickname.name = "Nickname"
	_nickname.accessibility_name = "Apelido da linhagem confirmada"
	_nickname.placeholder_text = "Apelido opcional"
	_nickname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nickname.max_length = 32
	_nickname.text_submitted.connect(_submit_name)
	_identity.add_child(_nickname)
	_save = UI.button(_identity, "SaveNickname", "Nomear", _save_name)
	_build_comparison(body)
	_actions = HBoxContainer.new()
	add_child(_actions)
	_focus = UI.button(_actions, "Focus", "Localizar", _request_focus)
	_photo = UI.button(_actions, "Photo", "Foto", _request_photo)
	_compare = UI.button(_actions, "Compare", "Comparar", _toggle_comparison)
	_compare.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _build_comparison(body: VBoxContainer) -> void:
	_comparison = VBoxContainer.new()
	_comparison.name = "Comparison"
	_comparison.add_theme_constant_override("separation", 6)
	_comparison.hide()
	body.add_child(_comparison)
	UI.label(_comparison, "OBSERVAÇÃO  /  ÍNDICE DE EFICIÊNCIA", "Caption")
	_samples = UI.label(_comparison, "", "Data")
	_difference = UI.label(_comparison, "")
	UI.label(_comparison, "Alimento, água e sobrevivência. Pares da mesma geração, origem e bioma.", "Note")
	UI.label(_comparison, "HIPÓTESE", "Caption")
	UI.label(_comparison, "Os traços do ramo podem alterar o acesso aos recursos deste bioma.")
	UI.label(_comparison, "CONCLUSÃO", "Caption")
	UI.label(_comparison, "A diferença não prova vantagem nem causa. Repita em outras sementes.")

func focus_card() -> void:
	_scroll.grab_focus()

func display(branch: Dictionary, ancestor: String, event: Dictionary) -> void:
	var changed: bool = branch.get("id", -1) != _branch.get("id", -1) or event.get("id", -1) != _event_id
	if changed or not _can_compare(branch):
		close_comparison()
	if changed:
		_scroll.scroll_vertical = 0
	_event_id = event.get("id", -1)
	_entry.visible = not event.is_empty()
	if _entry.visible:
		_entry.text = "%s  ·  %s  ·  Passo %d\n%s" % [
			event.code, UI.STATES.get(event.kind, event.kind), event.step, UI.event_summary(event),
		]
	_ancestor = ancestor
	var old_name: String = _branch.get("nickname", "")
	_branch = branch
	_code.visible = not branch.is_empty()
	_actions.visible = _code.visible and (branch.representative_id >= 0 or _can_compare(branch))
	_summary.visible = _code.visible and not _comparison.visible
	if branch.is_empty():
		_title.text = "Ramo fora do arquivo atual." if _entry.visible else "Nenhum ramo selecionado."
		return
	var status: String = branch.status
	var nickname: String = branch.nickname
	_code.text = "%s   /   RAMO %d" % [str(UI.STATES.get(status, status)).to_upper(), branch.id]
	_code.add_theme_color_override("font_color", UI.accent(status))
	_title.text = branch.code if nickname.is_empty() else "%s  ·  %s" % [nickname, branch.code]
	_metrics.text = "%d vivos  ·  %.2f%% de distância\n%s  ·  %s" % [
		branch.population, float(branch.distance) * 100.0, branch.biome, branch.location,
	]
	var confirmation: String = "  ·  Confirmação: %d" % branch.confirmed_step if branch.confirmed_step >= 0 else ""
	var founder: String = "#%d" % branch.founder_id if branch.founder_id >= 0 else "sem registro"
	_origin.text = "Origem: %s\nFundador %s  ·  Fundação: %d%s" % [
		ancestor, founder, branch.step, confirmation,
	]
	_evidence.text = "%d intervalos reprodutivos  ·  %s" % [
		branch.intervals, "Com isolamento" if branch.isolated else "Sem isolamento observado",
	]
	if status == "root":
		_evidence.text = "A distância funcional combina genética (70%) e fenótipo (30%). Aos 20%, acompanhe a nova candidata."
	elif status == "candidate":
		_evidence.text += "\n20% sinaliza uma candidata. Confirmar exige 7 vivos, descendência estável e isolamento."
	elif status == "merged":
		_evidence.text += "\nRamo reintegrado à população de origem."
	_traits.text = "Traços: " + _known(branch.traits)
	_efficiency.text = "Eficiência: %.3f (n=%d)" % [branch.efficiency, branch.sample] if branch.sample > 0 else "Eficiência: sem amostra"
	_efficiency.text += "  ·  Pares: %d" % branch.peers
	if not _can_compare(branch):
		_efficiency.text += "\nComparação indisponível sem amostras dos dois grupos."
	_epitaph.visible = status == "extinct"
	_recovery.visible = _epitaph.visible
	_traits.visible = not _epitaph.visible
	_efficiency.visible = not _epitaph.visible
	_evidence.visible = not _epitaph.visible
	if _epitaph.visible:
		var legacy: String = "%d intervalos reprodutivos" % branch.intervals
		if branch.has("peak") and branch.has("births"):
			legacy = "pico de %d vivos e %d nascimentos" % [branch.peak, branch.births]
		if branch.traits != "-" and not branch.traits.is_empty():
			legacy += "  ·  " + branch.traits
		_epitaph.text = "EPITÁFIO  /  %s\nCausa provável: %s\nLegado: %s" % [
			branch.location, _known(branch.cause), legacy,
		]
	_identity.visible = status == "confirmed"
	if changed or old_name != nickname:
		_nickname.text = nickname
	_save.text = "Nomear" if nickname.is_empty() else "Renomear"
	_compare.disabled = not _can_compare(branch)
	_refresh_actions()

func close_comparison() -> void:
	if not _comparison.visible:
		return
	_comparison.hide()
	_summary.show()
	_refresh_actions()
	_scroll.scroll_vertical = 0
	comparison_changed.emit(false, _branch.id)

func _toggle_comparison() -> void:
	if _comparison.visible:
		close_comparison()
	elif _can_compare(_branch):
		_summary.hide()
		_comparison.show()
		_refresh_actions()
		_scroll.scroll_vertical = 0
		comparison_changed.emit(true, _branch.id)

func _refresh_actions() -> void:
	var comparing: bool = _comparison.visible
	_compare.text = "Voltar à ficha" if comparing else "Comparar"
	_focus.visible = not comparing and _branch.representative_id >= 0
	_photo.visible = _focus.visible
	if _focus.visible:
		_focus.tooltip_text = "Localizar representante #%d" % _branch.representative_id
	if comparing:
		_samples.text = "Ramo     %.3f  (n=%d)\nPares    %.3f  (n=%d)" % [
			_branch.efficiency, _branch.sample, _branch.peer_efficiency, _branch.peers,
		]
		_difference.text = "Origem: %s\nDiferença do ramo para os pares: %+.3f" % [
			_ancestor, float(_branch.efficiency) - float(_branch.peer_efficiency),
		]

func _can_compare(branch: Dictionary) -> bool:
	return branch.get("sample", 0) > 0 and branch.get("peers", 0) > 0

func _known(value: String) -> String:
	return value if not value.is_empty() else "sem registro"

func _request_focus() -> void:
	if _branch.get("representative_id", -1) >= 0:
		focus_requested.emit(_branch.representative_id)

func _request_photo() -> void:
	if _branch.get("representative_id", -1) >= 0:
		photo_requested.emit(_branch.representative_id)

func _save_name() -> void:
	_submit_name(_nickname.text)

func _submit_name(text: String) -> void:
	var trimmed: String = text.strip_edges()
	if _branch.get("status", "") == "confirmed" and not trimmed.is_empty() and trimmed != _branch.nickname:
		nickname_requested.emit(_branch.id, trimmed)
