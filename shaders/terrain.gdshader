// The basin floor: the coarse 24 m mesh everywhere, and a 1.5 m patch with real relief around the player.
shader_type spatial;
render_mode cull_back;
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
	ALBEDO = c;
	ROUGHNESS = 0.93;
	METALLIC = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	float wd = sea_level - wp.y;
	if (wd > 0.0 && wd < 140.0) EMISSION = vec3(0.5, 0.8, 1.0) * caus(wp.xz, t_game) * exp(-wd / 22.0) * smoothstep(0.0, 0.6, wd) * max(N.y, 0.0) * 0.32 * (1.0 - smoothstep(25.0, 90.0, dist));
}
