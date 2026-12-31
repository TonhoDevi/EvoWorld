extends RefCounted

const GameEvents = preload("res://src/gameplay/game_events.gd")
const GameSessionState = preload("res://src/gameplay/game_session_state.gd")
const InfluenceSystem = preload("res://src/gameplay/influence_system.gd")
const ScenarioCatalog = preload("res://src/gameplay/scenario_catalog.gd")
const ObservationScenarioScript = preload("res://src/gameplay/observation_scenario.gd")
const SimulationCoreScript = preload("res://src/core/simulation_core.gd")
const WhisperCommand = preload("res://src/gameplay/whisper_command.gd")
const WhisperResult = preload("res://src/gameplay/whisper_result.gd")
const WhisperSystem = preload("res://src/gameplay/whisper_system.gd")

# Sessão de jogo: monta a simulação a partir de um cenário/sandbox e traduz
# fatos da simulação em eventos de jogo e Influência. Não depende de Node nem
# de HUD: roda igual no headless. A UI só observa `state` e chama os métodos.

var definition: Dictionary = {}
var core: SimulationCoreScript = null
var state: GameSessionState = GameSessionState.new()
var arrangement_ok: bool = true

var _next_command_id: int = 1
var _seen_births: int = 0
var _seen_deaths: int = 0
var _seen_journal_id: int = 0
var _known_target: Callable = Callable()

static func start_scenario(p_scenario_id: String) -> RefCounted:
	return _build(ScenarioCatalog.get_definition(p_scenario_id))

static func start_sandbox(
	p_population: int,
	p_recipe: String,
	p_life_form: int,
	p_seed: int
) -> RefCounted:
	return _build(ScenarioCatalog.sandbox_definition(p_population, p_recipe, p_life_form, p_seed))

static func _build(p_definition: Dictionary) -> RefCounted:
	var session := new()
	session._setup(p_definition)
	return session

# Adota uma simulação já existente (save carregado, mundo técnico). Saves sem
# estado de jogo viram Sandbox com Influência 0: nada é inventado.
static func adopt(
	p_core: SimulationCoreScript,
	p_scenario_id: String = ScenarioCatalog.SANDBOX
) -> RefCounted:
	var session := new()
	session._adopt(p_core, p_scenario_id)
	return session

func _setup(p_definition: Dictionary) -> void:
	definition = p_definition
	core = SimulationCoreScript.new(
		int(definition["seed"]),
		ScenarioCatalog.GRID_SIZE,
		ScenarioCatalog.GRID_SIZE,
		int(definition["population"]),
		ScenarioCatalog.INTERNAL_MAX_POPULATION,
		str(definition["recipe"]),
		180.0,
		int(definition["life_form"])
	)
	var pairs: int = int(definition.get("arrangement_pairs", 0))
	if pairs > 0:
		var arranged: Dictionary = ObservationScenarioScript.arrange_pairs(
			core.world, core.creatures, pairs
		)
		arrangement_ok = bool(arranged.get("ok", false))
	_track()

func _adopt(p_core: SimulationCoreScript, p_scenario_id: String) -> void:
	core = p_core
	if ScenarioCatalog.has_scenario(p_scenario_id):
		definition = ScenarioCatalog.get_definition(p_scenario_id)
	else:
		definition = ScenarioCatalog.sandbox_definition(
			ScenarioCatalog.SANDBOX_POPULATIONS[0], core.world.preset_name, core.life_form, core.seed
		)
		definition["population"] = core.creatures.get_population()
	_track()

func _track() -> void:
	state.scenario_id = str(definition["id"])
	state.recipe_id = str(definition["recipe"])
	_seen_births = core.creatures.birth_count
	_seen_deaths = core.creatures.death_count
	_seen_journal_id = core.creatures.lineages.last_event_id
	state.events.record(
		GameEvents.SCENARIO_STARTED, core.step_count, -1,
		{"scenario": state.scenario_id, "recipe": state.recipe_id, "population": int(definition["population"])}
	)

# Injeta o verificador "a criatura conhece este alvo?" usado pelo Sussurrar.
func set_known_target_checker(p_checker: Callable) -> void:
	_known_target = p_checker

func completed_cycles() -> int:
	var seconds: float = float(core.step_count) * SimulationCoreScript.MACRO_STEP_SIZE
	return int(seconds / core.day_cycle.duration_seconds)

func advance(p_real_delta: float) -> int:
	var steps: int = core.advance(p_real_delta)
	if steps > 0:
		collect_events()
		WhisperSystem.expire(state, core.step_count)
	return steps

# Traduz mudanças desde a última coleta em eventos e Influência. Idempotente:
# chamar de novo sem avanço da simulação não gera nada.
func collect_events() -> void:
	var step: int = core.step_count
	var births: int = core.creatures.birth_count - _seen_births
	if births > 0:
		state.events.record(GameEvents.BIRTH, step, -1, {"count": births})
		_seen_births = core.creatures.birth_count
	var deaths: int = core.creatures.death_count - _seen_deaths
	if deaths > 0:
		state.events.record(GameEvents.DEATH, step, -1, {"count": deaths})
		_seen_deaths = core.creatures.death_count
	for entry: Dictionary in core.creatures.lineages.journal:
		var entry_id: int = int(entry.get("id", 0))
		if entry_id <= _seen_journal_id:
			continue
		_seen_journal_id = entry_id
		_consume_lineage_entry(entry, step)

func _consume_lineage_entry(p_entry: Dictionary, p_step: int) -> void:
	var data: Dictionary = {"branch_id": int(p_entry.get("branch_id", -1)), "code": str(p_entry.get("code", ""))}
	match str(p_entry.get("kind", "")):
		"candidate":
			state.events.record(GameEvents.DIVERGENCE_CANDIDATE, p_step, -1, data)
		"confirmed":
			state.events.record(GameEvents.DIVERGENCE_CONFIRMED, p_step, -1, data)
			var gained: int = state.influence.grant(
				InfluenceSystem.Source.CONFIRMED_DIVERGENCE,
				"branch:%d" % int(data["branch_id"]),
				p_step,
				completed_cycles(),
				"lineage"
			)
			if gained > 0:
				state.events.record(
					GameEvents.INFLUENCE_GAINED, p_step, -1,
					{"amount": gained, "source": "confirmed_divergence"}
				)
		"extinct":
			state.events.record(GameEvents.LINEAGE_EXTINCT, p_step, -1, data)

func find_creature(p_creature_id: int) -> Object:
	for creature: Object in core.creatures.creatures:
		if int(creature.get("id")) == p_creature_id:
			return creature
	return null

# Alvos que a criatura conhece e que valem como sugestão de Sussurro. Cada item:
# {kind: WhisperCommand.TargetKind, cell: Vector2i, creature_id: int, label: String}.
# Contrato para a HUD; a implementação real consulta a memória da criatura.
func get_whisper_options(_p_creature_id: int) -> Array[Dictionary]:
	return []

# Ponto de entrada do Sussurrar: a UI só cria o comando e lê o resultado.
func issue_whisper(
	p_creature_id: int,
	p_target_kind: int,
	p_target_cell: Vector2i = Vector2i(-1, -1),
	p_target_creature_id: int = -1
) -> WhisperResult:
	var command: WhisperCommand = WhisperCommand.make(
		_next_command_id, p_creature_id, p_target_kind,
		p_target_cell, p_target_creature_id, core.step_count
	)
	_next_command_id += 1
	return WhisperSystem.submit(
		command, state, find_creature(p_creature_id), core.step_count, _known_target
	)
