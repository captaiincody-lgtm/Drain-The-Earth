// Waves: open-water chop, breakers that roll in and crash on the shore, the swash that runs up the sand,
// and the rings from splashes. G.wave_at() in scripts/g.gd computes the same heights for the robot.
uniform vec4 splashes[8]; // x, z, start time, strength (strength 0 = unused)

// the long swell: gentle near shore, and out in deep water big rolling hills of water
float swell(vec2 p, float t, float depth) {
	float h = (sin(p.x * 0.06 + t * 0.9) * 0.5 + sin(p.y * 0.05 - t * 0.7) * 0.35 + sin((p.x + p.y) * 0.11 + t * 1.3) * 0.15) * 0.28 * clamp((depth - 1.0) / 10.0, 0.0, 1.0);
	float big = sin(dot(p, vec2(0.045, 0.028)) - t * 0.55) * 1.0 + sin(dot(p, vec2(-0.03, 0.05)) - t * 0.43) * 0.7 + sin(dot(p, vec2(0.064, -0.02)) - t * 0.7) * 0.45;
	big *= 0.7 + 0.3 * vnl(p.x * 0.004 + t * 0.01, p.y * 0.004);
	return h + big * smoothstep(3.0, 45.0, depth) * 1.25;
}

float crest(float f) { return f > 0.88 ? smoothstep(0.88, 1.0, f) : pow(1.0 - f / 0.88, 2.2); }

float open_h(vec2 p, float t) {
	float s = sin(dot(p, vec2(0.050, 0.110)) - t * 0.90) * 0.30
		+ sin(dot(p, vec2(-0.130, 0.080)) - t * 1.25) * 0.18
		+ sin(dot(p, vec2(0.210, 0.170)) - t * 1.70) * 0.10
		+ sin(dot(p, vec2(-0.310, -0.260)) - t * 2.30) * 0.05;
	s += vnl(p.x * 0.09 + t * 0.20, p.y * 0.09 - t * 0.15) * 0.18;
	return s * 1.5 * (0.65 + 0.35 * vnl(p.x * 0.012 + t * 0.02, p.y * 0.012));
}

// breakers: crests follow the depth contours, bent and broken up by noise, and come in sets
float shore_h(vec2 p, float t, float depth, out float foam) {
	float n = vnl(p.x * 0.03, p.y * 0.03) * 3.0 + vnl(p.x * 0.11, p.y * 0.11) * 0.6;
	float set = 0.55 + 0.45 * vnl(p.x * 0.015 + t * 0.025, p.y * 0.015 - t * 0.02);
	float ph = sqrt(max(depth, 0.0)) * 2.4 + t * 1.15 + n;
	float f = fract(ph / 6.2832);
	float A = 0.42 * set * smoothstep(5.0, 1.6, depth) * smoothstep(-0.05, 0.7, depth);
	float h = A * (crest(f) - 0.35);
	float br = smoothstep(2.4, 0.9, depth) * set;
	foam = br * (smoothstep(0.80, 0.98, f) + exp(-f * 7.0) * 0.8);
	// the swash: water surges up the sand, then drains back
	float f0 = fract((t * 1.15 + n - 0.35) / 6.2832);
	float run = f0 < 0.12 ? smoothstep(0.0, 0.12, f0) : pow(1.0 - (f0 - 0.12) / 0.88, 1.6);
	float sw = smoothstep(1.2, 0.1, depth);
	h += 0.45 * set * run * sw;
	foam += sw * run * 0.6;
	return h;
}

float splash_h(vec2 p, float t, out float foam) {
	float h = 0.0;
	foam = 0.0;
	for (int i = 0; i < 8; i++) {
		vec4 s = splashes[i];
		if (s.w <= 0.0) continue;
		float age = t - s.z;
		if (age < 0.0 || age > 5.0) continue;
		float r = length(p - s.xy);
		float rc = age * 3.2, w = 1.0 + age * 0.7;
		float pk = exp(-pow((r - rc) / w, 2.0));
		h += s.w * 0.28 * exp(-age * 0.9) * pk * cos((r - rc) * 2.8);
		h -= s.w * 0.35 * exp(-r * r / 1.5) * exp(-age * 4.0); // the hole where you went in
		float rd = 0.8 + age * 1.6;
		foam += s.w * exp(-age * 0.7) * smoothstep(rd, rd * 0.3, r) + s.w * 0.5 * exp(-age * 1.2) * pk;
	}
	return h;
}

// all waves at p for water of this depth; sea = 1 for the sea, 0 for a trapped lake; fade = 0 at the patch edge
float wave_total(vec2 p, float t, float depth, float sea, float fade, out float foam) {
	float h = swell(p, t, depth) * mix(0.15, 1.0, sea);
	float sf;
	float o = open_h(p, t) * smoothstep(1.5, 10.0, depth) * (1.0 + 1.2 * smoothstep(10.0, 80.0, depth)) * mix(0.25, 1.0, sea);
	float sh = shore_h(p, t, depth, sf) * mix(0.15, 1.0, sea);
	float spf;
	float sp = splash_h(p, t, spf);
	foam = (sf * mix(0.2, 1.0, sea) + spf + smoothstep(0.55, 1.2, o) * 0.9) * fade; // whitecaps on the biggest swells
	return h + (o + sh + sp) * fade;
}
