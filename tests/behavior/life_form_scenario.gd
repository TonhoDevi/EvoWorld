extends RefCounted

# Cenário de oito criaturas usado pela suíte de ecologia por Forma de vida:
# mede a mesma coisa para cada forma e seed, sem alterar a simulação.

const SimulationCoreScript = preload("res://src/core/simulation_core.gd")
const ObservationScenarioScript = preload("res://src/gameplay/observation_scenario.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")

const MACRO_STEPS: int = 600
const FOUNDER_COUNT: int = 8

# [chave, rótulo, maior_é_melhor]
const MEASURES: Array = [
	["survivors", "sobreviventes", true],
	["mean_energy", "energia media", true],
	["mean_need", "necessidade media", false],
	["water_trips", "idas a agua", false],
	["explored", "distancia explorada", true],
	["attention", "atencao social", true],
	["cohesion", "distancia ao par", false],
	["births", "nascimentos", true],
]

static func run(p_kind: int, p_seed: int) -> Dictionary:
	var core: SimulationCoreScript = SimulationCoreScript.new(
		p_seed, 48, 48, FOUNDER_COUNT, 180, "temperate", 180.0, p_kind
	)
	var placement: Dictionary = ObservationScenarioScript.arrange_four_pairs(
		core.world,
		core.creatures
	)
	var founders: Array[CreatureStateScript] = []
	for creature: CreatureStateScript in core.creatures.creatures:
		# A velhice é igual para todas as formas e esconderia a ecologia.
		creature.genome.lifespan = 10000.0
		founders.append(creature)
	var partner_of: Dictionary = {}
	for pair: Dictionary in placement.pairs:
		partner_of[int(pair.a)] = int(pair.b)
		partner_of[int(pair.b)] = int(pair.a)
	var by_id: Dictionary = {}
	for creature: CreatureStateScript in founders:
		by_id[creature.id] = creature
	var previous_goal: Dictionary = {}
	var previous_attention: Dictionary = {}
	var previous_position: Dictionary = {}
	var water_trips: int = 0
	var attention_events: int = 0
	var explored: float = 0.0
	var pair_distance_sum: float = 0.0
	var pair_samples: int = 0
	for step in range(MACRO_STEPS):
		core.advance_microsteps(SimulationCoreScript.CREATURE_BATCH_COUNT)
		for creature: CreatureStateScript in founders:
			if not creature.alive:
				continue
			var goal: int = creature.current_goal
			if (
				goal == BehaviorTypesScript.GoalId.SEEK_WATER
				and previous_goal.get(creature.id, -1) != BehaviorTypesScript.GoalId.SEEK_WATER
			):
				water_trips += 1
			previous_goal[creature.id] = goal
			var attention: int = creature.attention_creature_id
			if attention >= 0 and previous_attention.get(creature.id, -1) < 0:
				attention_events += 1
			previous_attention[creature.id] = attention
			var last_position: Vector2 = previous_position.get(creature.id, creature.position)
			if creature.current_action == BehaviorTypesScript.ActionId.EXPLORE:
				explored += creature.position.distance_to(last_position)
			previous_position[creature.id] = creature.position
			var partner: CreatureStateScript = by_id.get(partner_of.get(creature.id, -1))
			if partner != null and partner.alive:
				pair_distance_sum += creature.position.distance_to(partner.position)
				pair_samples += 1
	var alive_count: int = 0
	var energy_sum: float = 0.0
	var need_sum: float = 0.0
	for creature: CreatureStateScript in founders:
		if creature.alive:
			alive_count += 1
			energy_sum += creature.energy
			need_sum += maxf(creature.hunger, creature.thirst)
	return {
		"ok": bool(placement.ok),
		"survivors": float(alive_count),
		"mean_energy": energy_sum / maxf(float(alive_count), 1.0),
		"mean_need": need_sum / maxf(float(alive_count), 1.0),
		"water_trips": float(water_trips),
		"explored": explored,
		"attention": float(attention_events),
		"cohesion": pair_distance_sum / maxf(float(pair_samples), 1.0),
		"births": float(maxi(core.creatures.creatures.size() - FOUNDER_COUNT, 0)),
		"population": core.creatures.creatures.size(),
		"hash": state_hash(core),
	}

static func state_hash(p_core: SimulationCoreScript) -> int:
	var parts: PackedStringArray = PackedStringArray()
	for creature: CreatureStateScript in p_core.creatures.creatures:
		parts.append("%d|%s|%.5f|%.5f|%.5f|%.5f|%.5f|%.5f" % [
			creature.id, str(creature.alive), creature.position.x, creature.position.y,
			creature.energy, creature.hunger, creature.thirst, creature.tiredness,
		])
	return "\n".join(parts).hash()

static func aggregate(p_runs: Array, p_key: String) -> float:
	var total: float = 0.0
	for run: Dictionary in p_runs:
		total += float(run[p_key])
	return total / float(p_runs.size())
