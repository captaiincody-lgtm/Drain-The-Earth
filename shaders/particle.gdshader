// Cartoon particles (Wind Waker style): camera-facing quads with crisp, cel-shaded shapes.
// INSTANCE_CUSTOM.x picks the shape: 0 a puff (splash, foam, sand: a round blob with a rim and a highlight),
// 1 a sparkle (a four-point star), 2 a cloud (smoke and dust: a lobed puff, lit on top), 3 a bubble (a ring
// with a glint), 4 confetti (a fluttering paper square). .y is a per-particle seed.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
vec3 _lin(vec3 c) { c = max(c, vec3(0.0)); vec3 lo = min(c, vec3(1.0)); return mix(lo / 12.92, pow((lo + 0.055) / 1.055, vec3(2.4)), step(0.04045, lo)) + (c - lo); } // display colour → linear (Forward+)
varying vec4 col;
varying vec4 cus;
void vertex() {
	col = COLOR;
	cus = INSTANCE_CUSTOM;
	float sc = length(MODEL_MATRIX[0].xyz);
	vec3 c = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float a = cus.y * 6.2831 + (cus.x > 0.5 && cus.x < 1.5 ? TIME * 2.0 : 0.0);
	vec2 v = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	POSITION = PROJECTION_MATRIX * vec4(c + vec3(v * sc, 0.0), 1.0);
}
void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d);
	float kind = floor(cus.x + 0.5);
	float edge = 0.0;      // 1 inside the shape
	vec3 c = col.rgb;
	if (kind < 0.5) { // a puff
		edge = 1.0 - step(0.42, r);
		float rim = step(0.33, r);
		float hl = 1.0 - step(0.12, length(d - vec2(-0.13, -0.13)));
		c = mix(c, c * 0.78, rim * 0.8);
		c = mix(c, vec3(1.0), hl * 0.7);
	} else if (kind < 1.5) { // a sparkle
		vec2 q = abs(d);
		float star = max(1.0 - (q.x * 7.0 + q.y * 1.15), 1.0 - (q.y * 7.0 + q.x * 1.15));
		edge = step(0.0, star) + (1.0 - step(0.1, r));
		c = mix(c, vec3(1.0, 1.0, 0.9), (1.0 - step(0.06, r)));
	} else if (kind < 2.5) { // a cloud
		float an = atan(d.y, d.x);
		float lobe = 0.39 + 0.035 * sin(an * 5.0 + cus.y * 40.0) + 0.02 * sin(an * 3.0 + cus.y * 17.0);
		edge = 1.0 - step(lobe, r);
		float lit = 1.0 - step(0.33, length(d + vec2(0.07, 0.08))); // lit from the upper left, a shadow crescent below
		c = mix(c * 0.72, min(c * 1.15 + 0.05, vec3(1.0)), lit);
	} else if (kind < 3.5) { // a bubble
		edge = step(0.3, r) * (1.0 - step(0.42, r)) + (1.0 - step(0.07, length(d - vec2(-0.14, -0.14))));
		c = mix(c, vec3(1.0), 1.0 - step(0.07, length(d - vec2(-0.14, -0.14))));
	} else { // confetti
		float fl = abs(sin(TIME * 9.0 + cus.y * 30.0));
		edge = step(abs(d.x), 0.3 * fl + 0.04) * step(abs(d.y), 0.22);
		c = c * (0.75 + 0.35 * fl);
	}
	if (edge < 0.5) discard;
	ALBEDO = _lin(c);
	ALPHA = col.a;
}
