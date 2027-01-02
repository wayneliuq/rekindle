shader_type canvas_item;
// The sea over the land (Drownmother's tide): it comes in from the right as far as `line`, in art units, with foam at its edge. Before it
// comes, a glowing line shows how far it will reach.

uniform float line = 300.0;
uniform float warn = 0.0;  // how bright the line of the next tide is
uniform float next = 300.0;
uniform float still = 0.0;  // Reduce motion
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
	for (int i = 0; i < 4; i++) {
		s += a * n2(p);
		p = p * 2.03 + 7.1;
		a *= 0.5;
	}
	return s;
}

void fragment() {
	float t = TIME * (1.0 - still * 0.8);
	vec2 q = UV * land + from;
	float edge = (fbm(vec2(q.y * 0.045, t * 0.18)) - 0.5) * 34.0 + sin(q.y * 0.11 + t * 0.9) * 2.5;
	float in_ = q.x - line + edge;  // how far inside the water
	float wall = 1.0 - smoothstep(306.0, 314.0, q.y);
	float body = smoothstep(0.0, 3.0, in_);
	// deep and shallow, with light that dances on the ground under it
	vec2 w = q * 0.075 + vec2(fbm(q * 0.05 + t * 0.12), fbm(q * 0.05 - t * 0.1)) * 2.2;
	float net = pow(1.0 - abs(n2(w + t * 0.16) - n2(w * 1.3 - t * 0.13)), 9.0);
	vec3 c = mix(vec3(0.10, 0.52, 0.56), vec3(0.02, 0.20, 0.32), smoothstep(0.0, 70.0, in_));
	c += vec3(0.35, 0.72, 0.68) * net * 0.38;
	float a = body * mix(0.62, 0.86, smoothstep(0.0, 60.0, in_));
	// rows of foam run in behind the edge
	float lace = smoothstep(0.42, 0.72, fbm(q * vec2(0.22, 0.16) + vec2(t * 0.5, 0.0)));
	float foam = (1.0 - smoothstep(1.0, 6.5, abs(in_ - 2.0))) * (0.55 + 0.45 * lace);
	foam += smoothstep(0.80, 1.0, sin(in_ * 0.34 + edge * 0.5 + t * 2.2)) * exp(-max(in_, 0.0) * 0.045) * lace * body;
	c = mix(c, vec3(0.90, 0.99, 0.97), clamp(foam, 0.0, 1.0));
	a = max(a, clamp(foam, 0.0, 1.0) * 0.95 * step(-5.0, in_));
	// how far the next one comes
	float to = q.x - next + edge * 0.35;
	float mark = (1.0 - smoothstep(0.6, 1.9, abs(to))) * step(0.35, fract((q.y + t * 9.0) / 11.0));
	float veil = smoothstep(0.0, 1.0, to) * 0.20 * (0.75 + 0.25 * sin(t * 6.0));
	float hint = warn * max(mark, veil);
	c = mix(c, vec3(0.55, 1.0, 0.95), hint * (1.0 - a));
	a = max(a, hint);
	COLOR = vec4(c, a * wall);
}
