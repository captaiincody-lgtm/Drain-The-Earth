// The underwater vignette over the screen.
shader_type canvas_item;
void fragment() {
	vec2 p = (UV - vec2(0.5, 0.4)) * vec2(1.0, 1.0);
	float r = length(p) / 0.75;
	vec4 v = mix(vec4(40.0, 140.0, 190.0, 0.0) / vec4(255.0, 255.0, 255.0, 1.0), vec4(4.0 / 255.0, 30.0 / 255.0, 55.0 / 255.0, 0.55), smoothstep(0.35, 1.0, r));
	vec4 l = mix(vec4(70.0 / 255.0, 170.0 / 255.0, 210.0 / 255.0, 0.10), vec4(0.0, 20.0 / 255.0, 40.0 / 255.0, 0.18), UV.y);
	COLOR = vec4(mix(l.rgb, v.rgb, v.a), 1.0 - (1.0 - v.a) * (1.0 - l.a));
}
