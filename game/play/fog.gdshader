shader_type canvas_item;
// Skerrow's banks of fog over the road. Each bank: its middle in art units, and how thick it is.

const int MOST = 6;
uniform vec3 banks[6];
uniform vec2 reach = vec2(59.0, 55.0);  // how far a bank goes, in art units
uniform float still = 0.0;
uniform vec2 from = vec2(0.0);  // the corner of the map, in art units
uniform vec2 land = vec2(260.0, 353.0);  // its size

float h(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float n2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + 1.0), f.x), f.y);
}

float fbm(vec2 p) {
	float a = 0.5, s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * n2(p);
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + 7.1;
		a *= 0.5;
	}
	return s;
}

void fragment() {
	float t = TIME * (1.0 - still * 0.85);
	vec2 q = UV * land + from;
	float sum = 0.0;
	for (int i = 0; i < MOST; i++) {
		if (banks[i].z <= 0.0) continue;
		float d = length((q - banks[i].xy) / reach);
		sum = max(sum, banks[i].z * (1.0 - smoothstep(0.35, 1.18, d)));
	}
	if (sum <= 0.0) discard;
	vec2 p = q * 0.028;
	vec2 bend = vec2(fbm(p + t * 0.11), fbm(p + vec2(5.2, 1.3) - t * 0.09));
	float cloud = fbm(p + bend * 1.7 + vec2(t * 0.06, 0.0));
	float thick = smoothstep(0.15, 0.62, sum * 0.95 + (cloud - 0.5) * 1.15 * (1.2 - sum * 0.55)) * min(1.0, sum * 1.6);
	float lit = fbm(p * 1.9 + bend * 2.3 - vec2(0.0, 0.10));
	vec3 c = mix(vec3(0.30, 0.42, 0.50), vec3(0.80, 0.89, 0.92), smoothstep(0.28, 0.72, lit));
	COLOR = vec4(c, thick * 0.74);
}
