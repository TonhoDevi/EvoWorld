shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec4 fur_highlight : source_color = vec4(1.0, 0.92, 0.68, 1.0);
uniform vec4 feature_color : source_color = vec4(0.025, 0.040, 0.038, 1.0);

varying float v_role;
varying vec3 v_fur;
varying float v_height;

float ordered_dither(vec2 position) {
	vec2 tile = mod(floor(position), 4.0);
	return mod(tile.x * 4.0 + tile.y, 16.0) / 16.0;
}

void vertex() {
	v_role = UV2.y;
	v_fur = COLOR.rgb;
	v_height = smoothstep(0.0, 1.25, VERTEX.y);
}

void fragment() {
	vec3 base = v_fur;
	if (v_role > 0.5 && v_role < 1.5) {
		base = mix(v_fur, fur_highlight.rgb, 0.12);
		base *= 1.08;
	} else if (v_role > 1.5 && v_role < 2.5) {
		base = mix(v_fur, fur_highlight.rgb, 0.82);
	} else if (v_role > 2.5 && v_role < 3.5) {
		base = feature_color.rgb;
	} else if (v_role > 3.5 && v_role < 4.5) {
		base = v_fur * vec3(0.48, 0.54, 0.50);
	} else if (v_role > 4.5) {
		base = vec3(0.035, 0.065, 0.050);
	}

	float dither = ordered_dither(FRAGCOORD.xy) - 0.5;
	base += dither * 0.006;
	ALBEDO = clamp(base, vec3(0.0), vec3(1.0));
	ROUGHNESS = mix(0.82, 0.98, step(4.5, v_role));
	SPECULAR = 0.08;
}
