shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec4 trunk_color : source_color = vec4(0.49, 0.28, 0.18, 1.0);
uniform vec4 fruit_color : source_color = vec4(1.0, 0.23, 0.075, 1.0);
uniform float sway_strength : hint_range(0.0, 0.15) = 0.042;
uniform float sway_speed : hint_range(0.0, 4.0) = 1.15;

varying float v_role;
varying vec3 v_tint;
varying float v_height;

void vertex() {
	v_role = UV2.y;
	v_tint = COLOR.rgb;
	v_height = smoothstep(0.0, 2.70, VERTEX.y);
	vec3 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if ((v_role < 0.5 || v_role > 3.5 || abs(v_role - 2.0) < 0.5) && v_height > 0.01) {
		float phase = world_position.x * 1.71 + world_position.z * 1.13;
		float sway = sin(TIME * sway_speed + phase);
		VERTEX.x += sway * sway_strength * v_height;
		VERTEX.z += cos(TIME * sway_speed * 0.81 + phase) * sway_strength * 0.58 * v_height;
	}
}

void fragment() {
	vec3 base = v_tint;

	if (v_role < 0.5) {
		float canopy_light = 0.76 + v_height * 0.41;
		base = v_tint * canopy_light;
	} else if (v_role < 1.5) {
		base = mix(trunk_color.rgb, v_tint, 0.18);
	} else if (v_role < 2.5) {
		base = fruit_color.rgb;
	} else if (v_role > 4.5) {
		base = vec3(1.0, 0.74, 0.62);
	}

	ALBEDO = clamp(base, vec3(0.0), vec3(1.0));
	ROUGHNESS = mix(0.88, 0.98, step(2.5, v_role));
	SPECULAR = 0.07;
}
