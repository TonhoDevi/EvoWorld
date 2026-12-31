extends RefCounted

# Bacia seca e quente: centro rebaixado com oásis raros, borda rochosa, pouca comida e pouco abrigo.

const DEFINITION: Dictionary = {
	"name": "Bacia Desértica",
	"description": "Bacia de rocha e areia com oásis raros. Água e comida escassas: só os mais adaptados prosperam.",
	"summary": {"temperature": 4, "humidity": 0, "relief": 2, "water": 0, "food": 0, "shelter": 0},
	"overrides": {
		"relief_multiplier": 0.60,
		"coast_radius": 0.86,
		"coast_irregularity": 0.14,
		"coastal_rise": 0.22,
		"basin": 0.55,
		"moisture_bias": -0.26,
		"moisture_amplitude": 0.55,
		"temperature_base": 31.0,
		"temperature_gradient": 3.0,
		"temperature_noise": 2.5,
		"temperature_lapse": 12.0,
		"lake_count": 2,
		"lake_radius_min": 0.040,
		"lake_radius_max": 0.055,
		"lake_spread": 0.10,
		"lake_halo": 2.2,
		"food_density": 0.75,
		"capacity_grass": 0.80,
		"capacity_forest": 0.85,
		"capacity_beach": 0.60,
		"capacity_dryland": 0.80,
		"food_renewal": 0.65,
		"shelter": 0.75,
		"vegetation": {
			"pine_kind": "cactus",
			"thinned_kind": "cactus",
			"tree_density": 0.60,
		},
	},
}
