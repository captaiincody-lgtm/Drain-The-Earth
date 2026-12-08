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
// the sea floor rounded off between grid points (a cubic B-spline), under water only (as G.floor_at)
float Hw(ivec2 c) { return texelFetch(hmap, ivec2(int(mod(float(c.x), float(GN - 1))), int(mod(float(c.y), float(GN - 1)))), 0).r; }
vec4 bsw(float t) { float t2 = t * t, t3 = t2 * t; return vec4((1.0 - t) * (1.0 - t) * (1.0 - t), 3.0 * t3 - 6.0 * t2 + 4.0, -3.0 * t3 + 3.0 * t2 + 3.0 * t + 1.0, t3) / 6.0; }
float floor_at(vec2 p) {
	float lin = base_at(p);
	float k = clamp((-lin - 3.0) / 6.0, 0.0, 1.0); k = k * k * (3.0 - 2.0 * k);
	if (k <= 0.0) return lin;
	vec2 f = gridf(p);
	ivec2 i = ivec2(floor(f)); vec2 t = f - vec2(i);
	vec4 wx = bsw(t.x), wz = bsw(t.y);
	float sum = 0.0;
	for (int b = 0; b < 4; b++) {
		ivec2 r = i + ivec2(0, b - 1);
		float row = Hw(r + ivec2(-1, 0)) * wx.x + Hw(r) * wx.y + Hw(r + ivec2(1, 0)) * wx.z + Hw(r + ivec2(2, 0)) * wx.w;
		sum += row * wz[b];
	}
	return mix(lin, sum, k);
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
uniform vec4 flat_sites[8]; // (as G.flat_sites) where the fine relief is smoothed away: Atlantis and the sea caves
float detail_at(vec2 p) {
	float x = p.x, z = p.y, m = 1.0;
	for (int k = 0; k < 8; k++) {
		vec4 f = flat_sites[k];
		if (f.w <= 0.0 || abs(x - f.x) > f.w || abs(z - f.y) > f.w) continue;
		m *= sm((length(p - f.xy) - f.z) / (f.w - f.z));
	}
	float ez74 = SHORE_Z - 74.0, ezb = SHORE_Z + 60.0;
	if (z > ez74 && z < ezb) m *= 1.0 - sm((z - ez74) / 12.0) * sm((ezb - z) / 12.0) * sm((x + 80.0) / 12.0) * sm((112.0 - x) / 12.0);
	if (m <= 0.0) return 0.0;
	float r = rock_at(p), b = base_at(p);
	float d = sin((x * 0.8 + z * 0.6) * 1.9 + vnl(x * 0.05, z * 0.05) * 5.0) * 0.045 + vnl(x * 0.13 + 17.0, z * 0.13 + 5.0) * 0.2 + vnl(x * 0.5 + 3.0, z * 0.5 + 1.0) * 0.05;
	if (b > 0.0) d *= 0.5;
	if (r > 0.01) {
		float n = vnl(x * 0.08 + 3.0, z * 0.08 + 9.0);
		float rk = pow(1.0 - abs(n), 2.0) - 0.3 + vnl(x * 0.3 + 1.0, z * 0.3 + 2.0) * 0.24 + vnl(x * 0.9 + 5.0, z * 0.9) * 0.06;
		d = mix(d, rk, r);
	}
	// the sea floor's own relief, below the first few metres: low dunes and megaripples on sediment;
	// on rock, ridged outcrops broken into ledges, with boulder lumps
	float A = sm((-b - 2.5) / 10.0);
	if (A > 0.0) {
		float dun = vnl(x * 0.035 + 31.0, z * 0.035 + 7.0) * 0.7 + sin((x * 0.6 + z * 0.8) * 0.12 + vnl(x * 0.02, z * 0.02) * 4.0) * 0.35 * sm(vnl(x * 0.012 + 5.0, z * 0.012 + 2.0) * 1.6 + 0.2);
		float n2 = vnl(x * 0.022 + 40.0, z * 0.022 + 11.0);
		float q = (pow(1.0 - abs(n2), 3.0) * 5.0 + vnl(x * 0.07 + 9.0, z * 0.07 + 3.0) * 1.2) / 1.4;
		float led = (floor(q) + sm((fract(q) - 0.35) / 0.3)) * 1.4;
		float lump = vnl(x * 0.18 + 2.0, z * 0.18 + 8.0) * 0.55 + vnl(x * 0.45, z * 0.45 + 4.0) * 0.18;
		d += A * mix(dun, led + lump - 2.0, sm((r - 0.05) / 0.5));
	}
	// (as in g.gd) knobbly ground at the 10-50 m scale below the shallows
	float A2 = sm((-b - 25.0) / 120.0);
	if (A2 > 0.0) {
		float wx = vnl(x * 0.006 + 11.0, z * 0.006 + 3.0) * 30.0;
		float wz = vnl(x * 0.006 + 7.0, z * 0.006 + 19.0) * 30.0;
		float rr = 1.0 - abs(vnl((x + wx) * 0.02 + 5.0, (z + wz) * 0.02 + 1.0));
		float hum = vnl((x + wx) * 0.045 + 2.0, (z + wz) * 0.045 + 9.0) * 0.6 + vnl(x * 0.09 + 4.0, z * 0.09 + 7.0) * 0.25;
		float amp = (1.5 + 6.0 * sm((-b - 200.0) / 1500.0)) * (0.45 + 0.55 * sm(vnl(x * 0.004 + 1.0, z * 0.004 + 2.0) * 1.5 + 0.3)) * (1.0 + 0.6 * r);
		d += A2 * (rr * rr * 1.6 - 0.55 + hum) * amp;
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
