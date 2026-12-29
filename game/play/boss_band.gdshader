shader_type canvas_item;
render_mode unshaded;
// The band that warns of a boss. It is nothing like the band of an epic card: claws rip the screen, jaws open, and in the dark
// between them a face lights up from within (`face`: alpha its shape, colour how strongly it shines).
// p is measured in screen widths from the middle of the band, down is positive.

uniform float t = 0.0;  // seconds since it began
uniform float open = 1.0;  // how far the jaws are open, 0 to 1
uniform float claws = 0.0;  // how far the claws have ripped, 0 to 1
uniform float claws_left = 0.0;  // how much of that still shows
uniform float awake = 1.0;  // how brightly the face shines
uniform float tall = 2.17;  // the screen's height for its width
uniform float middle = -0.27;  // how high the band's middle is
uniform float half_ = 0.32;  // half its height
uniform float height = -0.165;  // what of the face is in its middle
uniform float large = 0.72;
uniform float opened = 0.8;  // when the jaws are open
uniform float dim = 0.30;
uniform vec4 blood : source_color = vec4(0.86, 0.10, 0.07, 1.0);
uniform sampler2D face : filter_linear_mipmap, repeat_disable;

float h(vec2 q) {
	q = fract(q * vec2(123.34, 456.21));
	q += dot(q, q + 45.32);
	return fract(q.x * q.y);
}

float n2(vec2 q) {
	vec2 i = floor(q), f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + 1.0), f.x), f.y);
}

float fbm(vec2 q) {
	return 0.5 * n2(q) + 0.25 * n2(q * 2.1 + 5.0) + 0.13 * n2(q * 4.3 + 9.0) + 0.07 * n2(q * 8.9);
}

// how far a row of teeth stands in at x: each of another length
float tooth(float x, float many, float row) {
	float i = floor(x * many), f = fract(x * many);
	float tip = 0.35 + 0.3 * h(vec2(i, row));
	float up = f < tip ? f / tip : (1.0 - f) / (1.0 - tip);
	return pow(up, 1.25) * (0.45 + 0.55 * h(vec2(i, row + 7.0)));
}

vec4 look(vec2 q, float blur) {
	vec2 u = clamp(q / vec2(1.0, 1.25) + vec2(0.5, 0.62), vec2(0.004), vec2(0.996));
	return textureLod(face, u, blur) * step(0.0, q.y + 0.775);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.0, tall) - vec2(0.0, middle);
	// the jaws
	float row = step(0.0, p.y);
	float bite = 0.085 * tooth(p.x + 0.5 + row * 0.03, 11.0, row) + 0.012 * n2(vec2(p.x * 40.0, row));
	float off = abs(p.y) - (half_ + 0.03) * open + bite * smoothstep(0.0, 0.5, open);
	float in_band = smoothstep(0.003, -0.003, off) * step(0.002, open);

	vec4 all = vec4(0.05, 0.0, 0.01, dim * open);  // the battle around it, in its shadow
	all.rgb += blood.rgb * 0.30 * exp(-max(off, 0.0) * 6.0) * open;

	if (in_band > 0.0) {
		vec2 shake = vec2(n2(vec2(t * 31.0, 1.0)) - 0.5, n2(vec2(t * 29.0, 5.0)) - 0.5) * 0.006 * exp(-abs(t - opened) * 6.0);
		vec2 q = (p + shake) / large * (1.05 - 0.025 * t) + vec2(0.0, height);
		float smoke = fbm(p * vec2(2.4, 3.2) + vec2(t * 0.10, t * 0.30) + fbm(p * 3.0 - t * 0.3) * 1.2);
		float fire = smoothstep(-0.30, 0.45, p.y) * 0.9 + 0.25;
		vec3 c = blood.rgb * smoke * smoke * fire * 0.75;
		vec4 its = look(q, 0.0);
		float edge = clamp(its.a - look(q + vec2(0.0, 0.016), 2.5).a, 0.0, 1.0);  // lit from below
		float side = clamp(its.a - look(q + vec2(0.012 * sign(q.x), 0.0), 2.5).a, 0.0, 1.0);
		c = mix(c, vec3(0.012, 0.004, 0.008) + blood.rgb * 0.05 * smoke, its.a);
		c += blood.rgb * (edge * 1.1 + side * 0.55);
		float v = its.r * its.a;
		float halo = look(q, 4.5).r;
		float beat = 0.88 + 0.12 * sin(t * 7.0) * n2(vec2(t * 3.0, 2.0));
		c += (blood.rgb * v * 1.5 + vec3(1.0, 0.75, 0.45) * pow(v, 3.0) * 1.1) * awake * beat;
		c += blood.rgb * halo * 0.9 * awake;
		c *= 1.0 - 0.82 * smoothstep(0.02, 0.14, p.y + (0.32 - half_) * 0.4);  // the words are read there
		c *= 1.0 - 0.5 * smoothstep(0.32, 0.52, abs(p.x));
		all = mix(all, vec4(c, 1.0), in_band);
	}
	float rim = exp(-abs(off) * 160.0) * step(0.002, open);
	all.rgb = mix(all.rgb, blood.rgb * 1.15, rim * 0.9);
	all.a = max(all.a, rim * 0.9);

	// three claws rip across it first
	vec2 r = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p;
	for (int i = 0; i < 3; i++) {
		float k = float(i) - 1.0;
		float along = (r.x + 0.62) / 1.24 + k * 0.06;
		float wide = 0.030 * smoothstep(0.0, 0.35, along) * smoothstep(1.0, 0.55, along) * (0.75 + 0.5 * n2(vec2(r.x * 26.0, k)));
		float d = abs(r.y - k * 0.135 - 0.05 * sin(r.x * 3.0 + k)) - wide * claws_left;
		float cut = smoothstep(0.003, -0.003, d) * step(along, claws * 1.15) * step(0.0, along) * step(0.01, claws_left);
		float hot = exp(-max(d, 0.0) * 55.0) * step(along, claws * 1.15) * smoothstep(0.0, 0.1, along) * smoothstep(1.05, 0.9, along) * claws_left;
		all.rgb = mix(all.rgb, blood.rgb * 1.3, hot * 0.7);
		all.a = max(all.a, hot * 0.7);
		all = mix(all, vec4(1.0, 0.80, 0.62, 1.0), cut);
	}
	COLOR = vec4(all.rgb, all.a * COLOR.a);
}
