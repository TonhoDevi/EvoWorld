extends SceneTree

const Distance = preload("res://src/evolution/lineage/genetic_distance.gd")
const Lineages = preload("res://src/evolution/lineage/lineage_system.gd")
const Creature = preload("res://src/creatures/creature_state.gd")
const GenomeData = preload("res://src/evolution/genome.gd")
const Grid = preload("res://src/world/world_grid.gd")
const Save = preload("res://src/save/save_state.gd")

var failed: int = 0
var checked: int = 0
var world := Grid.new(24, 24, 42, "temperate")
var members: Array[Creature] = []
var system := Lineages.new()

func _initialize() -> void:
	var complete: bool = _run()
	print("Lineages: %d checks, %d failures" % [checked, failed])
	quit(0 if complete and failed == 0 else 1)

func _run() -> bool:
	var base: Dictionary = Distance.fingerprint(GenomeData.new(null, false))
	base.genes.fill(0.0)
	base.body.fill(0.0)
	var other: Dictionary = base.duplicate(true)
	for fraction: float in [0.1999, 0.20, 0.2001]:
		other.genes.fill(fraction)
		other.body.fill(fraction)
		_check(Distance.qualifies(Distance.compare(base, other)) == (fraction >= 0.20), "threshold %s" % fraction)
	other.genes.fill(1.0)
	other.body.fill(0.0)
	_check(is_equal_approx(Distance.compare(base, other), 0.7), "functional weighting")
	other.schema_version = 2
	_check(is_nan(Distance.compare(base, other)), "reject mixed versions")
	var ancestor := Creature.new(1, Vector2(7, 7), GenomeData.new(null, false))
	var cosmetic: GenomeData = ancestor.genome.clone()
	cosmetic.phenotype.hue = 0.87
	cosmetic.input_weights[0] = 0.93
	_check(Distance.compare(Distance.fingerprint(ancestor.genome), Distance.fingerprint(cosmetic)) == 0, "exclude cosmetics and neural weights")
	members.append(ancestor)
	system.reset(members, world)
	var founder: Creature = _birth(ancestor, null, 1)
	var branch: Dictionary = system.branches[2]
	_check(branch.status == "candidate" and branch.founder_id == founder.id, "single founder")
	var first: Creature = _birth(founder, ancestor, 45)
	for i in range(4):
		_birth(founder, first, 130 + i)
	system.advance(members, 250)
	_check(branch.population == 6 and branch.status == "candidate", "six cannot confirm")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(system.capture_state(), "", true, true))
	var restored := Lineages.new()
	_check(restored.restore_state(saved, members), "restore during observation")
	_check(restored.last_event_id == 1, "restore does not repeat candidate")
	var bad: Dictionary = saved.duplicate(true)
	bad.branches[1].fingerprint.schema_version = 2
	_check(not restored.restore_state(bad, members), "bad version refused before changing state")
	founder.alive = false
	system.record_death(founder, world, 251)
	restored.record_death(founder, world, 251)
	for i in range(2):
		var child: Creature = _birth(first, members[3], 252 + i)
		restored.record_encounter(first, members[3])
		restored.record_birth(child, first, members[3], world, 252 + i)
	system.advance(members, 260)
	restored.advance(members, 260)
	_check(branch.status == "confirmed" and branch.population == 7, "seven plus evidence")
	_check(branch.founder_id == founder.id and branch.representative_id == first.id, "historical founder survives")
	_check(restored.journal == system.journal, "confirmation replay")
	_check(first.lineage_id == 2 and system.rename_branch(2, "Arco", 261), "name confirmed branch")
	var report: Dictionary = system.snapshot(members, world, 261)
	_check(report.branches[1].peers == 0 and report.branches[1].sample == 0, "no claim without a matched peer")
	var sibling := Creature.new(99, first.position, ancestor.genome.clone(), first.generation)
	sibling.founder_id = first.founder_id
	members.append(sibling)
	first.food_obtained = 5
	report = system.snapshot(members, world, 262)
	_check(report.branches[1].peers == 1 and report.branches[1].sample == 5, "only matched generation, origin and biome")
	_check(report.branches[1].efficiency > report.branches[1].peer_efficiency, "measured comparison")
	var descendant := _birth(first, members[3], 263)
	_check(descendant.branch_id == 2 and descendant.ancestral_distance >= 0.20
		and system.branches.size() == 2, "same traits do not rediscover the confirmed ancestor")
	for member: Creature in members:
		if member.branch_id == 2:
			member.alive = false
			system.record_death(member, world, 270)
	system.advance(members, 270)
	system.advance(members, 280)
	_check(system.last_event_id == 4 and system.journal.back().kind == "extinct", "one epitaph")
	members.assign([ancestor])
	system.reset(members, world)
	founder = _birth(ancestor, null, 1)
	for i in range(6):
		_birth(founder, ancestor, 40 + i * 30)
	system.advance(members, 260)
	_check(system.branches[2].status == "candidate", "no isolation even with seven members")
	var backcross := Creature.new(100, first.position, ancestor.genome.clone(), 3)
	system.record_birth(backcross, founder, ancestor, world, 270)
	_check(backcross.branch_id == 1, "compatible backcross returns to ancestor")
	for i in range(10):
		var diluted := Creature.new(101 + i, first.position, ancestor.genome.clone(), 3)
		system.record_encounter(founder, members[2])
		system.record_birth(diluted, founder, members[2], world, 271 + i)
		members.append(diluted)
	system.advance(members, 290)
	_check(system.branches[2].status == "candidate", "internal births alone cannot cause a merger")
	for i in range(18):
		system.record_encounter(founder, ancestor)
		system.record_birth(Creature.new(120 + i, first.position, ancestor.genome.clone(), 4),
			founder, ancestor, world, 300 + i)
	system.advance(members, 320)
	_check(system.branches[2].status == "merged" and founder.branch_id == 1
		and system.branches[1].population == members.size(), "diluted branch rejoins ancestor after repeated backcrosses")
	system.reset([ancestor], world)
	for i in range(Lineages.MAX_BRANCHES):
		_birth(ancestor, null, 400 + i)
	_check(system.branches.size() == Lineages.MAX_BRANCHES and system.capture_state().capacity_reached,
		"branch cap retains history without unbounded allocation")
	_test_clock_equivalence()
	return true

func _test_clock_equivalence() -> void:
	var reference: Dictionary
	for speed: float in [0.25, 1.0, 4.0]:
		var core := SimulationCore.new(777, 16, 16, 12)
		core.set_time_scale(speed)
		for frame in range(int(960 / speed)):
			core.advance(1.0 / 60.0)
		var state := Save.new().capture(core)
		state.erase("clock")
		_check(core.step_count == 160 and core.creature_batch_index == 0, "equal simulated duration at %sx" % speed)
		if reference.is_empty():
			reference = state
		else:
			_check(state == reference, "same world, lineage events and RNG at %sx" % speed)

func _birth(parent: Creature, partner: Creature, step: int) -> Creature:
	var genome: GenomeData = parent.genome.clone()
	genome.speed = 1.5
	genome.metabolism = 1.35
	genome.perception = 1.5
	genome.lifespan = 110.0
	genome.phenotype.body_size = 1.5
	var child := Creature.new(members.size() + 1, parent.position, genome, parent.generation + 1)
	child.parent_a_id = parent.id
	child.parent_b_id = partner.id if partner != null else -1
	child.birth_step = step
	members.append(child)
	if partner != null:
		system.record_encounter(parent, partner)
	system.record_birth(child, parent, partner, world, step)
	return child

func _check(ok: bool, label: String) -> void:
	checked += 1
	if not ok:
		failed += 1
		push_error("FAIL: " + label)
