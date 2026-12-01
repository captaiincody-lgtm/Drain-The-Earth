shader_type canvas_item;
uniform vec4 a : source_color;
uniform vec4 b : source_color;
void fragment() { COLOR = mix(a, b, UV.x); }
