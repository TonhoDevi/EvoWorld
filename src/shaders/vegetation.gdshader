shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec4 trunk_color : source_color = vec4(0.30, 0.15, 0.075, 1.0);
uniform vec4 fruit_color : source_color = vec4(1.0, 0.42, 0.08, 1.0);
uniform vec4 grass_highlight : source_color = vec4(0.70, 0.84, 0.25, 1.0);
uniform vec4 dry_color : source_color = vec4(0.70, 0.49, 0.20, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.035, 0.085, 0.045, 1.0);
uniform float sway_strength : hint_range(0.0, 0.15) = 0.042;
uniform float sway_speed : hint_range(0.0, 4.0) = 1.15;

varying float v_role;
varying float v_variant;
varying vec3 v_tint;
varying float v_height;

float ordered_dither(vec2 position) {
	vec2 tile = mod(floor(position), 4.0);
	return mod(tile.x * 4.0 + tile.y, 16.0) / 16.0;
}

void vertex() {
	v_role = UV2.y;
	v_variant = round(COLOR.a * 4.0);
	v_tint = COLOR.rgb;

	if (v_variant < 0.5) {
		if (v_role < 2.5) {
			VERTEX *= vec3(0.001);
			VERTEX.y = -0.02;
		}
	} else if (v_variant < 1.5) {
		if (v_role > 1.5 && v_role < 2.5) {
			VERTEX *= vec3(0.001);
		} else if (v_role > 3.5) {
			VERTEX *= vec3(0.001);
		} else if (v_role < 0.5) {
			VERTEX.y *= 0.82;
			VERTEX.xz *= 0.91;
		} else if (v_role < 1.5) {
			VERTEX.y *= 0.72;
		}
	} else if (v_variant < 2.5) {
		if (v_role > 1.5 && v_role < 2.5) {
			VERTEX *= vec3(0.001);
		} else if (v_role > 3.5) {
			VERTEX *= vec3(0.001);
		}
	} else if (v_variant < 3.5) {
		if (v_role > 3.5) {
			VERTEX *= vec3(0.001);
		} else if (v_role < 0.5) {
			VERTEX.y *= 0.82;
			VERTEX.xz *= 0.88;
		} else if (v_role < 1.5) {
			VERTEX.y *= 0.80;
		}
	} else {
		if (v_role < 3.5) {
			VERTEX *= vec3(0.001);
			VERTEX.y = -0.02;
		}
	}

	v_height = smoothstep(0.0, 1.50, VERTEX.y);
	vec3 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if ((v_role < 0.5 || v_role > 3.5) && v_height > 0.01) {
		float phase = world_position.x * 1.71 + world_position.z * 1.13;
		float sway = sin(TIME * sway_speed + phase);
		VERTEX.x += sway * sway_strength * v_height;
		VERTEX.z += cos(TIME * sway_speed * 0.81 + phase) * sway_strength * 0.58 * v_height;
	}
}

void fragment() {
	vec3 base = v_tint;

	if (v_role < 0.5) {
		float canopy_light = 0.82 + v_height * 0.25;
		base = v_tint * canopy_light;
	} else if (v_role < 1.5) {
		base = mix(trunk_color.rgb, v_tint, 0.18);
	} else if (v_role < 2.5) {
		base = fruit_color.rgb;
	} else if (v_role < 3.5) {
		base = shadow_color.rgb;
	} else {
		base = mix(v_tint, grass_highlight.rgb, 0.40 + v_height * 0.30);
	}

	if (v_variant > 3.5) {
		base = mix(base, dry_color.rgb, 0.54);
	}

	float dither = ordered_dither(FRAGCOORD.xy) - 0.5;
	base += dither * 0.010;
	ALBEDO = clamp(base, vec3(0.0), vec3(1.0));
	ROUGHNESS = mix(0.88, 0.98, step(2.5, v_role));
	SPECULAR = 0.07;
}
