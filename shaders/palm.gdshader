// Palm trees with texture: the trunk gets ring scars, overlapping scales and woody grain, darker at
// the base; the fronds get leaflet grooves, a pale midrib glow, sun-bleached tips and per-tree colour.
shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_toon;
uniform float mode = 0.0; // 0 trunk, 1 fronds
uniform vec4 albedo : source_color = vec4(1.0);
uniform float amt = 0.0;
uniform float stiff = 1.0;
varying vec3 lp;
varying float tree;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	lp = VERTEX;
	tree = fract(MODEL_MATRIX[3].x * 0.137 + MODEL_MATRIX[3].z * 0.291);
	if (mode > 0.5) {
		float ph = MODEL_MATRIX[3].x * 0.31 + MODEL_MATRIX[3].z * 0.17;
		float hgt = max(VERTEX.y + 1.2, 0.0) + length(VERTEX.xz) * 0.4;
		VERTEX.x += sin(TIME * 1.3 + ph + hgt * stiff) * hgt * amt;
		VERTEX.z += cos(TIME * 1.1 + ph * 1.7 + hgt * stiff) * hgt * amt * 0.6;
	}
}
void fragment() {
	vec3 c = albedo.rgb;
	if (mode < 0.5) {
		// trunk: ring scars every ~30 cm, staggered scales between them, fine vertical grain
		float y = lp.y;
		float ring = fract(y * 3.2);
		float scar = smoothstep(0.0, 0.08, ring) * smoothstep(1.0, 0.86, ring);
		float a = UV.x * 6.2831 * 3.0 + floor(y * 3.2) * 1.7;
		float scale = 0.5 + 0.5 * sin(a);
		float grain = n2(vec2(UV.x * 60.0, y * 3.0));
		c *= mix(0.55, 1.0, scar) * (0.82 + 0.18 * scale) * (0.8 + 0.35 * grain);
		c *= mix(0.75, 1.15, clamp(y / 5.0, 0.0, 1.0));
		c = mix(c, c * vec3(1.15, 1.05, 0.9), tree * 0.4);
		ROUGHNESS = 0.95;
	} else {
		// fronds: leaflet grooves along the leaf, brighter near the midrib, yellowing at the tips
		float r = length(lp.xz);
		float ang = atan(lp.z, lp.x);
		float leaf = fract(r * 7.0 + ang * 2.0);
		float groove = smoothstep(0.0, 0.18, leaf) * smoothstep(1.0, 0.7, leaf);
		float rib = smoothstep(0.12, 0.0, abs(fract(ang * 6.0 / 6.2831 * 1.0 + 0.5) - 0.5));
		c *= 0.62 + 0.38 * groove;
		c += vec3(0.05, 0.08, 0.02) * rib;
		c = mix(c, vec3(0.42, 0.45, 0.12), smoothstep(1.6, 2.6, r) * 0.45);
		c *= mix(0.75, 1.1, clamp(lp.y + 1.1, 0.0, 1.0));
		c *= 0.85 + 0.3 * n2(vec2(r * 4.0, ang * 3.0));
		c = mix(c, c * vec3(1.1, 1.08, 0.75), tree * 0.5);
		ROUGHNESS = 0.7;
		BACKLIGHT = c * 0.35; // sunlight glowing through the leaves
	}
	ALBEDO = c;
}
