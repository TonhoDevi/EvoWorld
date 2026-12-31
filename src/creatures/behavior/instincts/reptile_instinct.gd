extends RefCounted

# Réptil: econômico e tolerante ao calor, mas sofre no frio, explora pouco
# e se recupera devagar do cansaço.

const InstinctProfileScript = preload("res://src/creatures/behavior/instincts/instinct_profile.gd")
const LifeFormScript = preload("res://src/creatures/life_form.gd")

static func build() -> InstinctProfileScript:
	var profile: InstinctProfileScript = InstinctProfileScript.new()
	profile.kind = LifeFormScript.Kind.REPTILE
	profile.basal_metabolism = 0.80
	profile.movement_cost = 0.85
	profile.water_consumption = 0.85
	profile.heat_limit_scale = 1.12
	profile.cold_limit_scale = 1.50
	profile.rest_recovery = 0.80
	profile.perception_range = 0.90
	profile.curiosity = 0.85
	profile.sociability = 0.80
	profile.exploration_pace = 0.80
	profile.memory_reach = 0.90
	return profile
