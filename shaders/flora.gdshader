// Reef life: corals, sponges, kelp, seagrass, worms, anemones, sea pens and sea grapes (scripts/flora.gd).
// One shader for all of them; `mode` picks how each behaves:
//   0 stiff (corals, sponges)   a slight sway at the tips
//   1 fan                        sea fans flex back and forth across their face
//   2 kelp                       long fronds wave in the current, a ripple running up them; they part
//                                around you as you swim through
//   3 grass                      seagrass ripples and bends away from you
//   4 worm                       the crowns (UV2.y = 1) whip back into their tubes when you come close
//                                and ease back out as you move off (`sub`: 0 feather duster, 1 Christmas tree,
//                                2 giant tube worm)
//   5 anemone                    the tentacles (UV2.y = 1) wave, and curl shut if you touch them
//   6 pen                        sea pens glow, brighter and in ripples as you come near
//   7 grapes                     sea grapes bob a little
// UV2.x is the sway weight (0 at the root). INSTANCE_CUSTOM = (tint r, g, b, in the water 0/1): out of the
// water (drained!) weeds lie flat and turn brown, corals bleach, worms and anemones shut.
shader_type spatial;
render_mode cull_disabled;
global uniform vec3 player_pos;
global uniform float sick; // (Clean the Earth) how filthy the water is here: plants brown and bleach
uniform int mode = 0;
uniform int sub = 0;
uniform float sway = 0.05;
uniform float glow = 0.0;
uniform float bleach = 0.0;    // how pale it goes dry (corals)
uniform vec3 dry_col = vec3(0.45, 0.36, 0.2);
varying vec3 tint;
varying float wet;
varying float near;
varying float w;

vec3 lin(vec3 c) { return pow(max(c, vec3(0.0)), vec3(2.2)); }

void vertex() {
	tint = INSTANCE_CUSTOM.rgb;
	wet = INSTANCE_CUSTOM.a;
	w = UV2.x;
	float part = 1.0 - UV2.y; // (glTF stores V flipped)
	vec3 ip = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	mat3 to_local = transpose(mat3(MODEL_MATRIX)) / (s * s);
	float seed = fract(sin(dot(ip.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float ph = dot(ip.xz, vec2(0.13, 0.09)) - TIME * 0.9 + seed * 2.0; // the current rolls across the floor
	vec3 wv = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 away = wv - player_pos - vec3(0.0, 0.8, 0.0);
	float dvert = length(away);
	near = 1.0 - smoothstep(1.0, 6.0, length(ip - player_pos - vec3(0.0, 0.6, 0.0)));
	vec3 off = vec3(0.0); // world-space nudges
	if (mode == 0) {
		off.x += sin(ph) * sway * w * w;
		off.z += cos(ph * 0.8) * sway * 0.6 * w * w;
	} else if (mode == 1) {
		vec3 n = MODEL_MATRIX[2].xyz / s; // the fan's face
		off += n * sin(ph * 1.3) * sway * w * w;
	} else if (mode == 2 || mode == 3) {
		float k = mode == 2 ? 2.5 : 1.0;
		off.x += sin(ph + w * k) * sway * w * (mode == 2 ? 1.0 : w);
		off.z += cos(ph * 0.7 + w * k * 0.8) * sway * 0.7 * w * (mode == 2 ? 1.0 : w);
		float push = (1.0 - smoothstep(0.4, mode == 2 ? 2.2 : 1.3, length(away.xz))) * (1.0 - smoothstep(0.0, 2.5, abs(away.y)));
		off.xz += normalize(away.xz + vec2(0.001)) * push * (mode == 2 ? 1.4 : 0.5) * w;
		if (wet < 0.5) { // high and dry: the weed lies down on the ground
			float h = VERTEX.y;
			vec2 dir = vec2(cos(seed * 6.28), sin(seed * 6.28));
			VERTEX.y = h * (mode == 2 ? 0.04 : 0.15) + 0.03;
			VERTEX.xz += dir * h * (mode == 2 ? 0.55 : 0.8);
			off = vec3(0.0);
		}
	} else if (mode == 4 && part > 0.5) {
		float r = 1.0 - smoothstep(2.6, 7.5, length(ip - player_pos)); // in at once, out slowly as you leave
		r = max(r, 1.0 - wet);
		if (sub == 0) VERTEX = mix(VERTEX, vec3(0.0, 0.27, 0.0), r * 0.97);
		else if (sub == 1) { VERTEX.y -= r * 0.17; VERTEX.xz *= 1.0 - r * 0.3; }
		else VERTEX.y -= r * 0.24;
		off.x += sin(ph * 2.0) * sway * (1.0 - r);
	} else if (mode == 5 && part > 0.5) {
		float shut = max(1.0 - smoothstep(1.0, 2.4, dvert), 1.0 - wet);
		VERTEX.xz += vec2(sin(TIME * 2.0 + seed * 9.0 + w * 3.0), cos(TIME * 1.7 + seed * 7.0 + w * 3.0)) * 0.025 * w * (1.0 - shut);
		VERTEX.xz *= 1.0 - shut * w * 0.8;
		VERTEX.y -= shut * w * 0.08;
	} else if (mode == 6 || mode == 7) {
		off.x += sin(ph * 1.2) * sway * w;
		off.z += cos(ph) * sway * w * 0.7;
	}
	VERTEX += to_local * off * wet;
}

void fragment() {
	vec3 c = COLOR.rgb * lin(tint);
	float dry = max(1.0 - wet, sick * 0.8);
	if (mode == 2 || mode == 3 || mode == 7) c = mix(c, lin(dry_col) * (0.6 + 0.4 * COLOR.g), dry * 0.85);
	else c = mix(c, vec3(0.85, 0.83, 0.78) * (0.5 + 0.5 * COLOR.g), dry * bleach);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.15;
	if (glow > 0.0) {
		float rip = 0.5 + 0.5 * sin(w * 12.0 - TIME * 4.0);
		EMISSION = lin(tint) * glow * (0.35 + near * (0.8 + 1.2 * rip)) * wet * (0.4 + 0.6 * w);
	}
}

void light() {
	float lit = smoothstep(0.0, 0.08, dot(NORMAL, LIGHT)) * smoothstep(0.2, 0.75, ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
}
