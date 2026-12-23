shader_type canvas_item;
// The painted map with everything that moves on it: sea, foam, lighthouse beam, gate torches and mist.
// Ported from the art mockup page. Distances are in art units: the map is 260 x 353 of them.

uniform sampler2D mask : filter_linear;  // red: distance from the shore, green: ponds
uniform int look = 1;  // 0 painted, 1 stylized 3D, 2 graphic novel
const vec2 MAP = vec2(260.0, 353.0);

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
	for (int i = 0; i < 4; i++) {
		s += a * n2(p);
		p = p * 2.03 + 7.1;
		a *= 0.5;
	}
	return s;
}

void fragment() {
	float t = TIME;
	bool flat_look = look == 2;
	vec2 q = UV * MAP;
	vec4 w = texture(mask, UV);
	float sea = smoothstep(0.004, 0.03, w.r), pond = smoothstep(0.4, 0.9, w.g);
	vec2 d = vec2(n2(q * 0.16 + vec2(t * 0.5, t * 0.23)), n2(q * 0.16 + vec2(9.0 - t * 0.4, t * 0.31))) - 0.5;
	vec3 c = texture(TEXTURE, UV + d * (sea * 0.010 + pond * 0.003)).rgb;

	// foam rolls in along the shore
	float shore = w.r * 200.0 / 6.0;
	float wob = fbm(q * 0.13 + vec2(0, t * 0.12)) * 7.0;
	float foam = smoothstep(0.72, 0.98, sin(shore * 0.95 + wob - t * 1.5)) * exp(-shore * 0.16) * smoothstep(0.2, 0.55, n2(q * 0.55 + t * 0.3));
	foam += (1.0 - smoothstep(0.2, 1.7 + 0.9 * sin(t * 1.1 + q.y * 0.11), shore)) * 0.85 * smoothstep(0.25, 0.6, n2(q * 0.8 - t * 0.2));
	float gl = pow(n2(q * vec2(0.35, 1.1) + vec2(t * 0.45, -t * 0.3)) * n2(q * vec2(0.5, 1.3) - vec2(t * 0.35, 0.0)), 5.0) * 6.0;
	if (flat_look) {
		foam = smoothstep(0.38, 0.44, foam);
		gl = smoothstep(0.75, 0.8, gl) * 0.5;
	}
	vec3 fc = look == 0 ? vec3(0.72, 0.80, 0.80) : look == 1 ? vec3(0.86, 0.98, 0.97) : vec3(0.66, 0.93, 0.90);
	c = mix(c, fc, clamp(foam * sea * (look == 0 ? 0.62 : 0.8), 0.0, 1.0));
	c += fc * gl * (sea * 0.28 + pond * 0.10);

	// lighthouse beam and lamp
	vec2 e = q - vec2(216.0, 57.0);
	float da = abs(mod(atan(e.y * 1.3, e.x) - t * 0.42 + PI, TAU) - PI), r = length(e * vec2(1.0, 1.3));
	float cone = (1.0 - smoothstep(0.02, 0.17, da)) * exp(-r * 0.012) * smoothstep(2.0, 14.0, r) * (0.7 + 0.5 * fbm(q * 0.08 + vec2(t * 0.2, 0)));
	if (flat_look) cone = (1.0 - smoothstep(0.115, 0.13, da)) * 0.42 * exp(-r * 0.006) * smoothstep(3.0, 5.0, r);
	c += vec3(1.0, 0.78, 0.45) * (cone * 0.42 + exp(-r * 0.13) * (0.42 + 0.05 * sin(t * 7.0)));

	// torches at the gate
	for (int i = 0; i < 2; i++) {
		vec2 f = q - vec2(i == 0 ? 113.7 : 146.3, 334.0);
		c += vec3(1.0, 0.52, 0.18) * exp(-dot(f, f) * 0.012) * (0.30 + 0.12 * n2(vec2(t * 6.0, float(i) * 7.0)));
	}

	// mist, heavy where the Drowned come from
	float top = 1.0 - smoothstep(-6.0, 95.0, q.y), mi = fbm(q * vec2(0.018, 0.034) + vec2(t * 0.035, t * 0.01));
	float fog = clamp(top * 1.15 * smoothstep(0.12, 0.7, mi + top * 0.35) + smoothstep(0.52, 0.85, mi) * 0.20, 0.0, 0.94);
	if (flat_look) fog = smoothstep(0.30, 0.33, fog) * 0.22 + smoothstep(0.55, 0.58, fog) * 0.28 + smoothstep(0.78, 0.81, fog) * 0.3;
	c = mix(c, look == 0 ? vec3(0.36, 0.43, 0.47) : look == 1 ? vec3(0.40, 0.55, 0.66) : vec3(0.16, 0.24, 0.42), fog);
	vec2 z = UV - 0.5;
	COLOR = vec4(c * (1.0 - dot(z, z) * (look == 0 ? 0.75 : 0.5)), 1.0);
}
