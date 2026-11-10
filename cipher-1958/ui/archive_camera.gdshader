shader_type canvas_item;
render_mode unshaded;
uniform vec2 camera_offset = vec2(-350.0, -56.0);
uniform float camera_scale = 1.17;
void fragment() {
	vec2 source = (UV * vec2(1280.0, 720.0) - camera_offset) / camera_scale;
	COLOR = texture(TEXTURE, clamp(source / vec2(1280.0, 720.0), vec2(0.001), vec2(0.999)));
}
