// Light shafts from the surface, underwater.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float t_game;
uniform float on = 0.0;
varying float vd;
void vertex() { vd = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z; }
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float e = smoothstep(0.0, 0.45, uv.x) * smoothstep(1.0, 0.55, uv.x) * smoothstep(3.0, 14.0, vd);
	float f = pow(uv.y, 1.6) * smoothstep(1.0, 0.8, uv.y);
	float fl = 0.7 + 0.3 * sin(t_game * 1.3 + uv.x * 7.0);
	ALBEDO = vec3(0.55, 0.82, 1.0) * e * f * fl * 0.16 * on;
}
