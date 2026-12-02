// Marine snow: specks drifting in a box that follows the camera underwater.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
vec3 _lin(vec3 c) { c = max(c, vec3(0.0)); vec3 lo = min(c, vec3(1.0)); return mix(lo / 12.92, pow((lo + 0.055) / 1.055, vec3(2.4)), step(0.04045, lo)) + (c - lo); } // display colour → linear (Forward+)
uniform float t_game;
uniform vec3 cam;
uniform float on = 0.0;
varying float va;
void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz; // a random point in the unit cube (per instance)
	float ar = INSTANCE_CUSTOM.x;
	float S = 34.0;
	vec3 p = base * S + vec3(sin(t_game * 0.2 + ar * 30.0) * 0.6, -t_game * (0.15 + ar * 0.25), cos(t_game * 0.17 + ar * 20.0) * 0.6);
	p = mod(p - cam + S * 0.5, S) - S * 0.5 + cam;
	vec4 mv = VIEW_MATRIX * vec4(p, 1.0);
	float d = length(mv.xyz);
	va = on * smoothstep(17.0, 6.0, d) * smoothstep(1.5, 3.0, d) * (0.35 + ar * 0.65);
	float sz = (0.012 + ar * 0.02) * clamp(d * 0.12, 0.5, 1.5);
	POSITION = PROJECTION_MATRIX * (mv + vec4(VERTEX.xy * sz * 2.0, 0.0, 0.0));
}
void fragment() {
	vec2 d = UV - 0.5; float r = dot(d, d);
	if (r > 0.25) discard;
	ALBEDO = _lin(vec3(0.75, 0.9, 1.0)) * va * smoothstep(0.25, 0.02, r) * 0.6;
}
