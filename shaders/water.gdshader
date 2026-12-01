// Every lake and the sea, one mesh over the whole grid: each vertex finds its own lake's level.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
#include "res://shaders/common.gdshaderinc"
uniform sampler2D nmap : filter_linear_mipmap, repeat_enable;
uniform sampler2D foam : filter_linear_mipmap, repeat_enable;
uniform float sea_slot = -1.0;
uniform float t_game = 0.0;
uniform vec3 sun_dir = vec3(0.55, 0.75, 0.35);
uniform vec3 sky_h : source_color = vec3(0.84, 0.925, 1.0);
uniform vec3 sky_t : source_color = vec3(0.31, 0.62, 0.88);
varying vec3 wpos;
varying float vlake;

void vertex() {
	ivec2 c = ivec2(UV + 0.5);
	float h = H(c), y, depth = 0.0, slot = lake_slot(c), lv = lake_level(c);
	vlake = 0.0;
	if (lv > h + 0.02) { y = lv; depth = lv - h; vlake = slot == sea_slot ? 0.0 : 1.0; }
	else {
		float best = -1e9, bs = -1.0;
		ivec2 nb[4] = ivec2[](ivec2(-1, 0), ivec2(1, 0), ivec2(0, -1), ivec2(0, 1));
		for (int q = 0; q < 4; q++) {
			ivec2 d = c + nb[q];
			if (d.x < 0 || d.y < 0 || d.x >= GN || d.y >= GN) continue;
			float L = lake_level(d);
			if (L > H(d) + 0.02 && L > best) { best = L; bs = lake_slot(d); }
		}
		if (bs > -0.5) { y = best; vlake = bs == sea_slot ? 0.0 : 1.0; } else y = h - 60.0;
	}
	vec3 p = vec3(VERTEX.x, y, VERTEX.z);
	p.y += (sin(p.x * 0.06 + t_game * 0.9) * 0.5 + sin(p.z * 0.05 - t_game * 0.7) * 0.35 + sin((p.x + p.z) * 0.11 + t_game * 1.3) * 0.15) * 0.28 * clamp((depth - 1.0) / 10.0, 0.0, 1.0);
	VERTEX = p;
	wpos = p;
}

float hAt(vec2 xz) {
	vec2 f = clamp((xz + HALF) / CELL, vec2(0.0), vec2(float(GN) - 1.001));
	ivec2 i = ivec2(floor(f)); vec2 t = f - vec2(i);
	return mix(mix(H(i), H(i + ivec2(1, 0)), t.x), mix(H(i + ivec2(0, 1)), H(i + ivec2(1, 1)), t.x), t.y);
}

void fragment() {
	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	float dist = length(CAMERA_POSITION_WORLD - wpos);
	vec2 uv = wpos.xz;
	float T = t_game;
	vec2 off = vec2(T * 0.012, T * 0.008); // the whole ripple texture drifts slowly
	vec3 n1 = texture(nmap, uv / 7.3 + vec2(T * 0.021, T * 0.013) + off).xyz * 2.0 - 1.0;
	vec3 n2 = texture(nmap, uv / 19.0 + vec2(-T * 0.012, T * 0.018) + off).xyz * 2.0 - 1.0;
	vec3 n3 = texture(nmap, uv / 2.7 + vec2(T * 0.05, -T * 0.037) + off).xyz * 2.0 - 1.0;
	float k = 1.0 / (1.0 + dist / 90.0);
	vec3 n = normalize(vec3((n1.x + n2.x * 0.9 + n3.x * 0.45) * k, 2.2, (n1.y + n2.y * 0.9 + n3.y * 0.45) * k));
	float depth = wpos.y - hAt(uv);
	bool lake = vlake > 0.5;
	vec3 shal = lake ? vec3(0.1, 0.55, 0.42) : vec3(0.04, 0.5, 0.58), deep = lake ? vec3(0.02, 0.2, 0.23) : vec3(0.008, 0.07, 0.22);
	vec3 col; float alpha;
	{
		if (V.y > 0.0) {
			vec3 base = mix(shal, deep, 1.0 - exp(-max(depth, 0.0) / 7.0));
			float fres = 0.02 + 0.98 * pow(1.0 - max(dot(n, V), 0.0), 5.0);
			vec3 R = reflect(-V, n);
			vec3 sky = mix(sky_h, sky_t, smoothstep(0.0, 0.6, R.y));
			col = mix(base, sky, clamp(fres * 0.65, 0.0, 1.0));
			float sd = max(dot(R, normalize(sun_dir)), 0.0);
			col += vec3(1.0, 0.95, 0.85) * (pow(sd, 250.0) * 3.5 + pow(sd, 24.0) * 0.12);
			float fn = texture(foam, uv / 6.0 + vec2(T * 0.015, 0.0)).r * 0.6 + texture(foam, uv / 2.3 - vec2(0.0, T * 0.03)).r * 0.4;
			float sh = 1.0 - smoothstep(0.0, 0.45, depth);
			float lap = smoothstep(0.82, 1.0, sin(depth * 14.0 - T * 2.2 + fn * 4.0)) * (1.0 - smoothstep(0.05, 0.7, depth)) * smoothstep(0.45, 0.65, fn);
			float fm = clamp(smoothstep(0.45, 0.75, fn + sh * 0.5 - 0.2) * sh * 1.2 + lap * 0.8, 0.0, 1.0);
			col = mix(col, vec3(0.95, 0.98, 1.0), fm * 0.85);
			alpha = max(mix(0.5, 0.92, 1.0 - exp(-max(depth, 0.0) / 2.5)), fm * 0.9);
			alpha = max(alpha, clamp(fres * 0.9, 0.0, 1.0));
			alpha = mix(alpha, 1.0, max(1.0 - smoothstep(0.015, 0.2, abs(V.y)), smoothstep(150.0, 900.0, dist)));
		} else { // seen from below: a bright window straight up, mirror-dark at shallow angles
			float win = smoothstep(0.55, 0.85, -V.y);
			col = mix(deep * 1.6, vec3(0.5, 0.8, 0.9), win) + vec3(0.15, 0.25, 0.3) * n.x * win;
			alpha = 0.93;
		}
	}
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(1.0 / 2.2)); // these colours are linear; the Compatibility renderer writes sRGB
	ALPHA = alpha;
}
