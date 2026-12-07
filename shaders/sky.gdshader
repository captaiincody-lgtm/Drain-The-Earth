// The sky: a soft day gradient with a glowing sun and painterly flat clouds; warm at sunrise and
// sunset; at night a deep blue sky, a moon, a field of twinkling stars, the band of the galaxy with
// its dust lanes and coloured glow, and now and then a shooting star. Darkens as you go deep.
shader_type sky;

uniform vec3 sun_dir = vec3(0.55, 0.75, 0.35);
uniform vec3 moon_dir = vec3(-0.5, 0.6, -0.4);
uniform float night = 0.0;   // 0 day .. 1 night
uniform float dusk = 0.0;    // 0 .. 1 near sunrise / sunset
uniform float dark = 0.0;    // deep underground / underwater
uniform float murk = 0.0;    // (and seen from under filthy water: murky olive)
uniform float storm = 0.0;
uniform float cloud_t = 0.0; // cloud drift (game time)
uniform float star_rot = 0.0; // the sky turns through the night
uniform vec3 shoot_a = vec3(0.0, 1.0, 0.0);
uniform vec3 shoot_b = vec3(0.0, 1.0, 0.0);
uniform float shoot_t = -1.0;
uniform float pink = 0.0;     // tonight's sunset is pink and purple
uniform float rainbow = 0.0;  // after the rain

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}
float h21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float h21b(vec2 p) { return h21(p); }
float n2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
float n3(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm2(vec2 p) {
	float a = 0.5, s = 0.0;
	for (int i = 0; i < 5; i++) { s += a * n2(p); p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p; a *= 0.5; }
	return s;
}
float fbm3(vec3 p) {
	float a = 0.5, s = 0.0;
	for (int i = 0; i < 4; i++) { s += a * n3(p); p *= 2.03; a *= 0.5; }
	return s;
}
vec3 rot_y(vec3 v, float a) { float c = cos(a), s = sin(a); return vec3(c * v.x + s * v.z, v.y, -s * v.x + c * v.z); }

// stars: one candidate per cell of a 3D grid over the sphere
float stars(vec3 d, float scale, float thresh, float tm) {
	vec3 p = d * scale;
	vec3 c = floor(p);
	float h = h31(c);
	if (h < thresh) return 0.0;
	vec3 o = vec3(h31(c + 7.1), h31(c + 3.3), h31(c + 9.7)) * 0.7 + 0.15;
	float r = length(p - c - o);
	float b = (h - thresh) / (1.0 - thresh);
	float tw = 0.65 + 0.35 * sin(tm * (1.5 + h * 4.0) + h * 40.0);
	return smoothstep(0.11, 0.0, r) * b * b * tw * 3.0 + smoothstep(0.35, 0.0, r) * b * 0.15;
}

void sky() {
	vec3 v = normalize(EYEDIR);
	float y = v.y;
	vec3 sd = normalize(sun_dir);
	vec3 md = normalize(moon_dir);
	float sunUp = smoothstep(-0.12, 0.08, sd.y);

	// ---- day
	float sdot = max(dot(v, sd), 0.0);
	vec3 zen = vec3(0.13, 0.45, 0.93); // (Wind Waker blue: deep and saturated overhead, pale at the horizon)
	vec3 hor = vec3(0.66, 0.88, 1.0);
	float hy = pow(max(y, 0.0), 0.45);
	vec3 day = mix(hor, zen, hy);
	// a bright, hazy glow toward the sun
	day += vec3(1.0, 0.92, 0.75) * pow(sdot, 6.0) * 0.25;
	// warm horizon at sunrise and sunset, strongest toward the sun's side
	float az = pow(max(dot(normalize(vec3(v.x, 0.0, v.z) + 1e-4), normalize(vec3(sd.x, 0.0, sd.z) + 1e-4)), 0.0), 2.0);
	vec3 warm = mix(vec3(0.98, 0.55, 0.38), vec3(1.0, 0.78, 0.45), az);
	warm = mix(warm, mix(vec3(0.92, 0.42, 0.62), vec3(1.0, 0.62, 0.7), az), pink);
	float band = exp(-max(y, 0.0) * 5.0);
	day = mix(day, mix(vec3(0.42, 0.45, 0.7), warm, 0.35 + 0.65 * az), dusk * band * 0.9);
	day = mix(day, day * mix(vec3(0.85, 0.75, 0.85), vec3(0.75, 0.55, 0.95), pink), dusk * (1.0 - band) * mix(0.5, 0.8, pink));

	// ---- night
	vec3 nzen = vec3(0.012, 0.018, 0.05);
	vec3 nhor = vec3(0.05, 0.07, 0.14);
	vec3 nt = mix(nhor, nzen, hy);
	vec3 col = mix(day, nt, night);

	if (!AT_CUBEMAP_PASS) {
		// ---- the night sky: stars and the galaxy
		if (night > 0.01 && y > -0.05) {
			vec3 sv = rot_y(v, star_rot);
			vec3 gn = normalize(vec3(0.35, 0.42, 0.84)); // the galaxy's plane
			float gd = dot(sv, gn);
			float g = exp(-gd * gd / 0.032);
			vec3 core = normalize(vec3(0.6, 0.35, -0.72));
			float cg = pow(max(dot(sv, core), 0.0), 3.0);
			float dust = fbm3(sv * 6.0);
			float fine = fbm3(sv * 18.0 + 3.0);
			float lanes = smoothstep(0.42, 0.68, fbm3(sv * 9.0 + 11.0)) * exp(-gd * gd / 0.006);
			vec3 gc = mix(vec3(0.35, 0.40, 0.75), vec3(0.95, 0.78, 0.62), cg);
			gc = mix(gc, vec3(0.85, 0.45, 0.85), smoothstep(0.55, 0.8, n3(sv * 4.0 + 5.0)) * 0.6);
			gc = mix(gc, vec3(0.35, 0.75, 0.95), smoothstep(0.6, 0.85, n3(sv * 3.0 - 2.0)) * 0.5);
			float glow = g * (0.25 + 0.75 * dust) * (0.55 + 0.45 * fine) * (1.0 + 1.8 * cg) * (1.0 - 0.85 * lanes);
			vec3 gal = gc * glow * 0.9;
			float st = stars(sv, 140.0, 0.82, TIME) + stars(sv, 300.0, 0.9, TIME) * (0.5 + 1.5 * g) + stars(sv, 600.0, 0.93, TIME) * g * 1.5;
			vec3 starc = mix(vec3(0.8, 0.88, 1.0), vec3(1.0, 0.85, 0.7), h31(floor(sv * 140.0)));
			float horizonFade = smoothstep(-0.05, 0.25, y);
			col += (gal + starc * st) * night * horizonFade * (1.0 - storm);
			// a shooting star: a bright head with a fading tail
			if (shoot_t >= 0.0) {
				vec3 head = normalize(mix(shoot_a, shoot_b, shoot_t));
				vec3 tail = normalize(mix(shoot_a, shoot_b, max(shoot_t - 0.35, 0.0)));
				vec3 ab = head - tail;
				float k = clamp(dot(v - tail, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
				float dd = length(v - (tail + ab * k));
				float life = sin(clamp(shoot_t, 0.0, 1.0) * 3.14159);
				col += vec3(0.9, 0.95, 1.0) * smoothstep(0.004, 0.0, dd) * k * k * 2.5 * life * night;
				col += vec3(0.6, 0.8, 1.0) * smoothstep(0.012, 0.0, dd) * k * 0.4 * life * night;
			}
		}
		// ---- the moon: big (about four times its first size), a lit sphere (waxing gibbous) with dark maria and craters
		float mdot = dot(v, md);
		if (night > 0.01 && mdot > 0.99) {
			float rad = 0.049; // angular radius (radians)
			vec3 mr = normalize(cross(md, vec3(0.0, 1.0, 0.0)));
			vec3 mu = cross(mr, md);
			vec2 q = vec2(dot(v, mr), dot(v, mu)) / rad;
			float r2 = dot(q, q);
			if (r2 < 1.0) {
				vec3 nrm = mr * q.x + mu * q.y - md * sqrt(1.0 - r2);
				vec3 L = normalize(-md * 0.35 + mr * 0.94); // the sun, off to one side
				float lit = smoothstep(-0.05, 0.12, dot(nrm, L));
				vec2 sp = q * 1.0 + vec2(3.1, 7.4);
				float maria = smoothstep(0.48, 0.62, n3(vec3(sp * 1.6, 1.0)) * 0.65 + n3(vec3(sp * 3.7, 4.0)) * 0.35);
				float alb = mix(0.92, 0.55, maria);
				// craters: rimmed circles at two sizes
				for (int k = 0; k < 2; k++) {
					float sc = k == 0 ? 5.0 : 11.0;
					vec2 cq = q * sc;
					vec2 ci = floor(cq);
					float hh = h21(ci + float(k) * 17.0);
					vec2 co = vec2(h21(ci + 3.0), h21(ci + 9.0)) * 0.6 + 0.2;
					float cr = length(fract(cq) - co) / (0.15 + 0.25 * hh);
					float on = step(0.55, hh);
					alb *= 1.0 - on * (smoothstep(1.0, 0.6, cr) * 0.25 - smoothstep(0.85, 1.0, cr) * smoothstep(1.25, 1.0, cr) * 0.25);
				}
				alb *= 0.9 + 0.2 * n3(vec3(q * 40.0, 2.0));
				vec3 mc = vec3(0.95, 0.94, 0.88) * alb * (lit * 1.05 + 0.04); // a little earthshine on the dark side
				float edge = smoothstep(1.0, 0.96, r2);
				col = mix(col, mc, edge * night);
			}
		}
		if (night > 0.01) col += vec3(0.5, 0.6, 0.8) * pow(max(mdot, 0.0), 60.0) * 0.28 * night;
		// ---- Andromeda, about a billion years from now: a small tilted spiral, a few degrees across
		if (night > 0.01 && y > 0.0) {
			vec3 sv2 = rot_y(v, star_rot);
			vec3 ad = normalize(vec3(-0.55, 0.62, 0.56));
			if (dot(sv2, ad) > 0.98) {
				vec3 ar = normalize(cross(ad, vec3(0.0, 1.0, 0.0)));
				vec3 au = cross(ar, ad);
				vec2 g = vec2(dot(sv2, ar), dot(sv2, au)) / 0.05;
				float tilt = 0.6;
				g = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt))) * g;
				g.y *= 3.2; // seen at a steep angle, so it's a long ellipse
				float rr = length(g);
				float th = atan(g.y, g.x);
				float arms = 0.6 + 0.4 * sin(th * 2.0 - log(rr + 0.05) * 4.0);
				float disk = exp(-rr * 2.3) * arms;
				float core = exp(-rr * rr * 30.0);
				float lanes = smoothstep(0.3, 0.6, abs(sin(rr * 9.0 + th * 0.5))) * 0.4 + 0.6;
				vec3 ac = vec3(0.55, 0.65, 0.95) * disk * lanes * 0.55 + vec3(1.0, 0.9, 0.7) * core * 0.9;
				col += ac * night * (1.0 - storm) * smoothstep(0.0, 0.2, y);
			}
		}
		// ---- the sun disc
		col += vec3(1.0, 0.95, 0.8) * smoothstep(0.9988, 0.99895, sdot) * 3.0 * sunUp; // a big round cartoon sun
		col += vec3(1.0, 0.92, 0.7) * smoothstep(0.996, 0.9962, sdot) * (1.0 - smoothstep(0.9988, 0.99895, sdot)) * 0.25 * sunUp; // and its halo ring
		col += vec3(1.0, 0.85, 0.6) * pow(sdot, 120.0) * 0.6 * sunUp;

		// ---- clouds: soft and flat, painted onto a high layer and drifting with the wind
		if (y > 0.0) {
			vec2 p = v.xz / (y + 0.12) * 1.3;
			vec2 wind = vec2(cloud_t * 0.012, cloud_t * 0.004);
			float cover = mix(0.5, 0.25, storm);
			float big = fbm2(p * 0.45 + wind);
			float det = fbm2(p * 1.6 + wind * 1.7 + 4.0);
			float shape = big * 0.75 + det * 0.35;
			float c = smoothstep(cover, cover + 0.035, shape); // crisp-edged cartoon clouds
			float wisp = smoothstep(0.7, 0.74, fbm2(vec2(p.x * 0.25, p.y * 1.6) + wind * 0.6 + 9.0)) * 0.55;
			c = max(c, wisp * (1.0 - storm));
			// thicker clouds are darker underneath, with bright edges toward the sun
			// two flat tones: bright white tops, a soft blue-grey underside (the shade sits low in each puff)
			float thick = smoothstep(cover, cover + 0.6, shape);
			float edge = 1.0 - smoothstep(0.0, 0.5, thick);
			float under = step(0.5, fbm2(p * 0.45 + wind + vec2(0.0, 0.18)) * 0.75 + det * 0.35 - (shape - cover) * 0.9 + 0.1);
			vec3 lit = mix(vec3(1.0, 1.0, 1.0), vec3(1.0, 0.75, 0.58), dusk);
			vec3 shade = mix(vec3(0.74, 0.82, 0.93), vec3(0.58, 0.48, 0.64), dusk);
			vec3 cc = mix(lit, shade, under * smoothstep(cover + 0.02, cover + 0.08, shape));
			cc += vec3(1.0, 0.85, 0.6) * pow(sdot, 8.0) * edge * 0.6 * sunUp;
			vec3 ncc = mix(vec3(0.16, 0.19, 0.27), vec3(0.07, 0.08, 0.12), thick) + vec3(0.25, 0.3, 0.4) * pow(max(mdot, 0.0), 10.0) * edge;
			cc = mix(cc, ncc, night);
			cc = mix(cc, vec3(0.38, 0.41, 0.46) * (1.0 - 0.5 * night), storm * 0.8);
			float fade = smoothstep(0.0, 0.18, y);
			col = mix(col, cc, c * fade * 0.92);
		}
	}
	// a double rainbow, opposite the sun: the main bow at 42 degrees, a fainter reversed one at 51
	if (rainbow > 0.01 && y > -0.02 && !AT_CUBEMAP_PASS) {
		float ang = degrees(acos(clamp(dot(v, -sd), -1.0, 1.0)));
		float t1 = (ang - 40.0) / 2.4;
		float t2 = (ang - 50.2) / 3.2;
		vec3 c1 = clamp(abs(fract((1.0 - t1) * 0.78 + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
		vec3 c2 = clamp(abs(fract(t2 * 0.78 + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
		float b1 = smoothstep(0.0, 0.15, t1) * smoothstep(1.0, 0.85, t1);
		float b2 = smoothstep(0.0, 0.15, t2) * smoothstep(1.0, 0.85, t2);
		float fade = smoothstep(-0.02, 0.15, y) * (1.0 - smoothstep(0.55, 0.85, y)) * sunUp;
		col = mix(col, col * 0.88, step(42.4, ang) * step(ang, 50.2) * 0.5 * rainbow * fade); // the darker band between
		col += (c1 * b1 * 0.32 + c2 * b2 * 0.14) * rainbow * fade;
	}
	// storms grey everything out
	col = mix(col, mix(vec3(0.42, 0.46, 0.52), vec3(0.04, 0.05, 0.07), night), storm * 0.55 * (1.0 - smoothstep(0.0, 0.5, y) * 0.3));
	// below the horizon: hazy
	col = mix(col, mix(hor * 0.92, nhor, night), smoothstep(0.0, -0.1, y));
	col = mix(col, vec3(0.0063, 0.0080, 0.0168), dark);
	col = mix(col, vec3(0.045, 0.05, 0.02), murk);
	// these colours are display colours: the Forward+ renderer wants them linear (bright extras stay bright)
	col = max(col, vec3(0.0)); // (never negative: pow() of a negative is NaN, and the glow smears NaNs into big blobs)
	vec3 lo = min(col, vec3(1.0));
	COLOR = mix(lo / 12.92, pow((lo + 0.055) / 1.055, vec3(2.4)), step(0.04045, lo)) + max(col - vec3(1.0), vec3(0.0));
}
