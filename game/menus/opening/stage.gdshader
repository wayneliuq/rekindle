shader_type canvas_item;
render_mode unshaded;
// What is behind an opening: darkness with drifting mist in the colour of the pack, and rays of light behind the card of the moment.

uniform vec2 size = vec2(1179.0, 2556.0);
uniform vec2 at = vec2(590.0, 1100.0);  // where the light is
uniform vec3 tint = vec3(0.3, 0.7, 0.6);
uniform vec3 light = vec3(1.0, 0.77, 0.36);
uniform float mist = 1.0;
uniform float rays = 0.0;  // 0 = none
uniform float prism = 0.0;  // 1 = the rays have all colours
uniform float clock = 0.0;

float h(vec2 q) { q = fract(q * vec2(123.34, 456.21)); q += dot(q, q + 45.32); return fract(q.x * q.y); }
float n2(vec2 q) {
	vec2 i = floor(q), f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + 1.0), f.x), f.y);
}
// a value for every direction, without a seam
float fan(float a, float many, float own) {
	float x = a * many, i = floor(x), f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(h(vec2(mod(i, many), own)), h(vec2(mod(i + 1.0, many), own)), f);
}
vec3 hue(float a) { return 0.5 + 0.5 * cos(TAU * (a + vec3(0.0, 0.33, 0.67))); }

void fragment() {
	vec2 d = (UV * size - at) / 1179.0;
	float r = length(d), a = atan(d.y, d.x) / TAU + 0.5;
	float fog = n2(d * 3.0 + vec2(clock * 0.05, clock * 0.09)) * 0.6 + n2(d * 7.0 - vec2(clock * 0.07, clock * -0.05)) * 0.4;
	vec3 c = vec3(0.022, 0.034, 0.052) + tint * mist * (0.30 * exp(-r * r * 2.6) + 0.10 * fog * exp(-r * 1.1));
	if (rays > 0.0) {
		float beam = pow(fan(fract(a + clock * 0.012), 26.0, 1.0), 2.5) * 0.9 + pow(fan(fract(a - clock * 0.019), 41.0, 2.0), 3.5) * 0.8;
		vec3 own = mix(light, 0.45 + 0.75 * hue(a * 4.0 + clock * 0.06 - r * 0.7), prism * 0.5);
		c += own * rays * (beam * smoothstep(0.05, 0.42, r) * exp(-r * 0.95) * 1.75 + 0.65 * exp(-r * r * 5.0));
	}
	c += (h(UV * size) - 0.5) / 160.0;  // no bands in the dark
	COLOR = vec4(c, 1.0) * COLOR;
}
