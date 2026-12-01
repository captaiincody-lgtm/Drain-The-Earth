// Soft toon outlines, the inverted-hull way: each outlined mesh is drawn a second time, pushed out a
// little along its normals and showing only its back faces, in a dark plum colour. The push grows
// with distance so the line stays about the same thickness on screen, and fades out far away.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_opaque;
uniform vec4 line_col : source_color = vec4(0.17, 0.12, 0.2, 1.0);
uniform float px = 1.0;
void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(wpos - CAMERA_POSITION_WORLD);
	float w = clamp(d * 0.0022 * px, 0.007, 0.09) * (1.0 - smoothstep(110.0, 170.0, d));
	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wpos += wn * w;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wpos, 1.0);
}
void fragment() {
	ALBEDO = line_col.rgb;
}
