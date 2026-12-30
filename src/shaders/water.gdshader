shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.018, 0.16, 0.30, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.08, 0.58, 0.72, 1.0);
uniform vec4 foam_color : source_color = vec4(0.80, 0.95, 0.88, 1.0);
uniform float wave_scale : hint_range(0.5, 8.0) = 2.05;
uniform float wave_speed : hint_range(0.0, 3.0) = 0.72;
uniform float wave_height : hint_range(0.0, 0.08) = 0.022;
uniform float dither_strength : hint_range(0.0, 0.08) = 0.008;

varying float v_water;
varying float v_wave;
varying vec2 v_world_xz;

float ordered_dither(vec2 position) {
	vec2 tile = mod(floor(position), 4.0);
	return mod(tile.x * 4.0 + tile.y, 16.0) / 16.0;
}

void vertex() {
	v_water = clamp(COLOR.a, 0.0, 1.0);
	vec3 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_xz = world_position.xz;

	float wave = sin(world_position.x * wave_scale + TIME * wave_speed);
	wave += cos(world_position.z * wave_scale * 0.72 - TIME * wave_speed * 0.75);
	wave *= 0.5;
	v_wave = wave;
	VERTEX.y += wave * wave_height * smoothstep(0.18, 0.82, v_water);
}

void fragment() {
	float water_mix = smoothstep(0.14, 0.80, v_water);
	float ripple = sin((v_world_xz.x + v_world_xz.y) * 4.2 + TIME * 1.45) * 0.5 + 0.5;
	float broad_ripple = sin(v_world_xz.x * 0.82 - v_world_xz.y * 0.61 + TIME * 0.48) * 0.5 + 0.5;
	float depth_hint = clamp(COLOR.g * 1.40 + broad_ripple * 0.16 + v_wave * 0.06, 0.0, 1.0);
	vec3 water = mix(deep_color.rgb, shallow_color.rgb, depth_hint);
	water = mix(water, shallow_color.rgb, ripple * 0.13);

	float shore = (
		1.0 - smoothstep(0.018, 0.16, abs(v_water - 0.52))
	);
	float glint = smoothstep(0.86, 0.98, ripple) * 0.16 * water_mix;
	vec3 base = mix(COLOR.rgb, water, water_mix);
	base = mix(base, foam_color.rgb, clamp(shore * 0.31 + glint, 0.0, 0.42));

	float dither = ordered_dither(FRAGCOORD.xy) - 0.5;
	base += dither * dither_strength;
	base = floor(base * 44.0 + 0.35) / 44.0;

	ALBEDO = clamp(base, vec3(0.0), vec3(1.0));
	ROUGHNESS = mix(0.92, 0.20, water_mix);
	SPECULAR = mix(0.08, 0.46, water_mix);
}
