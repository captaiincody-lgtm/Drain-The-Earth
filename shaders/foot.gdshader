// Footprints in the sand, fading over time (alpha per instance).
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D tex : filter_linear;
uniform vec4 tint : source_color = vec4(0.227, 0.165, 0.094, 1.0);
varying float va;
void vertex() { va = COLOR.a; }
void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = texture(tex, UV).r * va;
}
