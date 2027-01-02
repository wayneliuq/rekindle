shader_type canvas_item;
// The painted map with everything that moves on it: sea, foam, lighthouse beam, gate torches and mist.
// Distances are in art units: the map is 260 x 353 of them.
// This covers most of the screen in every picture, so each part is worked out only where it shows, and noise is looked up (tools/make_noise.py).

uniform sampler2D mask : filter_linear;  // red: distance from the shore, green: ponds
uniform sampler2D noise : filter_linear, repeat_enable;  // red: random numbers, green: soft noise in four sizes
uniform float t = 0.0;  // seconds; stands still while nobody looks (Field.tick)
uniform vec2 from = vec2(0.0);  // the corner of the map, in art units
uniform vec2 land = vec2(260.0, 353.0);  // its size

float n2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	return textureLod(noise, (i + f * f * (3.0 - 2.0 * f) + 0.5) / 512.0, 0.0).r;
}

float fbm(vec2 p) {
	return textureLod(noise, p / 32.0 + 0.5 / 512.0, 0.0).g;
}

void fragment() {
	vec2 q = UV * land + from;
	vec4 w = texture(mask, UV);
	float sea = smoothstep(0.004, 0.03, w.r), pond = smoothstep(0.4, 0.9, w.g);
	float water = sea + pond;
	vec2 d = vec2(0.0);
	if (water > 0.0) d = vec2(n2(q * 0.16 + vec2(t * 0.5, t * 0.23)), n2(q * 0.16 + vec2(9.0 - t * 0.4, t * 0.31))) - 0.5;
	vec3 c = texture(TEXTURE, UV + d * (sea * 0.010 + pond * 0.003)).rgb;

	if (water > 0.0) {
		vec3 fc = vec3(0.86, 0.98, 0.97);
		if (sea > 0.0) {  // foam rolls in along the shore
			float shore = w.r * 200.0 / 6.0;
			float wob = fbm(q * 0.13 + vec2(0, t * 0.12)) * 7.0;
			float foam = smoothstep(0.72, 0.98, sin(shore * 0.95 + wob - t * 1.5)) * exp(-shore * 0.16) * smoothstep(0.2, 0.55, n2(q * 0.55 + t * 0.3));
			foam += (1.0 - smoothstep(0.2, 1.7 + 0.9 * sin(t * 1.1 + q.y * 0.11), shore)) * 0.85 * smoothstep(0.25, 0.6, n2(q * 0.8 - t * 0.2));
			c = mix(c, fc, clamp(foam * sea * 0.8, 0.0, 1.0));
		}
		float gl = n2(q * vec2(0.35, 1.1) + vec2(t * 0.45, -t * 0.3)) * n2(q * vec2(0.5, 1.3) - vec2(t * 0.35, 0.0));
		c += fc * gl * gl * gl * gl * gl * 6.0 * (sea * 0.28 + pond * 0.10);
	}

	// lighthouse beam and lamp
	vec2 e = q - vec2(216.0, 57.0);
	float r = length(e * vec2(1.0, 1.3));
	vec2 beam = vec2(cos(t * 0.42), sin(t * 0.42));
	if (r < 48.0 || dot(vec2(e.x, e.y * 1.3), beam) > 0.98 * r) {
		float da = abs(mod(atan(e.y * 1.3, e.x) - t * 0.42 + PI, TAU) - PI);
		float cone = (1.0 - smoothstep(0.02, 0.17, da)) * exp(-r * 0.012) * smoothstep(2.0, 14.0, r) * (0.7 + 0.5 * fbm(q * 0.08 + vec2(t * 0.2, 0)));
		c += vec3(1.0, 0.78, 0.45) * (cone * 0.42 + exp(-r * 0.13) * (0.42 + 0.05 * sin(t * 7.0)));
	}

	// torches at the gate
	if (q.y > 308.0) for (int i = 0; i < 2; i++) {
		vec2 f = q - vec2(i == 0 ? 113.7 : 146.3, 334.0);
		c += vec3(1.0, 0.52, 0.18) * exp(-dot(f, f) * 0.012) * (0.30 + 0.12 * n2(vec2(t * 6.0, float(i) * 7.0)));
	}

	// mist, heavy where the Drowned come from
	float top = 1.0 - smoothstep(-6.0, 95.0, q.y - from.y), mi = fbm(q * vec2(0.018, 0.034) + vec2(t * 0.035, t * 0.01));
	float fog = clamp(top * 1.15 * smoothstep(0.12, 0.7, mi + top * 0.35) + smoothstep(0.52, 0.85, mi) * 0.20, 0.0, 0.94);
	c = mix(c, vec3(0.40, 0.55, 0.66), fog);
	vec2 z = UV - 0.5;
	COLOR = vec4(c * (1.0 - dot(z, z) * 0.5), 1.0);
}
