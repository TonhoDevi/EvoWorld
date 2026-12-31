extends SceneTree

const Main = preload("res://main.gd")
const Core = preload("res://src/core/simulation_core.gd")
const Creature = preload("res://src/creatures/creature_state.gd")
const Saves = preload("res://src/save/save_system.gd")

var _main: Main
var _failed: int = 0
var _checks: int = 0

func _initialize() -> void:
	await process_frame
	_main = Main.new()
	root.add_child(_main)
	var pass_run: bool = await _play()
	_main.queue_free()
	await process_frame
	print("Discovery flow: %d checks, %d failures" % [_checks, _failed])
	quit(0 if pass_run and _failed == 0 else 1)

func _play() -> bool:
	await process_frame
	await _capture("menu")
	_press("ChallengeButton")
	var preset := _main.find_child("PopulationPreset", true, false) as OptionButton
	preset.select(0)
	preset.item_selected.emit(0)
	var clock := _main.find_child("TimeScaleInput", true, false) as OptionButton
	clock.select(2)
	_press("StartWorldButton")
	var core: Core = _main.core
	_check(core.creatures.get_population() == 2 and core.get_time_scale() == 4, "pair and speed through setup")
	_check(_main.discoveries.opened and _main.discoveries.objectives.active, "challenge is opt-in")
	_check(core.is_running(), "tree does not stop observation")
	core.set_running(false)
	var before := core.get_lineage_snapshot()
	_press("ToggleObjectives")
	_check(not _main.discoveries.objectives.active and before == core.get_lineage_snapshot(), "objective is an observer")
	_press("ToggleObjectives")
	_press("Close")
	_check(not core.is_running() and _main.hud.visible, "return to paused HUD")
	core.set_time_scale(1.0)
	core.creatures.set_mutation_enabled(false)
	var a: Creature = core.creatures.creatures[0]
	# Deliberately divergent test fixture; production has no scripted discovery.
	a.genome.speed = 1.50
	a.genome.metabolism = 1.35
	a.genome.perception = 1.50
	a.genome.lifespan = 110
	a.genome.disease_resistance = 1.75
	a.genome.rest_efficiency = 1.45
	a.genome.phenotype.body_size = 1.5
	a.genome.phenotype.leg_ratio = 1.45
	a.genome.phenotype.fat_reserve = 1.0
	a.age = 11.0
	a.energy = 90.0
	var founder: Creature = core.creatures.try_reproduce(a, core.world, 0.1, true)
	_check(founder != null and founder.branch_id == 2, "real birth starts candidate from frozen ancestry")
	core.advance_microsteps(6)
	_main.discoveries.refresh(-1)
	var banner := _main.find_child("DiscoveryBanner", true, false) as Control
	_check(banner.is_visible_in_tree(), "new event shown")
	await _capture("discovery")
	_press("EvolutionButton")
	await _capture("tree")
	_check(_main.discoveries.opened, "tree reachable from HUD")
	_press("Close")
	var saves := Saves.new()
	var data: Dictionary = JSON.parse_string(JSON.stringify(saves.capture_state(core), "", true, true))
	var restored := saves.manager.create_core(data) as Core
	_check(restored != null, "v6 restores a live candidate")
	if restored == null:
		print(saves.get_last_error())
		return false
	_main._install_core(restored)
	_main.discoveries.refresh(-1)
	_check(not banner.is_visible_in_tree() and restored.creatures.lineages.last_event_id == 1, "no stale or duplicate banner")
	for instance: Core in [core, restored]:
		var candidate: Creature = instance.creatures.creatures.back()
		var mate := _child(instance, candidate, instance.creatures.creatures[0], 90)
		for i in range(5):
			_child(instance, candidate, mate, 140 + i * 120)
		instance.creatures.lineages.advance(instance.creatures.creatures, instance.step_count)
	_check(core.creatures.lineages.branches[2].status == "confirmed", "two intervals and internal births confirm")
	_check(core.creatures.lineages.journal == restored.creatures.lineages.journal, "mid-window save resumes the same confirmation")
	_main.discoveries.refresh(-1)
	_check(banner.is_visible_in_tree(), "confirmation after load appears once")
	_press("EvolutionButton")
	_main.discoveries.view.nickname_requested.emit(2, "Cedro")
	_check(restored.creatures.lineages.branches[2].nickname == "Cedro", "nickname reaches the confirmed branch")
	var named := saves.manager.create_core(saves.capture_state(restored)) as Core
	_check(named != null and named.creatures.lineages.branches[2].nickname == "Cedro", "confirmed nickname persisted")
	_main.discoveries.view.photo_requested.emit(founder.id)
	_check(not _main.hud.visible and not restored.is_running(), "photo mode hides the HUD and freezes time")
	var escape := InputEventKey.new()
	escape.pressed = true
	escape.keycode = KEY_ESCAPE
	_main._unhandled_input(escape)
	_check(_main.hud.visible and not restored.is_running(), "exit photo restores paused state")
	_press("WorldSetupButton")
	_press("LibraryButton")
	_press("Close")
	_check(_main.router.visible, "library returns to menu")
	_press("ResumeButton")
	_check(not restored.is_running() and not _main.router.visible, "menu preserves pause")
	return true

func _child(core: Core, parent: Creature, partner: Creature, step: int) -> Creature:
	var child := core.creatures.spawn_creature(parent.position, parent.generation + 1, parent.genome)
	child.parent_a_id = parent.id
	child.parent_b_id = partner.id
	child.birth_step = step
	core.step_count = step
	core.creatures.lineages.record_encounter(parent, partner)
	core.creatures.lineages.record_birth(child, parent, partner, core.world, step)
	return child

func _capture(label: String) -> void:
	if not OS.get_cmdline_user_args().has("--capture"):
		return
	for i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "user://evoworld_%s.png" % label
	_check(root.get_texture().get_image().save_png(path) == OK, "capture " + label)
	print(ProjectSettings.globalize_path(path))

func _press(id: String) -> void:
	var button := _main.find_child(id, true, false) as Button
	if button == null or not button.is_visible_in_tree() or button.disabled:
		_check(false, "unavailable: " + id)
		return
	button.pressed.emit()

func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		push_error("FAIL: " + message)
