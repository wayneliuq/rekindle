shader_type canvas_item;
// Drops and clouds of spray, all in one draw. Each is told once, when it is made, where it starts and how it flies (Drops._add); from
// then on it moves here. INSTANCE_CUSTOM: when it was made, how long it lives, how long a drop is for its width, and shape + paint * 2.
// COLOR: its speed (x, y), its gravity or, for a cloud, how fast it grows, and its size.
uniform float now = 0.0;
uniform vec4 colors[10];  // for each paint: of its drops, of its clouds
varying flat float shape;
varying flat vec4 hue;

void vertex() {
	vec4 its = INSTANCE_CUSTOM;
	vec4 way = COLOR;
	float age = now - its.x, left = 1.0 - age / its.y;
	shape = mod(its.w, 2.0);
	hue = colors[int(its.w + 0.5)];
	float cloud = shape;
	vec2 speed = way.xy + vec2(0.0, way.z * age * (1.0 - cloud));
	float size = way.w * mix(0.35 + 0.65 * sqrt(max(left, 0.0)), 1.0, cloud) + way.z * age * cloud;
	vec2 along = cloud < 0.5 && dot(speed, speed) > 0.0 ? normalize(speed) : vec2(1.0, 0.0);
	vec2 q = VERTEX * size * vec2(its.z, mix(0.62, 1.0, cloud));
	vec2 at = way.xy * age + vec2(0.0, 0.5 * way.z * age * age * (1.0 - cloud));
	VERTEX = left > 0.0 && age >= 0.0 ? at + along * q.x + vec2(-along.y, along.x) * q.y : vec2(0.0);
	hue.a = cloud < 0.5 ? min(1.0, left * 3.0) : left * 0.5;
}

void fragment() {
	vec2 v = UV * 2.0 - 1.0;
	vec3 c = hue.rgb;
	float a;
	if (shape < 0.5) {
		float w = mix(1.0, 0.22, 1.0 - smoothstep(-1.0, 0.2, v.x));
		float e = length(vec2(v.x, v.y / w));
		a = 1.0 - smoothstep(0.55, 1.0, e);
		c = mix(c * 0.72, vec3(0.93, 1.0, 0.98), 1.0 - smoothstep(0.1, 0.55, length(v - vec2(0.35, -0.25))));
	} else {
		a = (1.0 - smoothstep(0.1, 1.0, length(v))) * 0.75;
	}
	COLOR = vec4(c, a * hue.a);
}
