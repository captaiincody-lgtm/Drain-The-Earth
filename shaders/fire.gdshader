// Torch fire: a camera-facing sheet with a flickering flame made of rising noise, white-hot at the
// core and cooling to orange and red at the tips.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
vec3 _lin(vec3 c) { c = max(c, vec3(0.0)); vec3 lo = min(c, vec3(1.0)); return mix(lo / 12.92, pow((lo + 0.055) / 1.055, vec3(2.4)), step(0.04045, lo)) + (c - lo); } // display colour → linear (Forward+)
uniform float seed = 0.0;
uniform float strength = 1.0;
float hs(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 19.19); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hs(i), hs(i + vec2(1.0, 0.0)), f.x), mix(hs(i + vec2(0.0, 1.0)), hs(i + vec2(1.0, 1.0)), f.x), f.y); }
float fbm(vec2 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { s += vn(p) * a; p = p * 2.03 + 7.1; a *= 0.5; } return s; }
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 dir = normalize(vec3(cam.x - o.x, 0.0, cam.z - o.z) + vec3(1e-4, 0.0, 0.0));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), dir));
	float sc = length(MODEL_MATRIX[1].xyz);
	vec3 w = o + right * VERTEX.x * sc + vec3(0.0, VERTEX.y * sc, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y); // y = 0 at the base
	float t = TIME * 2.4 + seed;
	float n = fbm(vec2(uv.x * 3.2 + seed, uv.y * 2.6 - t));
	float n2 = fbm(vec2(uv.x * 6.0 - seed, uv.y * 5.0 - t * 1.7));
	float sway = (n - 0.5) * 0.35 * uv.y + sin(t * 0.7 + uv.y * 3.0) * 0.03 * uv.y;
	float w = 0.42 * pow(clamp(1.0 - uv.y, 0.0, 1.0), 0.85) * (0.7 + 0.6 * n2) + 0.02;
	float d = abs(uv.x - 0.5 + sway) / w;
	float body = smoothstep(1.0, 0.35, d) * smoothstep(0.0, 0.08, uv.y);
	float heat = body * (1.0 - uv.y * (0.65 + n * 0.5));
	heat = clamp(heat * 1.4, 0.0, 1.0);
	vec3 c = mix(vec3(0.7, 0.08, 0.0), vec3(1.0, 0.45, 0.05), smoothstep(0.05, 0.4, heat));
	c = mix(c, vec3(1.0, 0.85, 0.45), smoothstep(0.45, 0.75, heat));
	c = mix(c, vec3(1.0, 0.95, 0.8), smoothstep(0.9, 1.0, heat) * 0.6);
	// flicker
	float fl = 0.85 + 0.15 * sin(t * 5.3) * sin(t * 3.1 + seed);
	// drawn as an opaque-ish colour, not added light: added light washes out to white against a daytime sky
	ALBEDO = _lin(c * (0.9 + 0.2 * fl));
	ALPHA = smoothstep(0.02, 0.35, heat) * strength * (0.85 + 0.15 * fl);
}
