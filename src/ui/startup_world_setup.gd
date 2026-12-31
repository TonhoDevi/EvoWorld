class_name EvoWorldStartupWorldSetup
extends Control

# Modal de Sandbox dentro da HUD: o mesmo seletor do menu principal (população
# 8/24/45, tipo de ilha, forma de vida e semente) sobre um fundo escurecido. A
# HUD só usa os sinais e métodos abaixo; criar o mundo cabe a quem recebe o sinal.

signal world_setup_requested(seed: int, population: int, width: int, height: int, preset: String)
signal setup_cancelled

const MenuTheme = preload("res://src/ui/main_menu/menu_theme.gd")
const SandboxPage = preload("res://src/ui/main_menu/sandbox_page.gd")
const ScenarioCatalog = preload("res://src/gameplay/scenario_catalog.gd")

var _backdrop: ColorRect = null
var _panel: PanelContainer = null
var _page: SandboxPage = null
var _reduced_motion: bool = false
var _show_tween: Tween = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	hide_setup()

func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "SetupBackdrop"
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.008, 0.018, 0.024, 0.78)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.name = "SetupCenter"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "SetupPanel"
	_panel.theme = MenuTheme.build()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(_panel)

	_page = SandboxPage.new()
	_panel.add_child(_page)
	_page.back_button.text = "Cancelar"
	_page.start_requested.connect(_on_start_requested)
	_page.cancelled.connect(_on_cancel_pressed)

func show_setup() -> void:
	visible = true
	_backdrop.visible = true
	_panel.visible = true
	if _show_tween != null and _show_tween.is_valid():
		_show_tween.kill()
	_panel.pivot_offset_ratio = Vector2(0.5, 0.5)
	if _reduced_motion:
		_panel.scale = Vector2.ONE
		_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
	else:
		_panel.scale = Vector2(0.985, 0.985)
		_panel.modulate = Color(1.0, 1.0, 1.0, 0.96)
		_show_tween = create_tween().set_parallel(true).set_ignore_time_scale(true)
		_show_tween.tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_show_tween.tween_property(_panel, "modulate:a", 1.0, 0.14)
	_page.first_control().call_deferred("grab_focus")

func hide_setup() -> void:
	visible = false
	if _show_tween != null and _show_tween.is_valid():
		_show_tween.kill()

func set_reduced_motion(p_reduced_motion: bool) -> void:
	_reduced_motion = p_reduced_motion
	if p_reduced_motion and _show_tween != null and _show_tween.is_valid():
		_show_tween.kill()
		_panel.scale = Vector2.ONE
		_panel.modulate.a = 1.0

func reset_setup() -> void:
	_page.reset()

func get_configuration() -> Dictionary:
	var configuration: Dictionary = _page.get_configuration()
	return {
		"seed": configuration["seed"],
		"population": configuration["population"],
		"width": ScenarioCatalog.GRID_SIZE,
		"height": ScenarioCatalog.GRID_SIZE,
		"preset": configuration["recipe"],
		"life_form": configuration["life_form"],
	}

func get_seed() -> int:
	return int(_page.get_configuration()["seed"])

func get_initial_population() -> int:
	return int(_page.get_configuration()["population"])

func get_time_scale() -> float:
	return 1.0

func get_world_width() -> int:
	return ScenarioCatalog.GRID_SIZE

func get_world_height() -> int:
	return ScenarioCatalog.GRID_SIZE

func get_preset() -> String:
	return String(_page.get_configuration()["recipe"])

func get_life_form() -> int:
	return int(_page.get_configuration()["life_form"])

func _on_start_requested(p_population: int, p_recipe: String, _life_form: int, p_seed: int) -> void:
	world_setup_requested.emit(
		p_seed,
		p_population,
		ScenarioCatalog.GRID_SIZE,
		ScenarioCatalog.GRID_SIZE,
		p_recipe
	)

func _on_cancel_pressed() -> void:
	setup_cancelled.emit()

func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_cancel_pressed()
