shader_type canvas_item;
render_mode unshaded;

uniform vec2 rect_size;
uniform vec2 sling_anchor;
varying vec2 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	vec2 edge_distance = min(point, rect_size - point);
	float edge = 1.0 - clamp(min(edge_distance.x, edge_distance.y) / 260.0, 0.0, 1.0);
	float clear = smoothstep(110.0, 300.0, distance(point, sling_anchor));
	COLOR = vec4(0.76, 0.61, 0.38, (0.07 + 0.50 * edge * edge) * clear);
}
