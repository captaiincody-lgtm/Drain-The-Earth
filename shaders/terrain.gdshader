// The basin floor: the coarse 24 m mesh everywhere, and a 1.5 m patch with real relief around the player.
// Wind Waker-style: flat painted colours (warm sand, bright grass, striped cliffs, pale sea bed), lit in two
// tones by a cel-shaded light(), with crisp foam lace at the waterline and white caustic squiggles below.
shader_type spatial;
render_mode cull_back;
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/toon.gdshaderinc"
uniform float is_patch = 0.0;
uniform vec3 patch_c = vec3(0.0, 0.0, -1.0); // centre x, z, half-size
uniform vec3 fade_c = vec3(0.0, 0.0, -1.0);  // (patches) where the relief fades out: the outer ring's edge
uniform vec3 hole_c = vec3(0.0, 0.0, -1.0);  // (the outer ring) the fine patch inside it, not drawn twice
uniform float sea_level = 0.0;
global uniform float sick;
global uniform vec3 uw_fog;    // (world.gd) under water: the fog colour, and
global uniform float uw_see;   //   how far you can see (0 when you're not under water) // (Clean the Earth) how filthy it is here: grimy sand, plastic grit, a tar-dark strandline
uniform float t_game = 0.0;
varying vec3 wp;
varying vec3 vcol;
varying vec3 snrm;    // (the patches) a smooth normal from the height field itself, so the sea floor isn't faceted
varying float has_snrm;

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
		vec3 fc = fade_c.z > 0.0 ? fade_c : patch_c;
		float e = max(abs(w.x - fc.x), abs(w.z - fc.y));
		float fade = sm((fc.z - e) / 48.0);
		w.y = fade > 0.0 ? mix(base_at(w.xz), floor_at(w.xz), fade) + detail_at(w.xz) * fade : base_at(w.xz);
		VERTEX.y = w.y - MODEL_MATRIX[3].y;
		has_snrm = 0.0;
		if (fade > 0.0 && w.y < -1.0) { // under water: smooth shading (above it, the beach keeps its painted facets)
			float e2 = 1.0;
			vec2 px = w.xz + vec2(e2, 0.0), pz = w.xz + vec2(0.0, e2);
			float hx = mix(base_at(px), floor_at(px), fade) + detail_at(px) * fade;
			float hz = mix(base_at(pz), floor_at(pz), fade) + detail_at(pz) * fade;
			snrm = normalize(vec3(w.y - hx, e2, w.y - hz));
			has_snrm = 1.0;
		}
	} else { has_snrm = 0.0; }
	wp = w;
	vec2 f = gridf(w.xz);
	ivec2 i = ivec2(floor(f)); vec2 t = f - vec2(i);
	vcol = mix(mix(shade(i), shade(i + ivec2(1, 0)), t.x), mix(shade(i + ivec2(0, 1)), shade(i + ivec2(1, 1)), t.x), t.y);
}

void fragment() {
	if (is_patch < 0.5 && patch_c.z > 0.0 && abs(wp.x - patch_c.x) < patch_c.z - 1.0 && abs(wp.z - patch_c.y) < patch_c.z - 1.0) discard; // a metre of overlap: no seam at the patch edge
	if (is_patch > 0.5 && hole_c.z > 0.0 && abs(wp.x - hole_c.x) < hole_c.z - 1.0 && abs(wp.z - hole_c.y) < hole_c.z - 1.0) discard;
	vec3 N = normalize(cross(dFdy(wp), dFdx(wp)));
	if (N.y < 0.0) N = -N;
	if (has_snrm > 0.99) N = normalize(snrm);
	float dist = length(CAMERA_POSITION_WORLD - wp);
	vec2 q = wp.xz;
	float above = wp.y - sea_level;
	// the baked colour, made linear and a little bolder
	vec3 base = s2l(vcol);
	float bl = dot(base, vec3(0.3, 0.55, 0.15));
	base = max(mix(vec3(bl), base, 1.25), vec3(0.0));
	// big soft patches of lighter and darker paint (two steps, like a painted texture, not noise)
	float pn = vnt(q * 0.045) * 0.6 + vnt(q * 0.16) * 0.4;
	float patchy = mix(0.94, 1.06, smoothstep(0.47, 0.53, pn));
	float slope = 1.0 - N.y;
	float rock = smoothstep(0.22, 0.32, slope);
	vec3 c;
	// ---- sand / grass on dry land near sea level (the island), silt and mud deeper down
	vec3 sand = s2l(vec3(0.95, 0.87, 0.68));
	vec3 grass = mix(s2l(vec3(0.5, 0.74, 0.36)), s2l(vec3(0.43, 0.66, 0.31)), smoothstep(0.47, 0.53, vnt(q * 0.21)));
	float g_amt = smoothstep(3.75, 3.85, wp.y + (vnt(q * 0.12) - 0.5) * 2.0 + (vnt(q * 0.9) - 0.5) * 0.35) * smoothstep(0.88, 0.9, N.y); // (a crisp, slightly ragged edge)
	vec3 land = mix(sand, grass, g_amt);
	// lower down (the drained sea bed), lean on the baked colours: they shade with depth
	float deep = smoothstep(-2.0, -25.0, wp.y);
	c = mix(land, base, deep);
	// grass tufts: darker little brush marks
	if (g_amt > 0.01 && dist < 60.0) {
		vec2 tq = q * 2.2;
		vec2 tc = floor(tq);
		float th = fract(sin(dot(tc, vec2(12.9898, 78.233))) * 43758.5453);
		vec2 to = vec2(fract(th * 71.3), fract(th * 23.9)) * 0.6 + 0.2;
		vec2 dd = fract(tq) - to;
		float tuft = step(0.72, th) * smoothstep(0.2, 0.12, length(dd * vec2(1.0, 0.45)));
		c = mix(c, c * 0.72, tuft * g_amt * (1.0 - smoothstep(30.0, 60.0, dist)));
	}
	// ---- cliffs: banded rock, stripes along the contour like Wind Waker's cliffs
	// (under water the bands soften into broad, uneven strata with patchy rock: the island's cliffs keep
	// their crisp cartoon stripes, but a rough sea floor striped every 2.6 m looked like a contour map)
	float bnd = step(0.5, fract(wp.y / 2.6 + vnt(q * 0.05) * 0.6));
	float uw_k = smoothstep(10.0, 40.0, sea_level - wp.y);
	if (uw_k > 0.0) {
		float soft = smoothstep(0.25, 0.75, fract(wp.y / 9.0 + vnt(q * 0.018) * 1.8 + vnt(q * 0.09) * 0.5)) * 0.55 + vnt(q * 0.22) * 0.3;
		bnd = mix(bnd, soft, uw_k);
	}
	vec3 rk = mix(s2l(vec3(0.66, 0.58, 0.52)), s2l(vec3(0.52, 0.45, 0.42)), bnd);
	rk *= 1.0 + (vnt(q * 0.35) - 0.5) * 0.25 * uw_k;
	rk = mix(rk, base * 0.9, deep * 0.5);
	c = mix(c, rk, rock);
	c *= patchy;
	// the depth contours (every 500 m / 2 km down in the drained basin): thin painted lines
	float dm = -wp.y;
	if (dm > 40.0) { float cc = abs(fract(dm / 500.0) - 0.5) * 500.0, maj = abs(fract(dm / 2000.0) - 0.5) * 2000.0; c *= 1.0 - (smoothstep(238.0, 246.0, cc) * 0.16 + smoothstep(985.0, 995.0, maj) * 0.16); }
	// ---- under water: pale sea bed with white caustic squiggles
	float wd = sea_level - wp.y;
	if (wd > 0.0) {
		c = mix(c, c * vec3(0.82, 0.95, 1.0), smoothstep(0.0, 3.0, wd));
	}
	// ---- the beach edge: wet sand the swash keeps re-wetting, and a crisp line of foam lace
	float beach = smoothstep(0.8, 0.9, N.y) * (1.0 - smoothstep(8.0, 16.0, above)) * smoothstep(-2.0, -0.3, above) * (1.0 - smoothstep(60.0, 160.0, dist));
	if (beach > 0.0) {
		float swash = 0.08 + 0.07 * sin(t_game * 0.55 + q.x * 0.045 + vnt(q * 0.05) * 6.0) + 0.03 * sin(t_game * 1.3 + q.x * 0.11);
		float wetH = sea_level + swash;
		float gr = max(length(N.xz) / max(N.y, 0.2), 0.004); // the ground's slope: height change per metre
		float wet = step(wp.y, wetH + min(0.18, gr * 1.6));
		c = mix(c, c * vec3(0.78, 0.72, 0.7), wet * beach);
		float lace = step(abs(wp.y - wetH - 0.03) / gr, 0.22 + 0.12 * vnt(q * 3.0)) * step(0.01, gr);
		c = mix(c, vec3(1.0), lace * beach * 0.9);
	}
	// ---- (Clean the Earth) pollution: grey-brown grime, a dark strandline of rotting weed and tar
	// along the high-water mark, and a scatter of bright plastic grit and nurdles in the sand
	if (sick > 0.001 && above < 10.0) {
		float lowl = 1.0 - smoothstep(4.0, 10.0, above);
		c = mix(c, c * vec3(0.72, 0.68, 0.58), sick * 0.75 * lowl);
		float strand = (1.0 - smoothstep(0.0, 0.5, abs(above - 0.9 - (vnt(q * 0.07) - 0.5) * 0.8))) * step(0.35, vnt(q * 0.6));
		c = mix(c, s2l(vec3(0.22, 0.2, 0.14)), strand * sick * 0.8 * smoothstep(0.8, 0.9, N.y));
		if (dist < 45.0) {
			vec2 gq = q * 2.6;
			vec2 gc = floor(gq);
			float gh = fract(sin(dot(gc, vec2(127.1, 311.7))) * 43758.5453);
			vec2 go = vec2(fract(gh * 53.7), fract(gh * 17.3)) * 0.6 + 0.2;
			float grit = step(1.0 - 0.2 * sick, gh) * smoothstep(0.1, 0.06, length(fract(gq) - go));
			vec3 gcol = mix(0.55 + 0.45 * cos(6.2832 * (gh * 5.0 + vec3(0.0, 0.33, 0.67))), vec3(0.88, 0.86, 0.8), 0.65); // (faded: nurdles, bleached plastic grit)
			c = mix(c, s2l(gcol), grit * lowl * (1.0 - smoothstep(20.0, 45.0, dist)));
		}
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	METALLIC = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	// under water the land melts into the murk well before the water does, so no far-off hills,
	// islands or rises show as hard dark shapes; the sea floor round you, and the animals, stay
	// (always written: a shader that writes FOG on only some paths leaves it unset on the others, and
	// Metal and some Vulkan drivers then drew the whole island black)
	FOG = uw_see > 0.0 ? vec4(uw_fog, smoothstep(uw_see * 0.22, uw_see * 0.6, dist)) : vec4(0.0);
	if (wd > 0.0 && wd < 140.0) {
		float cs = caus(wp.xz, t_game);
		EMISSION = vec3(0.75, 0.95, 1.0) * step(0.55, cs) * exp(-wd / 18.0) * smoothstep(0.0, 0.6, wd) * max(N.y, 0.0) * 0.35 * (1.0 - smoothstep(25.0, 90.0, dist));
	}
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// the sun: two crisp tones; under water, light that's been through the sea is soft, so the step softens
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += LIGHT_COLOR * mix(toon_lit(ndl, ATTENUATION), smoothstep(-0.25, 0.7, ndl) * smoothstep(0.2, 0.75, ATTENUATION), has_snrm) / PI;
	else DIFFUSE_LIGHT += LIGHT_COLOR * min(ATTENUATION, 1.0) * smoothstep(0.0, 0.5, ndl) / PI; // lamps and torches: a soft pool
}
