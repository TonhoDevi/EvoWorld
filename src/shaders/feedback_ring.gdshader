shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

// Anel/disco suave deitado no chao. Uma MultiMesh desenha todos os aneis:
//   COLOR.rgb = cor, COLOR.a = intensidade (ja inclui o fade);
//   INSTANCE_CUSTOM = (progresso 0..1, raio inicial, raio final, preenchimento).
// Os raios sao fracoes do meio-lado do quad (1.0 = borda).

uniform float thickness : hint_range(0.02, 0.3) = 0.075;

varying vec4 v_tint;
varying vec4 v_ring;

void vertex() {
	v_tint = COLOR;
	v_ring = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float radius = mix(v_ring.y, v_ring.z, clamp(v_ring.x, 0.0, 1.0));
	float band = (d - radius) / thickness;
	float ring = exp(-band * band);
	float disc = v_ring.w * pow(clamp(1.0 - d / max(radius + 0.18, 0.05), 0.0, 1.0), 1.6);
	float edge = 1.0 - smoothstep(0.82, 1.0, d);
	float a = (ring + disc) * edge * v_tint.a;
	ALBEDO = v_tint.rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}
