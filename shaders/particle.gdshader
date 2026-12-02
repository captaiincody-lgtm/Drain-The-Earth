// Round soft particles (splashes, dust, bubbles, confetti): camera-facing quads, colour and alpha per instance.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
vec3 _lin(vec3 c) { c = max(c, vec3(0.0)); vec3 lo = min(c, vec3(1.0)); return mix(lo / 12.92, pow((lo + 0.055) / 1.055, vec3(2.4)), step(0.04045, lo)) + (c - lo); } // display colour → linear (Forward+)
varying vec4 col;
void vertex() {
	col = COLOR;
	float sc = length(MODEL_MATRIX[0].xyz);
	vec3 c = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(c + vec3(VERTEX.xy * sc, 0.0), 1.0);
}
void fragment() {
	vec2 d = UV - 0.5;
	float r = dot(d, d);
	if (r > 0.25) discard;
	ALBEDO = _lin(col.rgb);
	ALPHA = col.a * smoothstep(0.25, 0.1, r);
}
