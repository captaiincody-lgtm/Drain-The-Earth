// Palm trees, Wind Waker-style: the Blender trunk's stacked cups (lighter lips, from its vertex colours)
// and broad notched leaves, lighter on top, darker underneath, sun-bleached at the tips. Fronds sway.
shader_type spatial;
render_mode cull_disabled;
uniform float mode = 0.0; // 0 trunk, 1 fronds
uniform vec4 albedo : source_color = vec4(1.0);
uniform float amt = 0.0;
uniform float stiff = 1.0;
varying float tree;
varying float up;
void vertex() {
	tree = fract(MODEL_MATRIX[3].x * 0.137 + MODEL_MATRIX[3].z * 0.291);
	up = NORMAL.y;
	if (mode > 0.5) {
		float ph = MODEL_MATRIX[3].x * 0.31 + MODEL_MATRIX[3].z * 0.17;
		float hgt = max(VERTEX.y + 1.2, 0.0) + length(VERTEX.xz) * 0.4;
		VERTEX.x += sin(TIME * 1.3 + ph + hgt * stiff) * hgt * amt;
		VERTEX.z += cos(TIME * 1.1 + ph * 1.7 + hgt * stiff) * hgt * amt * 0.6;
	}
}
void fragment() {
	vec3 c = albedo.rgb * COLOR.rgb;
	c *= mix(0.92, 1.08, tree); // each tree a slightly different shade
	if (mode > 0.5) {
		bool top = FRONT_FACING == (up > 0.0);
		if (!top) c *= vec3(0.62, 0.7, 0.62);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
void light() {
	float ndl = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += LIGHT_COLOR * smoothstep(0.0, 0.08, ndl) * smoothstep(0.2, 0.75, ATTENUATION) / PI;
	else DIFFUSE_LIGHT += LIGHT_COLOR * min(ATTENUATION, 1.0) * smoothstep(0.0, 0.5, ndl) / PI;
}
