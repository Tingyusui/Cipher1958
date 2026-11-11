shader_type canvas_item;
render_mode unshaded;
uniform mat3 inverse_map;
varying vec2 plane_position;
varying vec4 tint;
void vertex() {
	plane_position = VERTEX;
	tint = COLOR;
}
void fragment() {
	vec3 sample_point = inverse_map * vec3(plane_position, 1.0);
	COLOR = texture(TEXTURE, sample_point.xy / sample_point.z) * tint;
}
