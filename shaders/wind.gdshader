// Wind streaks, like Wind Waker: thin white lines that draw themselves along the wind, wobble a
// little, sometimes curl into a loop, and fade away. Each streak is a strip whose shape is built
// here from its age, length, loop flag and seed (INSTANCE_CUSTOM).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
vec3 _lin(vec3 c) { c = max(c, vec3(0.0)); vec3 lo = min(c, vec3(1.0)); return mix(lo / 12.92, pow((lo + 0.055) / 1.055, vec3(2.4)), step(0.04045, lo)) + (c - lo); } // display colour → linear (Forward+)
uniform float alpha_k = 0.55;
varying float va;

vec3 path(float p, vec4 cd) {
	float L = cd.y;
	vec3 o = vec3(p * L, sin(p * 3.1 + cd.w * 6.0) * 0.35, sin(p * 2.3 + cd.w * 4.0) * 0.7);
	if (cd.z > 0.5) {
		float a = clamp((p - 0.42) / 0.26, 0.0, 1.0) * 6.2832;
		float r = 0.75;
		o.x += r * sin(a) * 1.3;
		o.y += r * (1.0 - cos(a));
	}
	return o;
}

void vertex() {
	vec4 cd = INSTANCE_CUSTOM;
	float age = cd.x;
	float head = clamp(age * 1.7, 0.0, 1.0);
	float tail = clamp(age * 1.7 - 0.55, 0.0, 1.0);
	float s = VERTEX.x;
	float p = mix(tail, head, s);
	vec3 a = (MODEL_MATRIX * vec4(path(p, cd), 1.0)).xyz;
	vec3 b = (MODEL_MATRIX * vec4(path(p + 0.01, cd), 1.0)).xyz;
	vec3 tang = normalize(b - a + 1e-5);
	vec3 view = normalize(a - CAMERA_POSITION_WORLD);
	vec3 side = normalize(cross(tang, view));
	float taper = sin(s * 3.14159);
	float w = 0.035 * taper;
	vec3 wp = a + side * VERTEX.y * w;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
	float d = length(a - CAMERA_POSITION_WORLD);
	va = taper * alpha_k * sin(clamp(age, 0.0, 1.0) * 3.14159) * (1.0 - smoothstep(40.0, 60.0, d));
}

void fragment() {
	float edge = 1.0 - abs(UV.y * 2.0 - 1.0);
	ALBEDO = _lin(vec3(1.0));
	ALPHA = va;
}
