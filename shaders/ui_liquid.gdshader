// The tank bar as a liquid: it fills left to right with a sloshing, wavy front edge, a lighter
// surface band, drifting bubbles and a soft shimmer, so the tank looks like it's filling up.
shader_type canvas_item;
uniform vec4 a : source_color = vec4(0.16, 0.55, 0.9, 1.0);
uniform vec4 b : source_color = vec4(0.35, 0.85, 1.0, 1.0);
uniform float level = 0.0;   // 0..1, already smoothed
uniform float flow = 0.0;    // 0..1, how fast it's filling (makes the front churn)
uniform float aspect = 20.0; // width / height of the bar
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 uv = UV;
	float t = TIME;
	// the wavy front: a couple of travelling waves, churning more while water pours in
	float amp = (0.012 + 0.025 * flow) / max(aspect / 20.0, 0.5);
	float front = level + amp * (sin(uv.y * 9.0 + t * 7.0) + 0.6 * sin(uv.y * 17.0 - t * 11.0)) * step(0.001, level) * step(level, 0.999);
	float edge = 0.004;
	float inside = smoothstep(front + edge, front - edge, uv.x);
	if (inside <= 0.0) discard;
	vec3 col = mix(a.rgb, b.rgb, uv.x);
	// depth shading: darker at the bottom, a bright surface line along the top
	col *= 0.85 + 0.3 * (1.0 - uv.y);
	float surf = smoothstep(0.24, 0.0, uv.y + 0.03 * sin(uv.x * aspect * 1.3 - t * 4.0));
	col = mix(col, vec3(0.85, 0.97, 1.0), surf * 0.45);
	// a foamy glow at the front edge
	float fe = smoothstep(0.05 / aspect * 20.0 * 0.4, 0.0, front - uv.x);
	col = mix(col, vec3(0.9, 0.98, 1.0), fe * (0.35 + 0.4 * flow));
	// bubbles rising and drifting back from the front
	vec2 g = vec2(uv.x * aspect, uv.y);
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		vec2 q = g * vec2(1.0, 1.0) + vec2(t * (0.6 + fi * 0.3), t * (0.35 + fi * 0.15));
		vec2 c = floor(q);
		vec2 o = vec2(h21(c + fi * 7.0), h21(c + fi * 13.0 + 3.0));
		float r = length(fract(q) - o);
		float on = step(0.75, h21(c + fi));
		col += vec3(0.6, 0.85, 1.0) * smoothstep(0.12, 0.05, r) * on * 0.35;
	}
	// a slow shimmer
	col += 0.05 * sin(uv.x * aspect * 0.8 + t * 2.0 + uv.y * 3.0);
	COLOR = vec4(col, inside * a.a);
}
