// Expanding rings on the water surface.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
vec3 _lin(vec3 c) { c = max(c, vec3(0.0)); vec3 lo = min(c, vec3(1.0)); return mix(lo / 12.92, pow((lo + 0.055) / 1.055, vec3(2.4)), step(0.04045, lo)) + (c - lo); } // display colour → linear (Forward+)
varying float vr;
varying float va;
void vertex() { vr = length(VERTEX.xz); va = COLOR.a; }
void fragment() {
	ALBEDO = _lin(vec3(0.95, 0.98, 1.0));
	ALPHA = va * smoothstep(0.8, 0.9, vr) * smoothstep(1.0, 0.92, vr);
}
