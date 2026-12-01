// Plants that sway in the current (kelp, sea fans, grass, palm fronds, anemones, tube worms).
shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_toon;
uniform float amt = 0.05;
uniform float stiff = 1.0;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness = 0.8;
uniform float unshaded_mix = 0.0;
uniform float use_vc = 0.0;
void vertex() {
	float ph = MODEL_MATRIX[3].x * 0.31 + MODEL_MATRIX[3].z * 0.17;
	float hgt = max(VERTEX.y, 0.0);
	VERTEX.x += sin(TIME * 1.3 + ph + hgt * stiff) * hgt * amt;
	VERTEX.z += cos(TIME * 1.1 + ph * 1.7 + hgt * stiff) * hgt * amt * 0.6;
}
void fragment() {
	vec3 c = albedo.rgb * mix(vec3(1.0), COLOR.rgb, use_vc);
	ALBEDO = c * (1.0 - unshaded_mix);
	EMISSION = c * unshaded_mix;
	ROUGHNESS = roughness;
}
