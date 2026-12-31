extends RefCounted

const Creature = preload("res://src/creatures/creature_state.gd")
const Distance = preload("res://src/evolution/lineage/genetic_distance.gd")
const Metrics = preload("res://src/metrics/lineage_metrics.gd")
const Territory = preload("res://src/ecology/territory/territory_system.gd")
const ROOT: int = 1
const MAX_BRANCHES: int = 128
const MAX_EVENTS: int = 256
const INTERVAL_STEPS: int = 120
const MIN_MEMBERS: int = 7
const MAX_CROSS_FRACTION: float = 0.25
const MIN_RETAINED: float = 0.70

var tolerance: float = 0.02
var branches: Dictionary = {}
var journal: Array = []
var ancestry_incomplete: bool = false
var last_event_id: int = 0
var _next_id: int = 2
var _origins: Dictionary = {}
var _dirty: bool = false
var _pending: int = 0
var _capacity_reached: bool = false

func reset(members: Array, world: WorldGrid, incomplete: bool = false) -> void:
	branches.clear()
	journal.clear()
	_origins.clear()
	ancestry_incomplete = incomplete
	_next_id = 2
	last_event_id = 0
	_pending = 0
	_capacity_reached = false
	_dirty = false
	var first: Creature = members.front() if not members.is_empty() else null
	var root: Dictionary = _branch(ROOT, 0, first, world, 0)
	root.population = members.size()
	root.peak = members.size()
	branches[ROOT] = root
	for member: Creature in members:
		member.branch_id = ROOT
		member.lineage_id = ROOT
		member.founder_id = member.id
		member.ancestry_incomplete = incomplete
		_origins[str(member.id)] = Distance.fingerprint(member.genome)

func _branch(id: int, parent: int, founder: Creature, world: WorldGrid, step: int) -> Dictionary:
	var origin: int = founder.id if founder != null else -1
	var biome: String = "Unknown"
	if founder != null and world != null:
		var definition: BiomeDefinition = world.get_biome_definition_at_position(founder.position)
		if definition != null:
			biome = definition.display_name
	return {
		"id": id, "parent_id": parent, "founder_id": origin if parent != 0 else -1,
		"representative_id": origin, "status": "root" if parent == 0 else "candidate",
		"code": "L. prima" if parent == 0 else "L. nova-%02d" % (id - 1), "nickname": "",
		"step": step, "confirmed_step": -1, "population": 1, "peak": 1, "biome": biome,
		"location": _location(founder) if founder != null else "-", "last_loss": "",
		"distance": 0.0, "cause": "", "intervals": 0, "isolated": false,
		"births": 0, "inside": 0, "crosses": 0, "encounters": 0,
		"last_window": -1, "reference": {}, "fingerprint": {},
	}

static func _location(member: Creature) -> String:
	return "%d, %d" % [floori(member.position.x), floori(member.position.y)]

func record_encounter(a: Creature, b: Creature) -> void:
	if a.branch_id != ROOT:
		branches[a.branch_id].encounters += 1
	if b.branch_id != ROOT and b.branch_id != a.branch_id:
		branches[b.branch_id].encounters += 1

func compatibility(a: Creature, b: Creature) -> float:
	if a.branch_id == b.branch_id:
		return 1.0
	return 1.0 - 0.5 * absf(a.ancestral_distance - b.ancestral_distance)

func record_birth(child: Creature, a: Creature, b: Creature, world: WorldGrid, step: int) -> void:
	if branches.is_empty():
		reset([a], world)
	_dirty = true
	# Follow the divergent parent, independent of which partner initiated the encounter.
	var source: Creature = a
	if b != null and a.branch_id != b.branch_id:
		if b.branch_id > a.branch_id:
			source = b
		for id: int in [a.branch_id, b.branch_id]:
			if id != ROOT:
				branches[id].crosses += 1
	var branch: Dictionary = branches[source.branch_id]
	var fp: Dictionary = Distance.fingerprint(child.genome)
	child.founder_id = source.founder_id
	child.branch_id = source.branch_id
	child.lineage_id = source.lineage_id
	if source.branch_id != ROOT:
		var retained: float = Distance.compare(fp, branch.reference)
		child.ancestral_distance = retained
		if b != null and a.branch_id != b.branch_id and retained < Distance.THRESHOLD - tolerance:
			# A backcross can return to the ancestral population, not start a new discovery.
			var other: Creature = a if source == b else b
			child.branch_id = other.branch_id
			child.lineage_id = other.lineage_id
			child.founder_id = other.founder_id
			child.ancestral_distance = Distance.compare(fp, _ancestral_reference(other))
			branches[other.branch_id].births += 1
			return
		if b != null and a.branch_id == b.branch_id:
			branch.inside += 1
		var window: int = floori(float(step - int(branch.step)) / INTERVAL_STEPS)
		if window > int(branch.last_window):
			branch.last_window = window
			branch.intervals += 1
	branch.births += 1
	if branch.status == "candidate":
		return
	# Retention uses the old ancestor; a subsequent split must diverge from the new founder.
	var reference: Dictionary = branch.fingerprint if source.branch_id != ROOT else _ancestral_reference(source)
	var distance: float = Distance.compare(fp, reference)
	if source.branch_id == ROOT:
		child.ancestral_distance = distance
	if not Distance.qualifies(distance):
		return
	if branches.size() >= MAX_BRANCHES:
		_capacity_reached = true
		return
	var candidate: Dictionary = _branch(_next_id, int(branch.id), child, world, step)
	candidate.reference = reference
	candidate.fingerprint = fp
	candidate.distance = distance
	child.ancestral_distance = distance
	child.branch_id = _next_id
	branches[_next_id] = candidate
	_next_id += 1
	_pending += 1
	_publish(candidate, "candidate", step)

func _ancestral_reference(member: Creature) -> Dictionary:
	if member.branch_id != ROOT:
		return branches[member.branch_id].reference
	var key: String = str(member.founder_id)
	if not _origins.has(key):
		_origins[key] = Distance.fingerprint(member.genome)
	return _origins[key]

func record_death(member: Creature, _world: WorldGrid, _step: int) -> void:
	if not branches.has(member.branch_id):
		return
	_dirty = true
	var branch: Dictionary = branches[member.branch_id]
	branch.last_loss = _location(member)
	if member.thirst >= 100.0:
		branch.cause = "Sede"
	elif member.hunger >= 100.0:
		branch.cause = "Fome"
	elif member.energy <= 0.0:
		branch.cause = "Exaustão"
	elif member.age >= member.genome.lifespan:
		branch.cause = "Idade"
	else:
		branch.cause = "Saúde"

func advance(members: Array, step: int) -> void:
	if not _dirty and (_pending == 0 or step % 10 != 0):
		return
	_dirty = false
	var retained: Dictionary = {}
	var representatives: Dictionary = {}
	for branch: Dictionary in branches.values():
		branch.population = 0
		branch.representative_id = -1
		retained[branch.id] = 0
	for member: Creature in members:
		if not member.alive:
			continue
		var branch: Dictionary = branches[member.branch_id]
		branch.population += 1
		var best: Creature = representatives.get(member.branch_id)
		if best == null or _precedes(member, best, int(branch.founder_id)):
			representatives[member.branch_id] = member
			branch.representative_id = member.id
		if member.ancestral_distance >= Distance.THRESHOLD - tolerance:
			retained[member.branch_id] += 1
	for branch: Dictionary in branches.values():
		if branch.status in ["extinct", "merged"]:
			continue
		branch.peak = maxi(int(branch.peak), int(branch.population))
		if branch.population == 0:
			if branch.status == "candidate":
				_pending -= 1
			branch.status = "extinct"
			if not branch.last_loss.is_empty():
				branch.location = branch.last_loss
			_publish(branch, "extinct", step)
		elif branch.status == "candidate":
			_evaluate(branch, members, step, int(retained[branch.id]))

static func _precedes(a: Creature, b: Creature, founder: int) -> bool:
	if a.id == founder or b.id == founder:
		return a.id == founder
	return a.generation < b.generation or (a.generation == b.generation and a.id < b.id)

func _evaluate(branch: Dictionary, members: Array, step: int, retained: int) -> void:
	var crosses: int = branch.crosses
	var total: int = crosses + int(branch.inside)
	branch.isolated = (
		branch.inside > 0 and branch.encounters > 0
		and float(crosses) / maxi(total, 1) <= MAX_CROSS_FRACTION
		and float(crosses) / maxi(int(branch.encounters), 1) <= MAX_CROSS_FRACTION
	)
	if step - int(branch.step) < 2 * INTERVAL_STEPS:
		return
	var merge: bool = crosses >= 3 and crosses > int(branch.inside) * 2 and retained * 2 < int(branch.population)
	if not merge and (
		branch.population < MIN_MEMBERS or branch.intervals < 2 or not branch.isolated
		or retained < float(branch.population) * MIN_RETAINED
	):
		return
	_pending -= 1
	var parent: Dictionary = branches[branch.parent_id]
	branch.status = "merged" if merge else "confirmed"
	if not merge:
		branch.confirmed_step = step
	for member: Creature in members:
		if member.branch_id != branch.id:
			continue
		if merge:
			member.branch_id = int(parent.id)
			member.ancestral_distance = Distance.compare(Distance.fingerprint(member.genome), _ancestral_reference(member))
		member.lineage_id = member.branch_id
	if merge:
		parent.status = "root" if parent.id == ROOT else "confirmed"
		if parent.population == 0:
			parent.representative_id = branch.representative_id
		parent.population += branch.population
		parent.peak = maxi(parent.peak, parent.population)
		branch.population = 0
		branch.representative_id = -1
		_dirty = true
	_publish(branch, branch.status, step)

func rename_branch(id: int, nickname: String, step: int) -> bool:
	var value: String = nickname.strip_edges()
	if value.is_empty() or value.length() > 32 or not branches.has(id):
		return false
	var branch: Dictionary = branches[id]
	if branch.status != "confirmed" or branch.nickname == value:
		return false
	branch.nickname = value
	_publish(branch, "named", step)
	return true

func _publish(branch: Dictionary, kind: String, step: int) -> void:
	last_event_id += 1
	journal.append({
		"id": last_event_id, "branch_id": branch.id, "kind": kind, "step": step,
		"code": branch.code, "location": branch.location, "distance": branch.distance,
		"population": branch.population, "cause": branch.cause if kind == "extinct" else "",
	})
	if journal.size() > MAX_EVENTS:
		journal.pop_front()

func snapshot(members: Array, world: WorldGrid, step: int) -> Dictionary:
	return {
		"branches": Metrics.describe(branches, members, world),
		"journal": journal.duplicate(true), "step": step,
		"ancestry_incomplete": ancestry_incomplete, "capacity_reached": _capacity_reached,
	}

func capture_state() -> Dictionary:
	return {
		"schema_version": Distance.VERSION, "origins": _origins.duplicate(true),
		"branches": branches.values().duplicate(true), "journal": journal.duplicate(true),
		"ancestry_incomplete": ancestry_incomplete, "dirty": _dirty,
		"capacity_reached": _capacity_reached, "tolerance": tolerance,
	}

static func validate_state(data: Dictionary) -> bool:
	if data.get("schema_version") != Distance.VERSION or not data.get("origins") is Dictionary:
		return false
	if not data.get("branches") is Array or not data.get("journal") is Array:
		return false
	if data.branches.is_empty() or data.branches.size() > MAX_BRANCHES or data.journal.size() > MAX_EVENTS:
		return false
	for key: String in ["ancestry_incomplete", "dirty", "capacity_reached"]:
		if not data.get(key) is bool:
			return false
	if not _number(data.get("tolerance"), 0.0, Distance.THRESHOLD):
		return false
	if data.origins.size() > Territory.HARD_MAX_OWNERS:
		return false
	for fp: Variant in data.origins.values():
		if not fp is Dictionary or not Distance.valid(fp):
			return false
	var id: int = 0
	for branch: Variant in data.branches:
		id += 1
		if not branch is Dictionary or branch.get("id") != id:
			return false
		for key: String in ["parent_id", "founder_id", "representative_id", "step", "confirmed_step",
				"population", "intervals", "peak", "births", "inside", "crosses", "encounters", "last_window"]:
			var low: int = -1 if key in ["founder_id", "representative_id", "confirmed_step", "last_window"] else 0
			if not _number(branch.get(key), low, 2147483647) or int(branch[key]) != branch[key]:
				return false
		for key: String in ["code", "nickname", "biome", "location", "last_loss", "cause", "status"]:
			if not branch.get(key) is String or branch[key].length() > 80:
				return false
		if not branch.get("isolated") is bool or not _number(branch.get("distance"), 0, 1):
			return false
		if branch.population > Territory.HARD_MAX_OWNERS or branch.nickname.length() > 32:
			return false
		if id == ROOT:
			if branch.parent_id != 0 or not branch.status in ["root", "extinct"]:
				return false
		else:
			if branch.parent_id < ROOT or branch.parent_id >= id or branch.founder_id <= 0:
				return false
			if not branch.status in ["candidate", "confirmed", "merged", "extinct"]:
				return false
			for key: String in ["reference", "fingerprint"]:
				if not branch.get(key) is Dictionary or not Distance.valid(branch[key]):
					return false
	var last: int = 0
	for event: Variant in data.journal:
		if not event is Dictionary or not event.get("kind") in ["candidate", "confirmed", "merged", "extinct", "named"]:
			return false
		if not _number(event.get("id"), last + 1, 2147483647) or not _number(event.get("branch_id"), 1, id):
			return false
		if not _number(event.get("distance"), 0, 1) or not _number(event.get("step"), 0, 2147483647):
			return false
		if not _number(event.get("population"), 0, Territory.HARD_MAX_OWNERS):
			return false
		for key: String in ["id", "branch_id", "step", "population"]:
			if int(event[key]) != event[key]:
				return false
		for key: String in ["code", "location", "cause"]:
			if not event.get(key) is String or event[key].length() > 80:
				return false
		last = int(event.id)
	return true

static func _number(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and value >= low and value <= high

func restore_state(data: Dictionary, members: Array) -> bool:
	if data == {"ancestry_incomplete": true}:
		reset(members, null, true)
		return true
	if not validate_state(data):
		return false
	for member: Creature in members:
		if member.branch_id < ROOT or member.branch_id > data.branches.size():
			return false
		if member.lineage_id < ROOT or member.lineage_id > data.branches.size():
			return false
	branches.clear()
	_pending = 0
	for branch: Dictionary in data.branches:
		var row: Dictionary = branch.duplicate(true)
		# JSON reads numbers as floats; Godot dictionary keys distinguish 2 from 2.0.
		for key: String in ["id", "parent_id", "founder_id", "representative_id", "step", "confirmed_step",
				"population", "intervals", "peak", "births", "inside", "crosses", "encounters", "last_window"]:
			row[key] = int(row[key])
		branches[row.id] = row
		if branch.status == "candidate":
			_pending += 1
	_next_id = branches.size() + 1
	journal = data.journal.duplicate(true)
	for event: Dictionary in journal:
		for key: String in ["id", "branch_id", "step", "population"]:
			event[key] = int(event[key])
	last_event_id = 0 if journal.is_empty() else int(journal.back().id)
	_origins = data.origins.duplicate(true)
	ancestry_incomplete = data.ancestry_incomplete
	_dirty = data.dirty
	_capacity_reached = data.capacity_reached
	tolerance = data.tolerance
	return true
