shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

// Fio de luz do Sussurrar: uma fita de malha estatica (UV.x = ao longo, UV.y =
// -1..1 de lado) curvada no vertex shader entre dois pontos do mundo. O no
// que a desenha fica na origem sem rotacao, entao local == mundo.

uniform vec3 start_point = vec3(0.0);
uniform vec3 end_point = vec3(4.0, 0.0, 0.0);
uniform float arc_height = 0.9;
uniform float half_width = 0.07;
uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.42, 1.0);
uniform float alpha = 1.0;
uniform float grow = 1.0;
uniform float flow_speed = 0.9;
uniform float sway = 0.1;

varying vec2 v_uv;

vec3 curve(float u) {
	vec3 base = mix(start_point, end_point, u);
	float lift = sin(u * 3.14159265) * arc_height;
	float side = sin(u * 9.0 - TIME * flow_speed * 2.2) * sway * sin(u * 3.14159265);
	return base + vec3(side * 0.6, lift + abs(side) * 0.3, side * 0.4);
}

void vertex() {
	float u = clamp(UV.x, 0.0, 1.0);
	vec3 p = curve(u);
	vec3 ahead = curve(min(u + 0.02, 1.0));
	vec3 behind = curve(max(u - 0.02, 0.0));
	vec3 tangent = normalize(ahead - behind + vec3(0.00001));
	vec3 view_back = INV_VIEW_MATRIX[2].xyz;
	vec3 side_dir = normalize(cross(tangent, view_back) + vec3(0.00001));
	float taper = 0.35 + 0.65 * sin(u * 3.14159265);
	VERTEX = p + side_dir * UV.y * half_width * taper;
	v_uv = UV;
}

void fragment() {
	float u = v_uv.x;
	float across = pow(clamp(1.0 - abs(v_uv.y), 0.0, 1.0), 1.5);
	float ends = smoothstep(0.0, 0.12, u) * smoothstep(1.0, 0.82, u);
	float revealed = 1.0 - smoothstep(grow - 0.1, grow, u);
	float shimmer = 0.72 + 0.28 * sin(u * 26.0 - TIME * flow_speed * 5.0);
	if (flow_speed <= 0.0) {
		shimmer = 0.85;
	}
	ALBEDO = tint.rgb;
	ALPHA = clamp(across * ends * revealed * shimmer * alpha * tint.a, 0.0, 1.0);
}
