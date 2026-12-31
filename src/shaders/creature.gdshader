shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec4 fur_highlight : source_color = vec4(1.0, 0.92, 0.68, 1.0);
uniform vec4 feature_color : source_color = vec4(0.025, 0.040, 0.038, 1.0);
uniform vec4 horn_color : source_color = vec4(0.74, 0.62, 0.40, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.035, 0.065, 0.050, 1.0);

varying float v_role;
varying float v_lod;
varying vec3 v_fur;
varying vec3 v_local_position;
varying float v_markings;
varying float v_coat;
varying float v_thermal;
varying float v_sex;
varying float v_motion;

float ordered_dither(vec2 position) {
	vec2 tile = mod(floor(position), 4.0);
	return mod(tile.x * 4.0 + tile.y, 16.0) / 16.0;
}

float unpack_low(float packed_value) {
	float encoded = floor(clamp(packed_value, 0.0, 1.0) * 1023.0 + 0.5);
	return mod(encoded, 32.0) / 31.0;
}

float unpack_high(float packed_value) {
	float encoded = floor(clamp(packed_value, 0.0, 1.0) * 1023.0 + 0.5);
	return floor(encoded / 32.0) / 31.0;
}

vec2 unpack_motion_color(float packed_value) {
	float encoded = floor(clamp(packed_value, 0.0, 1.0) * 255.0 + 0.5);
	return vec2(
		mod(encoded, 8.0) / 7.0,
		mod(floor(encoded / 8.0), 32.0) / 31.0
	);
}

void vertex() {
	v_role = UV2.y;
	v_lod = UV2.x;
	v_fur = COLOR.rgb;
	vec2 motion_color = unpack_motion_color(COLOR.a);
	v_sex = motion_color.x;
	v_motion = motion_color.y;

	v_markings = unpack_low(INSTANCE_CUSTOM.r);
	v_coat = unpack_high(INSTANCE_CUSTOM.r);
	float ear_scale = mix(0.45, 1.45, unpack_low(INSTANCE_CUSTOM.g));
	float horn_trait = unpack_high(INSTANCE_CUSTOM.g);
	float tail_scale = mix(0.35, 1.55, unpack_low(INSTANCE_CUSTOM.b));
	float skull_trait = unpack_high(INSTANCE_CUSTOM.b);
	float leg_scale = mix(0.72, 1.28, unpack_low(INSTANCE_CUSTOM.a));
	v_thermal = unpack_high(INSTANCE_CUSTOM.a);

	vec3 skull_pivot = vec3(0.0, 0.72, 0.43);
	vec3 skull_scale = vec3(
		mix(1.18, 0.82, skull_trait),
		mix(1.06, 0.94, skull_trait),
		mix(0.88, 1.25, skull_trait)
	);

	if (v_role > 0.5 && v_role < 2.5) {
		VERTEX = skull_pivot + (VERTEX - skull_pivot) * skull_scale;
		NORMAL = normalize(NORMAL / skull_scale);
	} else if (v_role > 2.5 && v_role < 3.5) {
		float side = VERTEX.x < 0.0 ? -1.0 : 1.0;
		vec3 ear_pivot = vec3(side * 0.18, 0.92, 0.42);
		vec3 transformed_pivot = skull_pivot
			+ (ear_pivot - skull_pivot) * skull_scale;
		VERTEX = skull_pivot + (VERTEX - skull_pivot) * skull_scale;
		VERTEX = transformed_pivot + (VERTEX - transformed_pivot) * ear_scale;
		NORMAL = normalize(NORMAL / skull_scale);
	} else if (v_role > 3.5 && v_role < 4.5) {
		float leg_base = 0.05;
		VERTEX.y = leg_base + (VERTEX.y - leg_base) * leg_scale;
		NORMAL = normalize(vec3(NORMAL.x, NORMAL.y / leg_scale, NORMAL.z));
	} else if (v_role > 4.5 && v_role < 5.5) {
		vec3 tail_pivot = vec3(0.0, 0.58, -0.76);
		VERTEX = tail_pivot + (VERTEX - tail_pivot) * tail_scale;
	} else if (v_role > 5.5 && v_role < 6.5) {
		VERTEX = skull_pivot + (VERTEX - skull_pivot) * skull_scale;
		NORMAL = normalize(NORMAL / skull_scale);
	} else if (v_role > 6.5 && v_role < 7.5) {
		float side = VERTEX.x < 0.0 ? -1.0 : 1.0;
		vec3 horn_pivot = vec3(side * 0.16, 0.98, 0.36);
		vec3 transformed_pivot = skull_pivot
			+ (horn_pivot - skull_pivot) * skull_scale;
		VERTEX = skull_pivot + (VERTEX - skull_pivot) * skull_scale;
		VERTEX = transformed_pivot
			+ (VERTEX - transformed_pivot) * (0.015 + sqrt(horn_trait) * 0.985);
		NORMAL = normalize(NORMAL / skull_scale);
	}

	v_local_position = VERTEX;
}

void fragment() {
	vec3 base = v_fur;
	if (v_role > 0.5 && v_role < 1.5) {
		base = mix(v_fur, fur_highlight.rgb, 0.12);
		base *= 1.06;
	} else if (v_role > 1.5 && v_role < 2.5) {
		base = mix(v_fur, fur_highlight.rgb, 0.38);
	} else if (v_role > 2.5 && v_role < 3.5) {
		base = mix(v_fur, fur_highlight.rgb, 0.16);
	} else if (v_role > 3.5 && v_role < 4.5) {
		base = v_fur * vec3(0.58, 0.63, 0.56);
	} else if (v_role > 4.5 && v_role < 5.5) {
		base = v_fur * vec3(0.90, 0.94, 0.86);
	} else if (v_role > 5.5 && v_role < 6.5) {
		base = feature_color.rgb;
	} else if (v_role > 6.5 && v_role < 7.5) {
		base = mix(horn_color.rgb, fur_highlight.rgb, 0.20);
	} else if (v_role > 7.5) {
		base = shadow_color.rgb;
	}

	float fur_density = clamp(v_coat * 0.78 + (1.0 - v_thermal) * 0.22, 0.0, 1.0);
	bool is_fur_role = v_role < 5.5;
	if (is_fur_role && v_lod < 1.5) {
		base *= 1.0 + v_motion * mix(0.006, 0.002, v_lod);
	}
	if (is_fur_role && v_lod < 1.5) {
		float grain_phase = dot(
			v_local_position,
			vec3(27.0, 41.0, 33.0)
		);
		float fur_grain = fract(grain_phase) * 2.0 - 1.0;
		base += fur_grain
			* (0.012 + fur_density * 0.030)
			* mix(1.0, 0.35, v_lod);

		float pattern_frequency = mix(1.8, 3.8, v_markings)
			* mix(1.0, 0.55, v_lod);
		float stripe = fract(
			(v_local_position.x * 0.80 + v_local_position.z)
			* pattern_frequency
		);
		float pattern_mask = smoothstep(0.58, 0.70, stripe) * (1.0 - smoothstep(0.86, 1.0, stripe));
		pattern_mask *= smoothstep(0.01, 0.25, v_markings);
		pattern_mask *= mix(0.42, 0.86, v_markings);
		base = mix(base, base * vec3(0.61, 0.65, 0.66), pattern_mask);
	}

	bool is_accent_role = (
		(v_role > 1.5 && v_role < 3.5)
		|| (v_role > 6.5 && v_role < 7.5)
	);
	if (is_accent_role) {
		vec3 sex_tint = mix(
			vec3(1.0, 0.66, 0.38),
			vec3(0.38, 0.72, 0.92),
			v_sex
		);
		base = mix(base, sex_tint, 0.045);
	}

	if (v_lod < 0.5) {
		float dither = ordered_dither(FRAGCOORD.xy) - 0.5;
		base += dither * 0.006;
	}
	if (v_role > 7.5) {
		discard;
	}
	ALBEDO = clamp(base, vec3(0.0), vec3(1.0));
	EMISSION = base * 0.12;
	ROUGHNESS = mix(0.82, 0.98, fur_density);
	SPECULAR = mix(0.10, 0.05, fur_density);
}
