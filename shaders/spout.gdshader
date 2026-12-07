// The waterspout: a spinning, cel-shaded funnel of water.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
vec3 _lin(vec3 c) { c = max(c, vec3(0.0)); vec3 lo = min(c, vec3(1.0)); return mix(lo / 12.92, pow((lo + 0.055) / 1.055, vec3(2.4)), step(0.04045, lo)) + (c - lo); } // display colour → linear (Forward+)
uniform float on = 1.0;
float hs(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 19.19); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hs(i), hs(i + vec2(1.0, 0.0)), f.x), mix(hs(i + vec2(0.0, 1.0)), hs(i + vec2(1.0, 1.0)), f.x), f.y); }
void vertex() {
	float y = VERTEX.y / 60.0 + 0.5;
	VERTEX.x += sin(y * 5.0 + TIME * 1.3) * 2.5 * y;
	VERTEX.z += cos(y * 4.0 + TIME * 1.1) * 2.5 * y;
}
void fragment() {
	vec2 uv = vec2(UV.x * 6.0 - TIME * 2.2 + UV.y * 3.0, UV.y * 10.0 + TIME * 4.0);
	float n = vn(uv) * 0.6 + vn(uv * 2.7) * 0.4;
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	// cel bands: deep water, lighter water, and hard white foam streaks
	float band = step(0.45, n) + step(0.68, n);
	vec3 c = band < 0.5 ? vec3(0.28, 0.55, 0.72) : (band < 1.5 ? vec3(0.5, 0.78, 0.9) : vec3(0.97, 0.99, 1.0));
	c = mix(c, vec3(0.97, 0.99, 1.0), step(0.62, rim));
	ALBEDO = _lin(c);
	ALPHA = on * (band > 1.5 ? 0.95 : 0.55 + step(0.62, rim) * 0.35) * step(0.04, UV.y) * step(UV.y, 0.9);
}
