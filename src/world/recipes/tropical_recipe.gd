extends RefCounted

# Calor úmido: planície costeira baixa (praia, costa tropical, brejo), mata fechada e comida farta.

const DEFINITION: Dictionary = {
	"name": "Costa Tropical",
	"description": "Calor úmido, praias e brejos no litoral. Comida farta e muito abrigo, em uma mata fechada.",
	"summary": {"temperature": 3, "humidity": 4, "relief": 1, "water": 3, "food": 4, "shelter": 3},
	"overrides": {
		"relief_multiplier": 0.70,
		"coast_radius": 0.80,
		"coast_irregularity": 0.20,
		"coast_frequency": 1.9,
		"coastal_rise": 0.30,
		"coastal_plain": 2.0,
		"moisture_bias": 0.20,
		"moisture_amplitude": 0.50,
		"coastal_moisture": -0.14,
		"dry_tail_stretch": false,
		"temperature_base": 27.0,
		"temperature_gradient": 2.0,
		"temperature_noise": 2.0,
		"temperature_lapse": 10.0,
		"lake_count": 4,
		"lake_radius_min": 0.045,
		"lake_radius_max": 0.072,
		"lake_spread": 0.22,
		"lake_halo": 2.2,
		"food_density": 1.15,
		"capacity_grass": 1.10,
		"capacity_forest": 1.10,
		"capacity_beach": 1.60,
		"food_renewal": 1.25,
		"shelter": 1.30,
		"vegetation": {
			"pine_kind": "tree",
			"canopy_bonus": 0.10,
			"beach_bush": 0.12,
		},
	},
}
