extends RefCounted

# Mamífero: social e ligado a lugares conhecidos, mas gasta mais e cansa mais cedo.

const InstinctProfileScript = preload("res://src/creatures/behavior/instincts/instinct_profile.gd")
const LifeFormScript = preload("res://src/creatures/life_form.gd")

static func build() -> InstinctProfileScript:
	var profile: InstinctProfileScript = InstinctProfileScript.new()
	profile.kind = LifeFormScript.Kind.MAMMAL
	profile.basal_metabolism = 1.08
	profile.fatigue_rate = 1.15
	profile.sociability = 1.15
	profile.familiarity_pull = 1.25
	return profile
