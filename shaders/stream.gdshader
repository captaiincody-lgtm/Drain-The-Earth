// The water stream into the pump, and the arc poured into the depot.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
vec3 _lin(vec3 c) { c = max(c, vec3(0.0)); vec3 lo = min(c, vec3(1.0)); return mix(lo / 12.92, pow((lo + 0.055) / 1.055, vec3(2.4)), step(0.04045, lo)) + (c - lo); } // display colour → linear (Forward+)
uniform float t_game;
uniform float len = 1.0;
uniform float on = 0.0;
uniform float spd = 5.0;
float hh2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hh2(i), hh2(i + vec2(1.0, 0.0)), f.x), mix(hh2(i + vec2(0.0, 1.0)), hh2(i + vec2(1.0, 1.0)), f.x), f.y); }
void fragment() {
	float s = UV.x * len * 2.2 - t_game * spd;
	float st = vn(vec2(s, UV.y * 5.0)) * 0.6 + vn(vec2(s * 2.3, UV.y * 11.0)) * 0.4;
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	vec3 c = mix(vec3(0.28, 0.68, 0.95), vec3(0.92, 0.98, 1.0), clamp(rim * 0.8 + smoothstep(0.55, 0.85, st) * 0.6, 0.0, 1.0));
	ALBEDO = c;
	ALPHA = (0.5 + rim * 0.4 + st * 0.15) * on * smoothstep(0.0, 0.05, UV.x) * smoothstep(1.0, 0.93, UV.x);
}
