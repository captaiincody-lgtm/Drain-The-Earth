// Every lake and the sea. The coarse mesh covers the whole basin (one vertex per 24 m grid point, each
// finding its own lake's level); around the player a 1 m patch carries real waves: open-water chop,
// breakers that crash on the shore, the swash that runs up the sand, and splash rings.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/waves.gdshaderinc"
uniform sampler2D nmap : filter_linear_mipmap, repeat_enable;
uniform sampler2D foam : filter_linear_mipmap, repeat_enable;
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
	vec2 f = clamp((p + HALF) / CELL, vec2(0.0), vec2(float(GN) - 1.001));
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
	vec2 f = clamp((xz + HALF) / CELL, vec2(0.0), vec2(float(GN) - 1.001));
	ivec2 i = ivec2(floor(f)); vec2 t = f - vec2(i);
	return mix(mix(H(i), H(i + ivec2(1, 0)), t.x), mix(H(i + ivec2(0, 1)), H(i + ivec2(1, 1)), t.x), t.y);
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
	vec2 off = vec2(T * 0.012, T * 0.008);
	vec3 n1 = texture(nmap, uv / 7.3 + vec2(T * 0.021, T * 0.013) + off).xyz * 2.0 - 1.0;
	vec3 n2 = texture(nmap, uv / 19.0 + vec2(-T * 0.012, T * 0.018) + off).xyz * 2.0 - 1.0;
	vec3 n3 = texture(nmap, uv / 2.7 + vec2(T * 0.05, -T * 0.037) + off).xyz * 2.0 - 1.0;
	float k = 1.0 / (1.0 + dist / 90.0);
	vec3 rip = vec3((n1.x + n2.x * 0.9 + n3.x * 0.45) * k, 0.0, (n1.y + n2.y * 0.9 + n3.y * 0.45) * k);
	vec3 n = normalize(vnrm * 2.2 + rip);
	if (patch) { // fine splash ripples, sharper than the mesh can carry
		float f0; float f1; float f2;
		float s0 = splash_h(uv, T, f0);
		float sx = splash_h(uv + vec2(0.15, 0.0), T, f1);
		float sz = splash_h(uv + vec2(0.0, 0.15), T, f2);
		n = normalize(n + vec3(-(sx - s0) / 0.15, 0.0, -(sz - s0) / 0.15) * 1.5);
	}
	float depth = patch ? max(vthin, 0.0) : wpos.y - hAt(uv);
	bool lake = vlake > 0.5;
	vec3 shal = lake ? vec3(0.1, 0.55, 0.42) : vec3(0.04, 0.5, 0.58), deep = lake ? vec3(0.02, 0.2, 0.23) : vec3(0.008, 0.07, 0.22);
	vec3 col; float alpha;
	if (V.y > 0.0) {
		vec3 base = mix(shal, deep, 1.0 - exp(-max(depth, 0.0) / 7.0)) * (1.0 - 0.78 * night);
		float fres = 0.02 + 0.98 * pow(1.0 - max(dot(n, V), 0.0), 5.0);
		vec3 R = reflect(-V, n);
		vec3 sky = mix(sky_h, sky_t, smoothstep(0.0, 0.6, R.y));
		col = mix(base, sky, clamp(fres * 0.65, 0.0, 1.0));
		float sd = max(dot(R, normalize(sun_dir)), 0.0);
		col += mix(vec3(1.0, 0.95, 0.85), vec3(0.55, 0.65, 0.85), night) * (pow(sd, 250.0) * 3.5 + pow(sd, 24.0) * 0.12);
		float fn = texture(foam, uv / 6.0 + vec2(T * 0.015, 0.0)).r * 0.6 + texture(foam, uv / 2.3 - vec2(0.0, T * 0.03)).r * 0.4;
		float sh = 1.0 - smoothstep(0.0, 0.45, depth);
		float fm = clamp(smoothstep(0.45, 0.75, fn + sh * 0.5 - 0.2) * sh * 1.2, 0.0, 1.0);
		if (patch) fm = max(fm, smoothstep(0.25, 0.75, vfoam * (0.55 + fn * 0.9)));
		else fm = max(fm, smoothstep(0.82, 1.0, sin(depth * 14.0 - T * 2.2 + fn * 4.0)) * (1.0 - smoothstep(0.05, 0.7, depth)) * smoothstep(0.45, 0.65, fn) * 0.8);
		// at night the breaking foam glows: bioluminescent plankton lighting up where the water churns
		col = mix(col, mix(vec3(0.95, 0.98, 1.0), vec3(0.15, 0.75, 0.85) * (0.55 + 0.45 * sin(T * 1.7 + uv.x * 0.7)), night * 0.9), fm * (0.85 - 0.3 * night));
		alpha = max(mix(0.5, 0.92, 1.0 - exp(-max(depth, 0.0) / 2.5)), fm * 0.9);
		alpha = max(alpha, clamp(fres * 0.9, 0.0, 1.0));
		alpha = mix(alpha, 1.0, max(1.0 - smoothstep(0.015, 0.2, abs(V.y)), smoothstep(150.0, 900.0, dist)));
		if (patch) alpha *= smoothstep(0.0, 0.05, vthin); // the thin edge of the swash fades into the sand
	} else { // seen from below: a bright window straight up, mirror-dark at shallow angles
		float win = smoothstep(0.55, 0.85, -V.y);
		col = (mix(deep * 1.6, vec3(0.5, 0.8, 0.9), win) + vec3(0.15, 0.25, 0.3) * n.x * win) * (1.0 - 0.75 * night);
		alpha = 0.93;
	}
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(1.0 / 2.2));
	ALPHA = alpha;
}
