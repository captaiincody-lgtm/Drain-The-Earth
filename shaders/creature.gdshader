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
uniform float big = 0.0;       // a whale or the leviathan: under water it fades into the murk much further out
global uniform vec3 uw_fog;    // (set by world.gd) the underwater fog colour (linear) and
global uniform float uw_see;   //   how far you can see, in metres; 0 when you're not under water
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
	// something this big shows as a dark shape long before the small stuff does
	// (FOG is written on every path: left unset on some, Metal and some Vulkan drivers draw garbage)
	float d = length(VERTEX);
	if (uw_see <= 0.0) FOG = vec4(0.0);
	else if (big > 0.5) FOG = vec4(uw_fog, 0.92 * smoothstep(uw_see * 0.3, uw_see * 3.2, d));
	else FOG = vec4(uw_fog, smoothstep(uw_see * 0.22, uw_see * 0.6, d));
}
void light() {
	float lit = smoothstep(0.0, 0.08, dot(NORMAL, LIGHT)) * smoothstep(0.2, 0.75, ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
	SPECULAR_LIGHT += LIGHT_COLOR * smoothstep(0.92, 0.97, dot(reflect(-LIGHT, NORMAL), VIEW)) * 0.25 * ATTENUATION;
}
