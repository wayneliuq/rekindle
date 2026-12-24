shader_type canvas_item;
// The dark over the battle, with soft openings where the player should look.
uniform vec2 size;
uniform vec4 holes[4];  // middle and half size
uniform float round_[4];
uniform int many = 0;
uniform float dark = 0.66;

void fragment() {
	vec2 p = UV * size;
	float open = 0.0;
	for (int i = 0; i < many; i++) {
		vec2 q = abs(p - holes[i].xy) - holes[i].zw + round_[i];
		float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - round_[i];
		open = max(open, 1.0 - smoothstep(-2.0, 22.0, d));
	}
	COLOR = vec4(0.015, 0.03, 0.05, dark * (1.0 - open) * COLOR.a);
}
