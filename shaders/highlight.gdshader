// The "you can grab this" outline: like outline.gdshader (an inverted hull, pushed out along the
// normals), but thicker, glowing gold and gently pulsing, and it ignores fog so it shows in murky
// water. It's thickest up close and fades out by about 70 m, so the sea floor isn't littered with it.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_opaque, fog_disabled;
uniform vec4 glow_col : source_color = vec4(1.0, 0.82, 0.25, 1.0);
uniform float px = 1.0;
uniform float near_fade = 70.0;
varying float vis;
void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(wpos - CAMERA_POSITION_WORLD);
	vis = 1.0 - smoothstep(near_fade * 0.6, near_fade, d);
	float w = clamp(d * 0.006 * px, 0.035, 0.22) * vis;
	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wpos += wn * w;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wpos, 1.0);
}
void fragment() {
	if (vis < 0.01) discard;
	float pulse = 0.75 + 0.35 * sin(TIME * 4.0);
	ALBEDO = glow_col.rgb * pulse * 1.6;
}
