shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec4 target; // Local position and size in the same units as the lesson.
uniform float arrow_y;
varying vec2 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	vec2 half_size = target.zw * 0.5;
	vec2 offset = point - target.xy - half_size;
	vec2 edge = abs(offset) - half_size;
	float distance_to_box = length(max(edge, vec2(0.0)));
	vec3 source = textureLod(screen, SCREEN_UV, 0.0).rgb;
	float gray = dot(source, vec3(0.299, 0.587, 0.114));
	vec3 color = vec3(gray * 0.56 + 0.19);
	vec3 ink = vec3(0.32, 0.20, 0.28);
	vec3 gold = vec3(1.0, 0.87, 0.35);

	if (distance_to_box == 0.0 || COLOR.r == 0.0) {
		color = source;
	}
	if (distance_to_box > 0.0 && distance_to_box <= 5.0) {
		color = distance_to_box > 1.0 && distance_to_box <= 4.0 ? gold : ink;
	}

	// Downward pointer centered above the highlighted move.
	float height = arrow_y - point.y - 10.0;
	float triangle = max(abs(offset.x) - height * 0.85, height - 16.0);
	if (triangle <= 2.0) {
		color = triangle <= -0.5 ? gold : ink;
	}
	COLOR = vec4(color, 1.0);
}
