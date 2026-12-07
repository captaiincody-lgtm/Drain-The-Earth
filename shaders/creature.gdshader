// The big creatures (giants.gd): whales, dolphins and the leviathan. UV2.x bends the body (whales and dolphins
// beat their flukes up and down; `lateral` swings it side to side instead), UV2.y lights the glowing parts.
// Vertex colours are display colours (made so in giants.gd), cel-lit like everything else.
shader_type spatial;
render_mode cull_disabled;
uniform float amp = 0.08;      // how far the tail swings, in body lengths
uniform float freq = 1.2;      // beats a second
uniform float wave = 0.6;      // how much of a travelling wave runs down the body
uniform float len = 15.0;      // the body's length
uniform float lateral = 0.0;
uniform float glow = 0.0;
uniform vec3 glow_col = vec3(0.3, 1.0, 0.95);
uniform float phase = 0.0;
varying float gl;
void vertex() {
	gl = 1.0 - UV2.y; // (glTF stores V flipped)
	float w = UV2.x;
	float s = sin(TIME * freq * 6.2832 + phase - VERTEX.z / len * wave * 6.2832);
	float d = s * w * amp * len;
	if (lateral > 0.5) VERTEX.x += d; else VERTEX.y += d;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
	if (glow > 0.0) EMISSION = glow_col * gl * glow * (0.75 + 0.25 * sin(TIME * 1.7 + phase));
}
void light() {
	float lit = smoothstep(0.0, 0.08, dot(NORMAL, LIGHT)) * smoothstep(0.2, 0.75, ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
	SPECULAR_LIGHT += LIGHT_COLOR * smoothstep(0.92, 0.97, dot(reflect(-LIGHT, NORMAL), VIEW)) * 0.25 * ATTENUATION;
}
