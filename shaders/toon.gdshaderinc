// Wind Waker-style cel shading, shared by the hand-written shaders.
// Lit or shadowed, with a narrow soft step between (no gradual Lambert falloff). Shadows from the
// shadow map snap to the same two tones. A thin warm rim where a surface turns from the sun.

vec3 s2l(vec3 c) { c = max(c, vec3(0.0)); return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); } // sRGB → linear

float toon_lit(float ndl, float att) {
	return smoothstep(0.0, 0.08, ndl) * smoothstep(0.2, 0.75, att); // (a little give on the shadow edge hides the shadow map's stair-steps)
}

