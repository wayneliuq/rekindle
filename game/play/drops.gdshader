shader_type canvas_item;
// Drops and clouds of spray, all in one draw. INSTANCE_CUSTOM.x picks the shape: 0 drop, 1 cloud.
varying flat float shape;

void vertex() {
	shape = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec2 v = UV * 2.0 - 1.0;
	float r = length(v);
	vec3 c = COLOR.rgb;
	float a;
	if (shape < 0.5) {
		float w = mix(1.0, 0.22, 1.0 - smoothstep(-1.0, 0.2, v.x));
		float e = length(vec2(v.x, v.y / w));
		a = 1.0 - smoothstep(0.55, 1.0, e);
		c = mix(c * 0.72, vec3(0.93, 1.0, 0.98), 1.0 - smoothstep(0.1, 0.55, length(v - vec2(0.35, -0.25))));
	} else {
		a = (1.0 - smoothstep(0.1, 1.0, r)) * 0.75;
	}
	COLOR = vec4(c, a * COLOR.a);
}
