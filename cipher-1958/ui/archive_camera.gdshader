shader_type canvas_item;
render_mode unshaded;
uniform vec2 camera_offset;
uniform float camera_scale;
varying vec2 frame_position;
void vertex() {
	frame_position = VERTEX;
}
void fragment() {
	vec2 source = (frame_position - camera_offset) / camera_scale;
	COLOR = texture(TEXTURE, clamp(source / vec2(1280.0, 720.0), vec2(0.001), vec2(0.999)));
}
