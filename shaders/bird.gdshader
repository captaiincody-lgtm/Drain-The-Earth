// Gulls: two triangles that flap.
shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_toon;
uniform vec4 albedo : source_color = vec4(0.965, 0.965, 0.965, 1.0);
void vertex() { VERTEX.y += abs(VERTEX.x) * sin(TIME * 7.0 + MODEL_MATRIX[3].x) * 0.5; }
void fragment() { ALBEDO = albedo.rgb; ROUGHNESS = 0.6; }
