extends RefCounted

# Ave: alerta e exploratória, mas gasta mais energia, água e abrigo.

const InstinctProfileScript = preload("res://src/creatures/behavior/instincts/instinct_profile.gd")
const LifeFormScript = preload("res://src/creatures/life_form.gd")

static func build() -> InstinctProfileScript:
	var profile: InstinctProfileScript = InstinctProfileScript.new()
	profile.kind = LifeFormScript.Kind.BIRD
	profile.basal_metabolism = 1.12
	profile.movement_cost = 1.10
	profile.water_consumption = 1.20
	profile.shelter_seeking = 1.25
	profile.perception_range = 1.30
	profile.curiosity = 1.35
	profile.exploration_pace = 1.25
	profile.memory_reach = 1.30
	profile.familiarity_pull = 0.85
	return profile
