// Footprints in the sand, fading over time (alpha per instance).
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
vec3 _lin(vec3 c) { c = max(c, vec3(0.0)); vec3 lo = min(c, vec3(1.0)); return mix(lo / 12.92, pow((lo + 0.055) / 1.055, vec3(2.4)), step(0.04045, lo)) + (c - lo); } // display colour → linear (Forward+)
uniform sampler2D tex : filter_linear;
uniform vec4 tint : source_color = vec4(0.227, 0.165, 0.094, 1.0);
varying float va;
void vertex() { va = COLOR.a; }
void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = texture(tex, UV).r * va;
}
