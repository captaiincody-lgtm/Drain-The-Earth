// Every lake and the sea. The coarse mesh covers the whole basin (one vertex per 24 m grid point, each
// finding its own lake's level); around the player a 1 m patch carries real waves: open-water chop,
// breakers that crash on the shore, the swash that runs up the sand, and splash rings.
// Painted Wind Waker-style: flat bands of turquoise to deep blue by depth, patches of white squiggle
// foam drifting on the surface, crisp foam rings pulsing out from every shore, hard sun glints.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/waves.gdshaderinc"
#include "res://shaders/toon.gdshaderinc"
uniform sampler2D nmap : filter_linear_mipmap, repeat_enable;
uniform sampler2D foam : filter_linear_mipmap, repeat_enable;
global uniform float sick; // (Clean the Earth) murky brown-green, with oily sheen, until it's cleaned
uniform float sea_slot = -1.0;
uniform float t_game = 0.0;
uniform float is_patch = 0.0;
uniform vec3 patch_c = vec3(0.0, 0.0, -1.0); // centre x, z, half-size
uniform vec3 fade_c = vec3(0.0, 0.0, -1.0);  // where the detailed waves fade out (the outer wave ring)
uniform vec3 hole_c = vec3(0.0, 0.0, -1.0);  // the outer ring leaves a hole here for the fine patch
uniform vec3 sun_dir = vec3(0.55, 0.75, 0.35);
uniform vec3 sky_h : source_color = vec3(0.84, 0.925, 1.0);
uniform vec3 sky_t : source_color = vec3(0.31, 0.62, 0.88);
uniform float night = 0.0;
varying vec3 wpos;
varying float vlake;
varying float vfoam;
varying float vthin;
varying float vdry;
varying vec3 vnrm;

bool wet(ivec2 c) { return c.x >= 0 && c.y >= 0 && c.x < GN && c.y < GN && lake_level(c) > H(c) + 0.02; }

// the water level at p: the highest wet corner of its grid cell, or failing that, of the cells around it
float level_near(vec2 p, out float slot) {
	vec2 f = gridf(p);
	ivec2 i = ivec2(floor(f));
	float best = -1e9;
	slot = -1.0;
	for (int r = 1; r <= 2; r++) {
		for (int dj = 1 - r; dj <= r; dj++) {
			for (int di = 1 - r; di <= r; di++) {
				ivec2 c = i + ivec2(di, dj);
				if (wet(c)) { float L = lake_level(c); if (L > best) { best = L; slot = lake_slot(c); } }
			}
		}
		if (slot > -0.5) break;
	}
	return best;
}

void vertex() {
	vfoam = 0.0;
	vdry = 0.0;
	vnrm = vec3(0.0, 1.0, 0.0);
	if (is_patch > 0.5) {
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float slot;
		float L = level_near(w.xz, slot);
		float g = base_at(w.xz);
		if (L < -1e8) {
			vdry = 1.0;
			vlake = 0.0;
			VERTEX.y = g - 50.0 - MODEL_MATRIX[3].y;
			wpos = vec3(w.x, g - 50.0, w.z);
			vthin = 0.0;
		} else {
			float depth = L - g;
			vec3 fc = fade_c.z > 0.0 ? fade_c : patch_c;
			float e = max(abs(w.x - fc.x), abs(w.z - fc.y));
			float fade = smoothstep(fc.z, fc.z - 48.0, e);
			float sea = abs(slot - sea_slot) < 0.5 ? 1.0 : 0.0;
			vlake = 1.0 - sea;
			float fm;
			float hgt = wave_total(w.xz, t_game, depth, sea, fade, fm);
			float f2;
			float hx = wave_total(w.xz + vec2(0.6, 0.0), t_game, depth, sea, fade, f2);
			float hz = wave_total(w.xz + vec2(0.0, 0.6), t_game, depth, sea, fade, f2);
			vnrm = normalize(vec3(-(hx - hgt) / 0.6, 1.0, -(hz - hgt) / 0.6));
			vfoam = fm;
			float y = L + hgt;
			VERTEX.y = y - MODEL_MATRIX[3].y;
			wpos = vec3(w.x, y, w.z);
			vthin = y - (g + detail_at(w.xz) * fade);
		}
	} else {
		ivec2 c = ivec2(UV + 0.5);
		float h = H(c), y, depth = 0.0, slot = lake_slot(c), lv = lake_level(c);
		vlake = 0.0;
		if (lv > h + 0.02) { y = lv; depth = lv - h; vlake = abs(slot - sea_slot) < 0.5 ? 0.0 : 1.0; }
		else {
			float best = -1e9, bs = -1.0;
			ivec2 nb[4] = ivec2[](ivec2(-1, 0), ivec2(1, 0), ivec2(0, -1), ivec2(0, 1));
			for (int q = 0; q < 4; q++) {
				ivec2 d = c + nb[q];
				if (wet(d)) { float L = lake_level(d); if (L > best) { best = L; bs = lake_slot(d); } }
			}
			if (bs > -0.5) { y = best; vlake = abs(bs - sea_slot) < 0.5 ? 0.0 : 1.0; } else y = h - 60.0;
		}
		vec3 p = vec3(VERTEX.x, y, VERTEX.z);
		float sk = vlake > 0.5 ? 0.15 : 1.0;
		float s0 = swell(p.xz, t_game, depth) * sk;
		p.y += s0;
		// the far-off swells get proper normals, so the rolling hills catch the light from the beach
		float sx = swell(p.xz + vec2(6.0, 0.0), t_game, depth) * sk;
		float sz = swell(p.xz + vec2(0.0, 6.0), t_game, depth) * sk;
		vnrm = normalize(vec3(-(sx - s0) / 6.0, 1.0, -(sz - s0) / 6.0));
		vfoam = smoothstep(1.6, 2.6, s0) * 0.6; // whitecaps on the biggest far swells
		VERTEX = p;
		wpos = p;
		vthin = -1.0;
	}
}

float hAt(vec2 xz) {
	vec2 f = gridf(xz);
	ivec2 i = ivec2(floor(f)); vec2 t = f - vec2(i);
	return mix(mix(H(i), H(i + ivec2(1, 0)), t.x), mix(H(i + ivec2(0, 1)), H(i + ivec2(1, 1)), t.x), t.y);
}

vec2 h22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}
// distance to the nearest cell edge of a drifting Voronoi pattern: thin lines where it's small
float vedge(vec2 x, float t) {
	vec2 n = floor(x), f = fract(x);
	float d1 = 8.0, d2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = h22(n + g);
			o = 0.5 + 0.45 * sin(t + 6.2831 * o);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) d2 = d;
		}
	}
	return sqrt(d2) - sqrt(d1);
}

void fragment() {
	bool patch = is_patch > 0.5;
	if (patch && vdry > 0.01) discard;
	if (patch && hole_c.z > 0.0 && abs(wpos.x - hole_c.x) < hole_c.z - 2.0 && abs(wpos.z - hole_c.y) < hole_c.z - 2.0) discard;
	// the coarse mesh leaves a hole where the detailed patch is drawn
	if (!patch && patch_c.z > 0.0 && abs(wpos.x - patch_c.x) < patch_c.z - 1.0 && abs(wpos.z - patch_c.y) < patch_c.z - 1.0) discard;
	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	float dist = length(CAMERA_POSITION_WORLD - wpos);
	vec2 uv = wpos.xz;
	float T = t_game;
	float depth = patch ? max(vthin, 0.0) : wpos.y - hAt(uv);
	bool lake = vlake > 0.5;
	vec3 n = vnrm;
	if (patch) { // splash rings still ripple the surface
		float f0; float f1; float f2;
		float s0 = splash_h(uv, T, f0);
		float sx = splash_h(uv + vec2(0.15, 0.0), T, f1);
		float sz = splash_h(uv + vec2(0.0, 0.15), T, f2);
		n = normalize(n + vec3(-(sx - s0) / 0.15, 0.0, -(sz - s0) / 0.15) * 1.5);
	}
	// painted colours (sRGB, made linear): turquoise over sand, blue, then the deep ultramarine
	vec3 c_sh = lake ? s2l(vec3(0.36, 0.84, 0.62)) : s2l(vec3(0.2, 0.86, 0.88));
	vec3 c_mid = lake ? s2l(vec3(0.17, 0.6, 0.5)) : s2l(vec3(0.1, 0.56, 0.88));
	vec3 c_deep = lake ? s2l(vec3(0.07, 0.36, 0.38)) : s2l(vec3(0.05, 0.27, 0.72));
	vec3 col; float alpha;
	if (V.y > 0.0) {
		float d = max(depth, 0.0);
		vec3 base = mix(c_sh, c_mid, smoothstep(0.6, 2.4, d));
		base = mix(base, c_deep, smoothstep(5.0, 16.0, d));
		// the swells catch the sun on their near side: a gentle second tone
		float face = smoothstep(-0.02, 0.06, dot(n, normalize(sun_dir)) - 0.93);
		base *= mix(0.92, 1.06, face);
		// a little sky at grazing angles, so the horizon line melts into the haze
		float graze = 1.0 - smoothstep(0.01, 0.12, V.y);
		base = mix(base, sky_h, graze * 0.3);
		// (Clean the Earth) polluted: murky olive-brown, and rainbow slicks of oil drifting on it
		if (sick > 0.001) {
			vec3 murk = mix(s2l(vec3(0.42, 0.45, 0.3)), s2l(vec3(0.22, 0.26, 0.17)), smoothstep(0.6, 8.0, d));
			base = mix(base, murk, sick * 0.78);
			float sl = vnt(uv * 0.06 + vec2(T * 0.004, -T * 0.003));
			float slick = smoothstep(0.6, 0.64, sl) * (1.0 - smoothstep(0.66, 0.7, sl)) * step(0.5, vnt(uv * 0.013 + 3.0));
			vec3 rb = 0.5 + 0.5 * cos(6.2832 * (sl * 12.0 + vec3(0.0, 0.33, 0.67)));
			base = mix(base, base * 0.75 + rb * 0.12, slick * sick * 0.6);
		}
		// night: deep navy
		base = mix(base, base * vec3(0.18, 0.22, 0.38), night);
		col = base;
		// ---- surface foam: drifting patches of white squiggles (fading out far away)
		float far = 1.0 - smoothstep(60.0, 220.0, dist);
		float fm = 0.0;
		if (far > 0.0) {
			vec2 w = uv + vec2(vnt(uv * 0.07 + T * 0.02), vnt(uv * 0.07 - T * 0.017 + 5.0)) * 6.0;
			float e = vedge(w * 0.32 + vec2(T * 0.03, T * 0.018), T * 0.45);
			float lw = 0.05 + 0.03 * (1.0 - far);
			float lines = 1.0 - smoothstep(lw * 0.6, lw, e);
			// broken into short curly strokes, in scattered clusters (not a net over everything)
			float strokes = step(0.5, vnt(w * 0.9 + T * 0.05));
			float mask = smoothstep(0.52, 0.57, vnt(uv * 0.03 + vec2(T * 0.006, -T * 0.004)));
			fm = lines * strokes * mask * far * (lake ? 0.6 : 1.0);
		}
		// ---- shore foam: a solid white rim, and rings that pulse outward through the shallows
		// (sized by how fast the depth changes, so a wide sandbar barely awash doesn't turn all white)
		float dw = max(fwidth(d) * 3.0, 0.004);
		float rim = 1.0 - step(min(0.08 + 0.04 * vnt(uv * 0.9 + T * 0.1), dw * 6.0), d);
		float ring = step(0.9, sin(d * 6.0 - T * 1.6 + vnt(uv * 0.25) * 3.0)) * (1.0 - smoothstep(0.3, 0.9, d)) * step(0.45, vnt(uv * 0.6 + T * 0.05)) * step(0.02, fwidth(d) * 10.0);
		fm = max(fm, max(rim, ring));
		// breaking waves and whitecaps carry their own foam
		if (patch) fm = max(fm, step(0.45, vfoam * (0.7 + vnt(uv * 1.3 + T * 0.2) * 0.6)));
		else fm = max(fm, step(0.3, vfoam));
		vec3 fc = mix(vec3(1.0), vec3(0.2, 0.85, 0.95) * 0.8, night * 0.85); // (at night the churn glows: plankton)
		col = mix(col, fc, fm * (1.0 - 0.4 * night));
		// ---- hard little sun glints, twinkling on the wave faces
		vec3 R = reflect(-V, n);
		float sd = max(dot(R, normalize(sun_dir)), 0.0);
		float tw = step(0.6, vnt(uv * 2.5 + T * 1.5));
		col += mix(vec3(1.0, 0.97, 0.88), vec3(0.6, 0.7, 0.9), night) * (step(0.9985, sd) * 2.5 + step(0.993, sd) * tw * 1.2) * (1.0 - 0.6 * night);
		// see-through in the shallows, solid where it's deep
		alpha = mix(0.55, 0.96, smoothstep(0.2, 3.5, d));
		alpha = max(alpha, fm);
		alpha = mix(alpha, 1.0, max(graze, smoothstep(150.0, 900.0, dist)));
		if (patch) alpha *= smoothstep(0.0, 0.05, vthin); // the thin edge of the swash fades into the sand
	} else { // seen from below: a bright window straight up, mirror-dark at shallow angles
		float win = smoothstep(0.55, 0.85, -V.y);
		col = mix(c_deep * 1.2, s2l(vec3(0.6, 0.9, 0.95)), win) * (1.0 - 0.75 * night);
		col = mix(col, col * vec3(0.75, 0.7, 0.4), sick * 0.7);
		alpha = 0.93;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
