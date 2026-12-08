// The underwater vignette over the screen.
shader_type canvas_item;
global uniform float sick;
global uniform float uw_dark; // (world.gd) how deep into the black you are // (Clean the Earth) filthy water: a murky olive-brown cast
void fragment() {
	vec2 p = (UV - vec2(0.5, 0.4)) * vec2(1.0, 1.0);
	float r = length(p) / 0.75;
	vec4 v = mix(vec4(40.0, 140.0, 190.0, 0.0) / vec4(255.0, 255.0, 255.0, 1.0), vec4(4.0 / 255.0, 30.0 / 255.0, 55.0 / 255.0, 0.55), smoothstep(0.35, 1.0, r));
	vec4 l = mix(vec4(70.0 / 255.0, 170.0 / 255.0, 210.0 / 255.0, 0.10), vec4(0.0, 20.0 / 255.0, 40.0 / 255.0, 0.18), UV.y);
	vec4 c = vec4(mix(l.rgb, v.rgb, v.a), 1.0 - (1.0 - v.a) * (1.0 - l.a));
	c.rgb = mix(c.rgb, vec3(0.2, 0.22, 0.1), sick * 0.8);
	c.a = mix(c.a, 0.42 + c.a * 0.5, sick);
	c.rgb = mix(c.rgb, vec3(0.0, 0.004, 0.01), uw_dark * 0.9);
	c.a = mix(c.a, 0.35 + c.a * 0.5, uw_dark);
	COLOR = c;
}
