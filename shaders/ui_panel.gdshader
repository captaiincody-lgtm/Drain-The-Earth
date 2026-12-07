// The Workshop window's backdrop: deep water lit from above (slow caustics and a few light shafts),
// a faint hexagonal hull-plate pattern (the robot's workshop is a submarine at heart), bubbles rising
// up the sides, all inside the window's rounded corners. `size` is the rect in pixels.
shader_type canvas_item;
uniform vec2 size = vec2(980.0, 680.0);
uniform float radius = 19.0;
float rbox(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
float hexd(vec2 p) {
	vec2 r = vec2(1.0, 1.732);
	vec2 a = mod(p, r) - r * 0.5;
	vec2 b = mod(p - r * 0.5, r) - r * 0.5;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	g = abs(g);
	return max(g.x * 0.866 + g.y * 0.5, g.x);
}
void fragment() {
	vec2 px = UV * size;
	float d = rbox(px - size * 0.5, size * 0.5, radius);
	float inside = 1.0 - smoothstep(-1.0, 0.5, d);
	float t = TIME;
	vec3 c = mix(vec3(0.04, 0.14, 0.21), vec3(0.012, 0.045, 0.085), smoothstep(0.0, 1.0, UV.y));
	// caustics, strongest near the top
	float k = sin(px.x * 0.031 + sin(px.y * 0.022 + t * 0.4) * 2.2 + t * 0.3) * sin(px.y * 0.027 + sin(px.x * 0.019 - t * 0.35) * 2.4 - t * 0.25);
	c += vec3(0.25, 0.6, 0.7) * smoothstep(0.55, 1.0, k) * 0.07 * (1.0 - UV.y * 0.8);
	// light shafts
	float shaft = smoothstep(0.75, 1.0, sin(px.x * 0.012 + px.y * 0.004 + t * 0.07) * 0.5 + 0.5);
	c += vec3(0.2, 0.45, 0.55) * shaft * 0.035 * (1.0 - UV.y);
	// hull plates
	float h = hexd(px / 30.0);
	c += vec3(0.3, 0.75, 0.85) * (smoothstep(0.455, 0.49, h) - smoothstep(0.49, 0.5, h)) * 0.045;
	// bubbles rising up both sides
	for (int i = 0; i < 9; i++) {
		float fi = float(i);
		float side = mod(fi, 2.0) < 1.0 ? fract(fi * 0.137) * 70.0 + 14.0 : size.x - 14.0 - fract(fi * 0.291) * 70.0;
		float sp = 18.0 + fract(fi * 0.53) * 22.0;
		float y = size.y + 20.0 - mod(t * sp + fi * 173.0, size.y + 60.0);
		vec2 bp = vec2(side + sin(t * 1.3 + fi * 2.0) * 6.0, y);
		float r = 2.0 + fract(fi * 0.71) * 3.5;
		float dd = length(px - bp);
		c += vec3(0.6, 0.9, 1.0) * (smoothstep(r + 0.8, r, dd) - smoothstep(r - 0.6, r - 1.4, dd)) * 0.35 * smoothstep(0.0, 0.25, y / size.y);
	}
	// darker toward the edges
	c *= 1.0 - 0.35 * smoothstep(0.3, 0.75, length((UV - 0.5) * vec2(1.0, 1.3)));
	COLOR = vec4(c, inside * 0.97);
}
