shader_type spatial;

render_mode diffuse_lambert, specular_disabled, cull_disabled, shadows_disabled;

uniform float daylight : hint_range(0.0, 1.0) = 1.0;
uniform float rainfall : hint_range(0.0, 2.0) = 1.0;
uniform float temperature : hint_range(-20.0, 50.0) = 22.0;
uniform vec4 night_tint : source_color = vec4(0.055, 0.070, 0.125, 1.0);
uniform int palette_levels : hint_range(4, 16) = 8;

void vertex() {
	if (COLOR.b > 0.35 && COLOR.r < 0.12) {
		VERTEX.y += sin(TIME * 1.25 + VERTEX.x * 1.7 + VERTEX.z * 1.3) * 0.018;
	}
}

void fragment() {
	vec3 albedo = COLOR.rgb;
	float exposure = 0.45 + daylight * 0.55;
	albedo *= exposure;
	albedo = mix(night_tint.rgb, albedo, smoothstep(0.0, 1.0, daylight));
	if (rainfall > 1.4) {
		albedo *= 0.92;
	}
	if (temperature > 28.0) {
		albedo = mix(albedo, vec3(albedo.r * 1.08, albedo.g * 0.92, albedo.b * 0.82), 0.20);
	}
	albedo = floor(albedo * float(palette_levels)) / float(palette_levels);
	ALBEDO = clamp(albedo, 0.0, 1.0);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
