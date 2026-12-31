extends RefCounted

# Parâmetros neutros de geração: equivalem à receita "temperate".
# Cada receita só declara o que muda em relação a estes valores.

const VALUES: Dictionary = {
	# Relevo: multiplica o relevo pedido pelo usuário (depois limitado pelo gerador).
	"relief_multiplier": 1.0,
	"coast_radius": 0.84,
	"coast_irregularity": 0.16,
	"coast_frequency": 1.5,
	"coastal_rise": 0.18,
	"coastal_plain": 0.0,
	"massif_exponent": 2.0,
	"ridge_floor": 0.4,
	"ridge_gain": 0.6,
	"basin": 0.0,
	# Clima: umidade em 0..1, temperatura em °C antes do resfriamento por altitude.
	"moisture_bias": 0.0,
	"moisture_amplitude": 0.70,
	"coastal_moisture": 0.0,
	"dry_tail_stretch": true,
	"temperature_base": 22.0,
	"temperature_gradient": 4.0,
	"temperature_noise": 3.0,
	"temperature_lapse": 14.0,
	# Água doce: raio relativo ao lado menor da grade; halo úmido em múltiplos do raio.
	"lake_count": 3,
	"lake_radius_min": 0.046,
	"lake_radius_max": 0.075,
	"lake_spread": 0.18,
	"lake_halo": 2.0,
	# Recursos: capacidade por terreno, estoque inicial, renovação e abrigo.
	"food_density": 1.0,
	"capacity_grass": 1.0,
	"capacity_forest": 1.0,
	"capacity_beach": 1.0,
	"capacity_dryland": 1.0,
	"food_renewal": 1.0,
	"shelter": 1.0,
	# Vegetação (nomes lidos por HabitatLayout): substituição de árvores e densidade.
	"vegetation": {
		"tree_kind": "tree",
		"pine_kind": "pine",
		"thinned_kind": "grass",
		"tree_density": 1.0,
		"canopy_bonus": 0.0,
		"beach_bush": 0.0,
	},
}

static func build(p_id: String, p_overrides: Dictionary) -> Dictionary:
	var merged: Dictionary = VALUES.duplicate(true)
	for name: String in p_overrides:
		if name == "vegetation":
			var vegetation: Dictionary = merged["vegetation"]
			var vegetation_overrides: Dictionary = p_overrides["vegetation"]
			for vegetation_name: String in vegetation_overrides:
				vegetation[vegetation_name] = vegetation_overrides[vegetation_name]
		else:
			merged[name] = p_overrides[name]
	merged["id"] = p_id
	return merged
