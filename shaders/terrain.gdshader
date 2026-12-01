// The basin floor: the coarse 24 m mesh everywhere, and a 1.5 m patch with real relief around the player.
shader_type spatial;
render_mode cull_back, diffuse_toon, specular_toon;
#include "res://shaders/common.gdshaderinc"
uniform float is_patch = 0.0;
uniform vec3 patch_c = vec3(0.0, 0.0, -1.0); // centre x, z, half-size
uniform float sea_level = 0.0;
uniform float t_game = 0.0;
varying vec3 wp;
varying vec3 vcol;

vec3 col_at(ivec2 c) { return texelFetch(cmap, c, 0).rgb; } // the Compatibility renderer lights in sRGB space
float wet_at(ivec2 c) {
	float h = H(c);
	if (h >= 0.0) return 0.0;
	float L = lake_level(c);
	if (L < -1e8) return 0.0;
	return L > h + 0.02 ? 1.0 : exp(-(h - L) / 1.5) * 0.8;
}
vec3 shade(ivec2 c) { float w = wet_at(c), f = 1.0 - 0.45 * w; vec3 b = col_at(c); return vec3(b.r * f, b.g * f, b.b * (f * 0.9 + 0.1 * w)); }

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (is_patch > 0.5) {
		float e = max(abs(w.x - patch_c.x), abs(w.z - patch_c.y));
		float fade = sm((patch_c.z - e) / 24.0);
		w.y = base_at(w.xz) + (fade > 0.0 ? detail_at(w.xz) * fade : 0.0);
		VERTEX.y = w.y - MODEL_MATRIX[3].y;
	}
	wp = w;
	vec2 f = clamp((w.xz + HALF) / CELL, vec2(0.0), vec2(float(GN) - 1.001));
	ivec2 i = ivec2(floor(f)); vec2 t = f - vec2(i);
	vcol = mix(mix(shade(i), shade(i + ivec2(1, 0)), t.x), mix(shade(i + ivec2(0, 1)), shade(i + ivec2(1, 1)), t.x), t.y);
}

void fragment() {
	if (is_patch < 0.5 && patch_c.z > 0.0 && abs(wp.x - patch_c.x) < patch_c.z - 1.0 && abs(wp.z - patch_c.y) < patch_c.z - 1.0) discard; // a metre of overlap: no seam at the patch edge
	vec3 N = normalize(cross(dFdy(wp), dFdx(wp)));
	if (N.y < 0.0) N = -N;
	float dist = length(CAMERA_POSITION_WORLD - wp);
	vec3 c = vcol;
	{ float g = vnt(wp.xz * 3.7) * 0.5 + vnt(wp.xz * 13.0) * 0.5; c *= 0.9 + g * 0.18; }
	{ // small bumps: sand ripples on flat ground, rough rock on slopes
		float rk = smoothstep(0.8, 0.5, N.y), bf = 1.0 - smoothstep(25.0, 90.0, dist);
		float bh = ((sin(dot(wp.xz, vec2(0.8, 0.6)) * 7.0 + vnt(wp.xz * 0.35) * 5.0) * 0.02 + vnt(wp.xz * 5.0) * 0.012) * (1.0 - rk)
			+ (vnt(wp.xz * 1.1 + wp.y * 0.6) * 0.14 + sin(wp.y * 3.1 + vnt(wp.xz * 0.25) * 3.0) * 0.05 + vnt(wp.xz * 4.0 + wp.y) * 0.03) * rk) * bf;
		vec3 dpx = dFdx(wp), dpy = dFdy(wp); float dbx = dFdx(bh), dby = dFdy(bh);
		vec3 r1 = cross(dpy, N), r2 = cross(N, dpx); float det = dot(dpx, r1);
		N = normalize(abs(det) * N - sign(det) * (dbx * r1 + dby * r2));
	}
	float dm = -wp.y;
	if (dm > 40.0) { float cc = abs(fract(dm / 500.0) - 0.5) * 500.0, maj = abs(fract(dm / 2000.0) - 0.5) * 2000.0; c *= 1.0 - (smoothstep(238.0, 246.0, cc) * 0.16 + smoothstep(985.0, 995.0, maj) * 0.16); }
	c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 0.75) * 0.92; // a touch less saturated, like the web version's tone mapping
	float rough = 0.93;
	// ---- the beach: wind ripples, grains, shells and pebbles, and wet sand that follows the waves
	float above = wp.y - sea_level;
	float beach = smoothstep(0.72, 0.9, N.y) * (1.0 - smoothstep(8.0, 16.0, above)) * smoothstep(-2.0, -0.3, above) * (1.0 - smoothstep(30.0, 110.0, dist));
	if (beach > 0.0) {
		vec2 q = wp.xz;
		float warp = vnt(q * 0.3) * 4.0 + vnt(q * 1.3) * 0.8;
		float rip = sin(dot(q, vec2(0.8, 0.6)) * 7.0 + warp);
		float rip2 = sin(dot(q, vec2(0.6, 0.8)) * 19.0 + warp * 2.0) * 0.5;
		vec3 sand = c * (1.0 + (rip * 0.07 + rip2 * 0.03) * (1.0 - smoothstep(8.0, 40.0, dist)));
		// grains: a soft sprinkle of darker and lighter specks (round, so they don't read as pixels)
		vec2 gq = q * 9.0;
		vec2 gc = floor(gq);
		float gh = fract(sin(dot(gc, vec2(12.9898, 78.233))) * 43758.5453);
		vec2 go = vec2(fract(gh * 71.3), fract(gh * 23.9)) * 0.6 + 0.2;
		float gd = smoothstep(0.16, 0.06, length(fract(gq) - go));
		sand *= 1.0 + (step(0.8, gh) * 0.1 - step(gh, 0.15) * 0.12) * gd * (1.0 - smoothstep(3.0, 12.0, dist));
		// shells and pebbles, here and there
		vec2 sc = floor(q * 1.6);
		float sh = fract(sin(dot(sc, vec2(39.3468, 11.135))) * 43758.5453);
		if (sh > 0.955) {
			vec2 so = vec2(fract(sh * 91.7), fract(sh * 37.3)) * 0.6 + 0.2;
			float r = length(fract(q * 1.6) - so) / (0.04 + 0.05 * fract(sh * 13.1));
			vec3 shc = sh > 0.985 ? vec3(0.98, 0.82, 0.8) : (sh > 0.97 ? vec3(0.97, 0.95, 0.9) : vec3(0.55, 0.52, 0.5));
			float ring = smoothstep(1.0, 0.75, r);
			sand = mix(sand, shc * (0.85 + 0.25 * smoothstep(0.9, 0.2, r)), ring * (1.0 - smoothstep(6.0, 25.0, dist)));
		}
		// the wet band: just above the water, darker sand that the swash keeps re-wetting, and a thin
		// lace of foam left where the last wave reached
		float swash = 0.08 + 0.07 * sin(t_game * 0.55 + q.x * 0.045 + vnt(q * 0.05) * 6.0) + 0.03 * sin(t_game * 1.3 + q.x * 0.11);
		float wetH = sea_level + swash;
		float wet = smoothstep(wetH + 0.22, wetH, wp.y);
		sand = mix(sand, sand * vec3(0.7, 0.69, 0.74), wet);
		float lace = smoothstep(0.018, 0.0, abs(wp.y - wetH - 0.025)) * (0.5 + 0.5 * vnt(q * 3.0));
		sand = mix(sand, vec3(0.96, 0.96, 0.94), lace * 0.45);
		sand *= 0.94; // a touch less glare on the dry sand
		c = mix(c, sand, beach);
		rough = mix(rough, 0.6, wet * beach);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	float wd = sea_level - wp.y;
	if (wd > 0.0 && wd < 140.0) EMISSION = vec3(0.5, 0.8, 1.0) * caus(wp.xz, t_game) * exp(-wd / 22.0) * smoothstep(0.0, 0.6, wd) * max(N.y, 0.0) * 0.32 * (1.0 - smoothstep(25.0, 90.0, dist));
}
