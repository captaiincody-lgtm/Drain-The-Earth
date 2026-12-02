// The antenna beacon's soft glow: a camera-facing sprite, pulled toward the camera so the head can't cut it.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled; // fog would tint the whole square
vec3 _lin(vec3 c) { c = max(c, vec3(0.0)); vec3 lo = min(c, vec3(1.0)); return mix(lo / 12.92, pow((lo + 0.055) / 1.055, vec3(2.4)), step(0.04045, lo)) + (c - lo); } // display colour → linear (Forward+)
uniform sampler2D tex : source_color;
uniform vec4 col : source_color = vec4(1.0);
uniform float opacity = 0.0;
void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sc = length(MODEL_MATRIX[0].xyz);
	vec3 mv = center + vec3(VERTEX.xy * sc, 0.0);
	mv *= max(0.05, 1.0 - 0.6 / max(length(mv), 0.7));
	POSITION = PROJECTION_MATRIX * vec4(mv, 1.0);
}
void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = col.rgb * t.a * opacity;
	ALPHA = 1.0;
}
