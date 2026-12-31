extends RefCounted

const Creature = preload("res://src/creatures/creature_state.gd")

static func efficiency(member: Creature) -> float:
	var seconds: float = maxf(1.0, member.age)
	var food: float = member.food_obtained / (member.food_obtained + seconds)
	var water: float = member.water_obtained / (member.water_obtained + seconds)
	var survival: float = clampf(member.age / maxf(1.0, member.genome.lifespan), 0.0, 1.0)
	return (food + water + survival) / 3.0

static func describe(branches: Dictionary, members: Array, world: WorldGrid) -> Array[Dictionary]:
	var rows: Dictionary = {}
	var cohorts: Dictionary = {}
	var traits: Dictionary = {}
	for branch: Dictionary in branches.values():
		var row: Dictionary = branch.duplicate()
		row.erase("reference")
		row.erase("fingerprint")
		row.merge({
			"sample": 0, "peers": 0, "efficiency": 0.0, "peer_efficiency": 0.0,
			"traits": "-", "food": 0.0, "water": 0.0, "movement_energy": 0.0,
			"distance_travelled": 0.0, "offspring": 0, "seconds": 0.0, "mean_efficiency": 0.0,
		})
		if row.status != "extinct":
			row.cause = ""
		rows[int(branch.id)] = row
		traits[int(branch.id)] = Vector3.ZERO
	for member: Creature in members:
		if not member.alive:
			continue
		var row: Dictionary = rows[member.branch_id]
		var score: float = efficiency(member)
		row.food += member.food_obtained
		row.water += member.water_obtained
		row.movement_energy += member.movement_energy
		row.distance_travelled += member.distance_travelled
		row.offspring += member.offspring_count
		row.seconds += member.age
		row.mean_efficiency += score
		traits[member.branch_id] += Vector3(member.genome.phenotype.body_size, member.genome.speed, member.genome.metabolism)
		var key := Vector3i(member.founder_id, member.generation, world.get_biome_id_at_position(member.position))
		if not cohorts.has(key):
			cohorts[key] = {}
		var cohort: Dictionary = cohorts[key]
		var stat: Vector2 = cohort.get(member.branch_id, Vector2.ZERO)
		cohort[member.branch_id] = stat + Vector2(score, 1.0)
	# Match only siblings of the ancestral branch. Weight both sides by the same stratum size.
	for cohort: Dictionary in cohorts.values():
		for id: int in cohort:
			var row: Dictionary = rows[id]
			var control: Vector2 = cohort.get(int(row.parent_id), Vector2.ZERO)
			if control.y <= 0.0:
				continue
			var observed: Vector2 = cohort[id]
			row.sample += int(observed.y)
			row.peers += int(control.y)
			row.efficiency += observed.x
			row.peer_efficiency += observed.y * control.x / control.y
	var result: Array[Dictionary] = []
	for id: int in rows:
		var row: Dictionary = rows[id]
		if row.population > 0:
			var mean: Vector3 = traits[id] / float(row.population)
			row.traits = "Porte %.2f  /  Velocidade %.2f  /  Metabolismo %.2f" % [mean.x, mean.y, mean.z]
			row.mean_efficiency /= float(row.population)
		if row.sample > 0:
			row.efficiency /= float(row.sample)
			row.peer_efficiency /= float(row.sample)
		result.append(row)
	return result
