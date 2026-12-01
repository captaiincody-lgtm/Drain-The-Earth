// Expanding rings on the water surface.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
varying float vr;
varying float va;
void vertex() { vr = length(VERTEX.xz); va = COLOR.a; }
void fragment() {
	ALBEDO = vec3(0.95, 0.98, 1.0);
	ALPHA = va * smoothstep(0.8, 0.9, vr) * smoothstep(1.0, 0.92, vr);
}
