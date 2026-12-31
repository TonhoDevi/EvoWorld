shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

// Particulas suaves (petalas e motes) em billboard, desenhadas por uma MultiMesh.
//   COLOR.rgba = cor e intensidade; INSTANCE_CUSTOM = (forma, rotacao, 0, 0).
// forma 0 = mote redondo e macio; forma 1 = petala alongada com ponta.

varying vec4 v_tint;
varying float v_shape;

void vertex() {
	v_tint = COLOR;
	v_shape = INSTANCE_CUSTOM.x;
	float spin = INSTANCE_CUSTOM.y;
	float cs = cos(spin);
	float sn = sin(spin);
	vec2 corner = vec2(VERTEX.x * cs - VERTEX.y * sn, VERTEX.x * sn + VERTEX.y * cs);
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 world = centre + right * corner.x * scale.x + up * corner.y * scale.y;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float soft = pow(clamp(1.0 - length(p), 0.0, 1.0), 1.7);
	// Petala: elipse estreita cuja largura cai para zero nas pontas.
	float along = abs(p.y);
	float width = (1.0 - along * along) * 0.62;
	float petal = pow(clamp(1.0 - abs(p.x) / max(width, 0.001), 0.0, 1.0), 0.9)
		* (1.0 - along * along);
	float shape = mix(soft, petal, clamp(v_shape, 0.0, 1.0));
	ALBEDO = v_tint.rgb;
	ALPHA = clamp(shape * v_tint.a, 0.0, 1.0);
}
