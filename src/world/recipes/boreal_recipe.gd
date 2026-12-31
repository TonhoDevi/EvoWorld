extends RefCounted

# Frio: taiga, tundra, litoral recortado, muitos lagos e relevo alto; comida escassa e lenta.

const DEFINITION: Dictionary = {
	"name": "Ilha Boreal",
	"description": "Frio, taiga e tundra salpicadas de lagos. Comida escassa e lenta, mas com abrigo de pinheiros.",
	"summary": {"temperature": 0, "humidity": 3, "relief": 4, "water": 4, "food": 1, "shelter": 3},
	"overrides": {
		"relief_multiplier": 1.50,
		"coast_radius": 0.80,
		"coast_irregularity": 0.20,
		"coast_frequency": 2.4,
		"coastal_rise": 0.16,
		"massif_exponent": 1.6,
		"moisture_bias": -0.02,
		"moisture_amplitude": 0.62,
		"coastal_moisture": 0.06,
		"dry_tail_stretch": false,
		"temperature_base": 9.0,
		"temperature_gradient": 5.0,
		"temperature_noise": 2.5,
		"temperature_lapse": 12.0,
		"lake_count": 5,
		"lake_radius_min": 0.050,
		"lake_radius_max": 0.078,
		"lake_spread": 0.26,
		"food_density": 0.75,
		"capacity_grass": 0.75,
		"capacity_forest": 0.80,
		"capacity_beach": 0.60,
		"capacity_dryland": 0.70,
		"food_renewal": 0.75,
		"shelter": 1.08,
		"vegetation": {
			"tree_kind": "pine",
			"canopy_bonus": 0.10,
		},
	},
}
