// The sky dome: a gradient with a sun, darkening as you go deep.
shader_type sky;
uniform vec3 top : source_color = vec3(0.184, 0.561, 0.878);
uniform vec3 mid : source_color = vec3(0.624, 0.839, 1.0);
uniform vec3 bot : source_color = vec3(1.0, 0.945, 0.839);
uniform vec3 sun_dir = vec3(0.55, 0.75, 0.35);
uniform float dark = 0.0;
void sky() {
	vec3 v = EYEDIR;
	float y = v.y;
	vec3 c = mix(mid, top, smoothstep(0.05, 0.6, y));
	c = mix(bot, c, smoothstep(-0.08, 0.12, y));
	float s = max(dot(v, normalize(sun_dir)), 0.0);
	c += vec3(1.0, 0.85, 0.6) * pow(s, 350.0) * 2.5 + vec3(1.0, 0.8, 0.55) * pow(s, 8.0) * 0.25;
	c = mix(c, vec3(0.0063, 0.0080, 0.0168), dark);
	COLOR = c;
}
