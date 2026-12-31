shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform vec4 deep_color : source_color = vec4(0.065, 0.335, 0.54, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.21, 0.71, 0.64, 1.0);
uniform vec4 foam_color : source_color = vec4(0.89, 1.0, 0.96, 1.0);
uniform float wave_scale : hint_range(0.5, 8.0) = 2.05;
uniform float wave_speed : hint_range(0.0, 3.0) = 0.72;
uniform float wave_height : hint_range(0.0, 0.08) = 0.022;
uniform float rain : hint_range(0.0, 1.0) = 0.0;
uniform float motion : hint_range(0.0, 1.0) = 1.0;

varying float v_water;
varying vec2 v_world_xz;

void vertex() {
	v_water = clamp(COLOR.a, 0.0, 1.0);
	vec3 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_xz = world_position.xz;

	float wave = sin(world_position.x * wave_scale + TIME * motion * wave_speed);
	wave += cos(world_position.z * wave_scale * 0.72 - TIME * motion * wave_speed * 0.75);
	wave *= 0.5;
	VERTEX.y += wave * wave_height * smoothstep(0.18, 0.82, v_water);
}

void fragment() {
	vec2 p = v_world_xz;
	float t = TIME * motion;
	float swell = sin(p.x * 0.23 + sin(p.y * 0.31) + t * 0.42);
	float wave = sin(dot(p, vec2(2.1, 2.35)) + swell * 2.3 - t * 1.3);
	float wet = v_water + (wave + swell) * 0.035;
	float water_mix = smoothstep(0.34, 0.52, wet);
	float depth = smoothstep(-0.17, -0.018, UV.x + swell * 0.012);
	float lake = smoothstep(0.0, 0.025, UV.x);
	vec3 water = mix(deep_color.rgb, shallow_color.rgb, depth * 0.95 - lake * 0.46);
	water *= 0.96 + 0.045 * swell + 0.025 * wave;
	float glint = smoothstep(0.88, 1.0, wave) * smoothstep(0.79, 1.0, sin(p.x * 1.7 - p.y * 0.8 + t));
	glint *= smoothstep(0.12, 0.9, sin(p.x * 0.55 + 2.0 * swell) * cos(p.y * 0.5 + t * 0.5));
	if (rain > 0.0 && wet > 0.6) {
		vec2 tile = p * 0.61;
		vec2 offset = fract(sin(floor(tile) * mat2(vec2(18.1, 63.7), vec2(7.3, 29.2))) * 1321.2);
		float age = fract(t * 1.7 + offset.x + offset.y);
		float radius = length(fract(tile) - mix(vec2(0.3), vec2(0.7), offset));
		glint += (1.0 - smoothstep(0.008, 0.045, abs(radius - age * 0.3))) * (1.0 - age) * rain;
	}
	float shore = 1.0 - smoothstep(0.03, 0.12, abs(wet - 0.55));
	water = mix(water, foam_color.rgb, shore * 0.85 + glint * 0.36);
	vec3 base = mix(COLOR.rgb * 0.82, water, water_mix);
	ALBEDO = base;
	ROUGHNESS = 1.0;
}
