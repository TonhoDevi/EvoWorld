extends SceneTree

const GameEvents = preload("res://src/gameplay/game_events.gd")
const GameEventLog = preload("res://src/gameplay/game_event_log.gd")
const GameSession = preload("res://src/gameplay/game_session.gd")
const GameSessionState = preload("res://src/gameplay/game_session_state.gd")
const InfluenceSystem = preload("res://src/gameplay/influence_system.gd")
const ScenarioCatalog = preload("res://src/gameplay/scenario_catalog.gd")
const WhisperCommand = preload("res://src/gameplay/whisper_command.gd")
const WhisperResult = preload("res://src/gameplay/whisper_result.gd")
const WhisperSystem = preload("res://src/gameplay/whisper_system.gd")

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	_test_catalog()
	_test_influence()
	_test_event_log()
	_test_modes_and_serialization()
	_test_whisper_chain()
	_test_session_start()
	print("Game contract: %d passed, %d failed" % [_passed, _failures])
	quit(1 if _failures > 0 else 0)

func _test_catalog() -> void:
	_check(ScenarioCatalog.ids().size() == 4, "catalog exposes four scenarios")
	var populations: Array[int] = []
	for id: String in ScenarioCatalog.ids():
		populations.append(int(ScenarioCatalog.get_definition(id)["population"]))
	_check(populations == [2, 8, 24, 45], "scenario populations are 2/8/24/45")
	_check(ScenarioCatalog.sandbox_populations() == [8, 24, 45], "sandbox exposes only 8/24/45")
	_check(not ScenarioCatalog.is_valid_sandbox_population(1000), "1000 is not a player option")
	_check(not ScenarioCatalog.is_valid_sandbox_population(180), "180 is not a player option")
	_check(not ScenarioCatalog.is_valid_sandbox_population(10), "10 is not a player option")
	_check(
		int(ScenarioCatalog.sandbox_definition(1000, "", 0, 1)["population"]) == 8,
		"invalid sandbox population falls back to the smallest preset"
	)

func _test_influence() -> void:
	var influence: InfluenceSystem = InfluenceSystem.new()
	var source: int = InfluenceSystem.Source.FIRST_DECISION
	_check(influence.grant(source, "a", 1, 0) == 1, "first decision grants influence")
	_check(influence.grant(source, "a", 2, 0) == 0, "same key never rewards twice")
	_check(influence.grant(source, "b", 3, 0) == 1 and influence.grant(source, "c", 4, 0) == 1, "distinct keys reward")
	_check(influence.grant(source, "d", 5, 0) == 0, "daily cap blocks a fourth first decision")
	_check(influence.grant(source, "d", 6, 1) == 1, "next day reopens the cap")
	_check(not influence.spend(99, "x", 7), "cannot overspend")
	var before: int = influence.balance
	_check(influence.spend(2, "whisper", 8) and influence.balance == before - 2, "spend reduces balance")
	_check(influence.refund(2, "whisper", 9) and influence.balance == before, "refund restores spend")
	influence.refund(50, "x", 10)
	_check(influence.balance <= InfluenceSystem.MAX_BALANCE, "refund never passes the cap")
	var copy: InfluenceSystem = InfluenceSystem.new()
	_check(copy.restore(influence.serialize()), "influence round-trips")
	_check(copy.balance == influence.balance and copy.has_rewarded(source, "a"), "restored influence keeps ledger keys")
	var tampered: Dictionary = influence.serialize()
	tampered["balance"] = int(tampered["balance"]) + 5
	_check(not InfluenceSystem.new().restore(tampered), "restore rejects a balance that disagrees with the ledger")

func _test_event_log() -> void:
	var log: GameEventLog = GameEventLog.new()
	for index in range(GameEventLog.MAX_EVENTS + 20):
		log.record(GameEvents.BIRTH, index)
	_check(log.events.size() == GameEventLog.MAX_EVENTS, "event buffer is capped")
	_check(log.count(GameEvents.BIRTH) == GameEventLog.MAX_EVENTS + 20, "totals survive buffer rotation")
	_check(log.since(log.last_seq - 3).size() == 3, "since returns only new events")
	var copy: GameEventLog = GameEventLog.new()
	_check(copy.restore(log.serialize()) and copy.count(GameEvents.BIRTH) == log.count(GameEvents.BIRTH), "event log round-trips")
	var bad: Dictionary = log.serialize()
	(bad["events"] as Array)[0]["id"] = "not_an_event"
	_check(not GameEventLog.new().restore(bad), "restore rejects unknown event ids")

func _test_modes_and_serialization() -> void:
	var state: GameSessionState = GameSessionState.new()
	_check(state.request_mode(GameSessionState.Mode.INTERVENE, 1), "observe -> intervene")
	_check(state.request_mode(GameSessionState.Mode.JOURNAL, 2), "intervene -> journal")
	_check(not state.request_mode(GameSessionState.Mode.EDIT, 3), "overlays cannot stack")
	_check(state.leave_overlay(4) and state.mode == GameSessionState.Mode.INTERVENE, "closing an overlay returns to the previous mode")
	state.influence.grant(InfluenceSystem.Source.CONFIRMED_DIVERGENCE, "b1", 5, 0)
	state.completed_objectives.append("observe_decision")
	state.request_mode(GameSessionState.Mode.PHOTO, 6)
	var copy: GameSessionState = GameSessionState.new()
	_check(copy.restore(state.serialize()), "session state round-trips")
	_check(copy.mode == GameSessionState.Mode.OBSERVE, "overlay modes do not persist")
	_check(copy.influence.balance == state.influence.balance, "influence persists")
	_check(copy.completed_objectives == state.completed_objectives, "objectives persist")
	var bad: Dictionary = state.serialize()
	bad["scenario_id"] = "nao_existe"
	_check(not GameSessionState.new().restore(bad), "restore rejects an unknown scenario")

func _test_whisper_chain() -> void:
	var state: GameSessionState = GameSessionState.new()
	var creature: FakeCreature = FakeCreature.new()
	var knows: Callable = func(_command: WhisperCommand, _creature: Object) -> bool: return true
	var command: WhisperCommand = WhisperCommand.make(1, 7, WhisperCommand.TargetKind.WATER, Vector2i(3, 4), -1, 0)
	_check(
		WhisperSystem.validate(command, state, creature, 0, knows) == WhisperResult.Status.INSUFFICIENT_INFLUENCE,
		"no influence blocks the whisper"
	)
	state.influence.grant(InfluenceSystem.Source.CONFIRMED_DIVERGENCE, "b1", 0, 0)
	_check(
		WhisperSystem.validate(command, state, creature, 0, Callable()) == WhisperResult.Status.NO_KNOWN_TARGET,
		"missing checker fails closed"
	)
	creature.thirst = 97.0
	_check(
		WhisperSystem.validate(command, state, creature, 0, knows) == WhisperResult.Status.CRITICAL_NEED,
		"a critical need always wins"
	)
	creature.thirst = 10.0
	var result: WhisperResult = WhisperSystem.submit(command, state, creature, 0, knows)
	_check(result.accepted() and state.influence.balance == 3, "accepted whisper spends influence")
	_check(state.active_whispers.size() == 1, "accepted whisper becomes active")
	var again: WhisperCommand = WhisperCommand.make(2, 7, WhisperCommand.TargetKind.WATER, Vector2i(3, 4), -1, 1)
	_check(
		WhisperSystem.validate(again, state, creature, 1, knows) == WhisperResult.Status.COOLDOWN,
		"one active whisper per creature"
	)
	_check(WhisperSystem.finish(state, 1, WhisperResult.Status.COMPLETED, 5), "whisper completes")
	_check(state.events.count(GameEvents.WHISPER_COMPLETED) == 1, "completion is logged once")
	_check(not WhisperSystem.finish(state, 1, WhisperResult.Status.COMPLETED, 6), "completion cannot repeat")
	_check(
		WhisperSystem.validate(again, state, creature, 6, knows) == WhisperResult.Status.COOLDOWN,
		"cooldown remains for the same creature and target"
	)
	_check(
		WhisperSystem.validate(again, state, creature, WhisperCommand.COOLDOWN_STEPS + 1, knows) != WhisperResult.Status.COOLDOWN,
		"cooldown expires"
	)

func _test_session_start() -> void:
	var first: GameSession = GameSession.start_scenario(ScenarioCatalog.FOUNDATION)
	var second: GameSession = GameSession.start_scenario(ScenarioCatalog.FOUNDATION)
	_check(first.core.creatures.get_population() == 2, "foundation starts with two creatures")
	_check(first.arrangement_ok, "foundation arranges one pair")
	var same_positions: bool = true
	for index in range(2):
		var a: Object = first.core.creatures.creatures[index]
		var b: Object = second.core.creatures.creatures[index]
		if a.position != b.position or a.genome.sex != b.genome.sex:
			same_positions = false
	_check(same_positions, "same scenario gives the same start")
	_check(first.state.events.count(GameEvents.SCENARIO_STARTED) == 1, "scenario start is logged")
	var four: GameSession = GameSession.start_scenario(ScenarioCatalog.FOUR_PAIRS)
	_check(four.core.creatures.get_population() == 8 and four.arrangement_ok, "four pairs arranges eight creatures")
	var sandbox: GameSession = GameSession.start_sandbox(24, "temperate", 1, 99)
	_check(sandbox.core.creatures.get_population() == 24 and sandbox.state.scenario_id == ScenarioCatalog.SANDBOX, "sandbox honors a preset population")
	first.advance(1.0)
	var steps_before: int = first.core.step_count
	first.collect_events()
	_check(first.core.step_count == steps_before, "collecting events does not advance the simulation")

class FakeCreature:
	extends RefCounted
	var alive: bool = true
	var age: float = 20.0
	var thirst: float = 10.0
	var hunger: float = 10.0
	var tiredness: float = 10.0
	var health: float = 1.0

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		return
	_failures += 1
	print("FAIL: %s" % p_label)
