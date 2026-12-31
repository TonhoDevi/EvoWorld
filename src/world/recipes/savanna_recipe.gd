extends RefCounted

# Planície quente e de seca sazonal: acácias esparsas e água concentrada em poucos lagos grandes.

const DEFINITION: Dictionary = {
	"name": "Savana Dourada",
	"description": "Planícies douradas com acácias e seca sazonal. Pouca água, concentrada em poucos lagos grandes.",
	"summary": {"temperature": 3, "humidity": 1, "relief": 1, "water": 1, "food": 1, "shelter": 1},
	"overrides": {
		"relief_multiplier": 0.55,
		"coast_radius": 0.86,
		"coast_irregularity": 0.14,
		"coastal_rise": 0.32,
		"massif_exponent": 3.0,
		"moisture_bias": -0.10,
		"moisture_amplitude": 0.30,
		"dry_tail_stretch": false,
		"temperature_base": 24.5,
		"temperature_gradient": 3.0,
		"temperature_noise": 2.5,
		"temperature_lapse": 12.0,
		"lake_count": 2,
		"lake_radius_min": 0.055,
		"lake_radius_max": 0.075,
		"lake_spread": 0.16,
		"lake_halo": 1.3,
		"food_density": 1.0,
		"capacity_grass": 1.25,
		"capacity_forest": 0.85,
		"capacity_beach": 0.90,
		"food_renewal": 0.85,
		"shelter": 0.85,
		"vegetation": {
			"tree_kind": "acacia",
			"pine_kind": "acacia",
			"thinned_kind": "dry",
			"tree_density": 0.55,
		},
	},
}
