// Rain: crisp cartoon streaks falling in a box that follows the camera.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
vec3 _lin(vec3 c) { c = max(c, vec3(0.0)); vec3 lo = min(c, vec3(1.0)); return mix(lo / 12.92, pow((lo + 0.055) / 1.055, vec3(2.4)), step(0.04045, lo)) + (c - lo); } // display colour → linear (Forward+)
uniform float t_game;
uniform vec3 cam;
uniform float on = 0.0;
varying float va;
void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float ar = INSTANCE_CUSTOM.x;
	float S = 40.0;
	vec3 p = base * S + vec3(t_game * 1.5, -t_game * (16.0 + ar * 6.0), t_game * 0.6);
	p = mod(p - cam + S * 0.5, S) - S * 0.5 + cam;
	vec3 dir = normalize(vec3(cam.x - p.x, 0.0, cam.z - p.z) + vec3(1e-3, 0.0, 0.0));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), dir));
	vec3 w = p + right * VERTEX.x * 0.06 + vec3(0.09, 1.0, 0.04) * VERTEX.y * 1.4;
	vec4 mv = VIEW_MATRIX * vec4(w, 1.0);
	va = on * smoothstep(22.0, 6.0, length(mv.xyz)) * (0.5 + ar * 0.4);
	POSITION = PROJECTION_MATRIX * mv;
}
void fragment() {
	// a crisp white cartoon streak, tapered at both ends
	float w = abs(UV.x - 0.5) * 2.0;
	float taper = sin(UV.y * 3.14159);
	if (w > taper * 0.9) discard;
	ALBEDO = _lin(vec3(0.9, 0.95, 1.0));
	ALPHA = va * 0.85;
}
