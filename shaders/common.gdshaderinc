// Shared by the terrain and water: the 24 m height grid, the relief lattice, and lake levels.
#define GN 256
#define CELL 24.0
#define HALF 3060.0
#define SHORE_Z 60.0
// the world loops: grid coordinates wrap (the last row/column is the same place as the first)
vec2 gridf(vec2 p) { return mod((p + HALF) / CELL, float(GN - 1)); }
uniform sampler2D hmap : filter_nearest;     // terrain height per grid vertex
uniform sampler2D cmap : filter_nearest;     // terrain colour (sRGB) + rockiness
uniform sampler2D lattice : filter_nearest;  // 256² value-noise lattice (the CPU uses the same one)
uniform sampler2D owner_tex : filter_nearest; // lake slot per vertex (-1: none)
uniform sampler2D level_tex : filter_nearest; // water level per lake slot

float H(ivec2 c) { return texelFetch(hmap, clamp(c, ivec2(0), ivec2(GN - 1)), 0).r; }
float base_at(vec2 p) {
	vec2 f = gridf(p);
	ivec2 i = ivec2(floor(f)); vec2 t = f - vec2(i);
	if (t.x + t.y <= 1.0) return H(i) + (H(i + ivec2(1, 0)) - H(i)) * t.x + (H(i + ivec2(0, 1)) - H(i)) * t.y;
	float d = H(i + ivec2(1, 1));
	return d + (H(i + ivec2(0, 1)) - d) * (1.0 - t.x) + (H(i + ivec2(1, 0)) - d) * (1.0 - t.y);
}
float lat(int x, int z) { return texelFetch(lattice, ivec2(x & 255, z & 255), 0).r; }
float vnl(float x, float z) {
	int xi = int(floor(x)), zi = int(floor(z)); float fx = x - floor(x), fz = z - floor(z);
	float u = fx * fx * (3.0 - 2.0 * fx), v = fz * fz * (3.0 - 2.0 * fz);
	return mix(mix(lat(xi, zi), lat(xi + 1, zi), u), mix(lat(xi, zi + 1), lat(xi + 1, zi + 1), u), v) * 2.0 - 1.0;
}
float rock_at(vec2 p) {
	vec2 f = gridf(p);
	ivec2 i = ivec2(floor(f)); vec2 t = f - vec2(i);
	return mix(mix(texelFetch(cmap, i, 0).a, texelFetch(cmap, i + ivec2(1, 0), 0).a, t.x), mix(texelFetch(cmap, i + ivec2(0, 1), 0).a, texelFetch(cmap, i + ivec2(1, 1), 0).a, t.x), t.y);
}
float sm(float t) { t = clamp(t, 0.0, 1.0); return t * t * (3.0 - 2.0 * t); }
// small-scale relief: sand ripples, broken rock on slopes (G.detail_at does the same on the CPU)
float detail_at(vec2 p) {
	float x = p.x, z = p.y, m = 1.0;
	float ez74 = SHORE_Z - 74.0, ezb = SHORE_Z + 60.0;
	if (z > ez74 && z < ezb) m = 1.0 - sm((z - ez74) / 12.0) * sm((ezb - z) / 12.0) * sm((x + 80.0) / 12.0) * sm((112.0 - x) / 12.0);
	if (m <= 0.0) return 0.0;
	float r = rock_at(p), b = base_at(p);
	float d = sin((x * 0.8 + z * 0.6) * 1.9 + vnl(x * 0.05, z * 0.05) * 5.0) * 0.045 + vnl(x * 0.13 + 17.0, z * 0.13 + 5.0) * 0.2 + vnl(x * 0.5 + 3.0, z * 0.5 + 1.0) * 0.05;
	if (b > 0.0) d *= 0.5;
	if (r > 0.01) {
		float n = vnl(x * 0.08 + 3.0, z * 0.08 + 9.0);
		float rk = pow(1.0 - abs(n), 2.0) - 0.3 + vnl(x * 0.3 + 1.0, z * 0.3 + 2.0) * 0.24 + vnl(x * 0.9 + 5.0, z * 0.9) * 0.06;
		d = mix(d, rk, r);
	}
	return d * m;
}
float lake_level(ivec2 c) { float s = texelFetch(owner_tex, c, 0).r; return s < -0.5 ? -1e9 : texelFetch(level_tex, ivec2(int(s + 0.5), 0), 0).r; }
float lake_slot(ivec2 c) { return texelFetch(owner_tex, c, 0).r; }

// GLSL value noise + an animated caustic web (as in the web version)
float hh2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hh2(i), hh2(i + vec2(1.0, 0.0)), f.x), mix(hh2(i + vec2(0.0, 1.0)), hh2(i + vec2(1.0, 1.0)), f.x), f.y); }
// the same, from the lattice: stays precise far from the origin (the hash above smears into stripes there)
float vnt(vec2 p) { return vnl(p.x, p.y) * 0.5 + 0.5; }
float caus(vec2 p, float t) {
	float a = vnt(p * 1.5 + vec2(t * 0.35, t * 0.22)) + vnt(p * 2.3 + vec2(-t * 0.27, t * 0.31)) * 0.6;
	float b = vnt(p * 1.7 + vec2(-t * 0.3, -t * 0.2) + 3.1) + vnt(p * 2.6 + vec2(t * 0.24, -t * 0.33)) * 0.6;
	return pow(1.0 - abs(sin(a * 4.0)), 8.0) * 0.6 + pow(1.0 - abs(sin(b * 4.0)), 8.0) * 0.4;
}
