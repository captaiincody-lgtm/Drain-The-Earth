// A little whirlpool where the pump drinks.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
vec3 _lin(vec3 c) { c = max(c, vec3(0.0)); vec3 lo = min(c, vec3(1.0)); return mix(lo / 12.92, pow((lo + 0.055) / 1.055, vec3(2.4)), step(0.04045, lo)) + (c - lo); } // display colour → linear (Forward+)
uniform float t_game;
uniform float on = 0.0;
varying vec2 vp;
void vertex() { vp = VERTEX.xz; }
void fragment() {
	float r = length(vp), a = atan(vp.y, vp.x);
	float sp = sin(a * 3.0 + log(r + 0.05) * 9.0 + t_game * 9.0);
	float m = smoothstep(0.45, 1.0, sp) * smoothstep(1.0, 0.6, r) * smoothstep(0.05, 0.25, r);
	ALBEDO = _lin(vec3(0.96, 0.99, 1.0));
	ALPHA = m * 0.55 * on + smoothstep(0.35, 0.0, r) * 0.18 * on;
}
