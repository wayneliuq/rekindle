shader_type canvas_item;
render_mode unshaded;
// A booster pack: foil with the picture of one of its cards, crimped at both ends, creased and shiny. It is torn from the left along
// a ragged line under the top crimp. Two quads share this: the pack, and the strip that curls away from it.

global uniform vec3 foil_light;
uniform sampler2D art : source_color, filter_linear_mipmap;
uniform vec4 area = vec4(0.0, 0.0, 1.0, 1.0);  // which part of the pack this quad covers
uniform vec3 tint = vec3(0.4, 0.8, 0.7);
uniform float ratio = 1.52;  // height / width
uniform float seed = 0.0;
uniform float tear = 0.0;  // how far it is torn, from the left
uniform bool cut = false;  // the strip is drawn by its own quad
uniform bool strip = false;
uniform vec3 inside = vec3(1.0);  // the light that comes out of it

float h(vec2 q) { q = fract(q * vec2(123.34, 456.21)); q += dot(q, q + 45.32); return fract(q.x * q.y); }
float n2(vec2 q) {
	vec2 i = floor(q), f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + 1.0), f.x), f.y);
}
vec3 hue(float a) { return 0.5 + 0.5 * cos(TAU * (a + vec3(0.0, 0.33, 0.67))); }

// the surface of the foil: a pillow, with creases that gather at the crimps
float bump(vec2 q) {
	float ends = min(q.y, 1.0 - q.y);
	float fold = n2(vec2(q.x * 22.0 + seed, q.y * 3.0)) * exp(-max(ends - 0.07, 0.0) * 9.0);
	float crease = abs(n2(q * vec2(4.0, 6.0) + seed * 3.0) - 0.5) * 0.6 + n2(q * vec2(13.0, 17.0) + seed) * 0.12;
	vec2 side = q * (1.0 - q);
	return pow(clamp(side.x * 4.0, 0.0, 1.0), 0.45) * pow(clamp(side.y * 4.0, 0.0, 1.0), 0.3) * 1.5 + fold * 0.55 + crease * 0.45;
}

void fragment() {
	vec2 q = area.xy + UV * area.zw;
	float bent = 0.0;
	if (strip) {
		bent = max(tear - q.x, 0.0);
		q.y += 0.26 * bent * bent + 0.035 * smoothstep(0.0, 0.12, bent);
	}
	float line = 0.108 + 0.012 * (n2(vec2(q.x * 26.0, seed)) - 0.5) + 0.005 * h(vec2(floor(q.x * 80.0), seed));
	float teeth = abs(fract(q.x * 30.0) - 0.5) * 0.016;
	float waist = 0.010 * smoothstep(0.0, 0.2, q.y) * smoothstep(0.0, 0.2, 1.0 - q.y);
	float a = smoothstep(0.0, 0.003, q.y - teeth) * smoothstep(0.0, 0.003, 1.0 - teeth - q.y) * smoothstep(0.0, 0.005, q.x - waist) * smoothstep(0.0, 0.005, 1.0 - waist - q.x);
	if (strip) a *= smoothstep(0.002, -0.002, q.y - line);
	else if (cut) a *= smoothstep(-0.002, 0.002, q.y - line);

	float e = 0.004, b = bump(q);
	vec3 n = normalize(vec3((b - bump(q + vec2(e, 0.0))) / e, (b - bump(q + vec2(0.0, e / ratio))) / e, 7.0));
	bool crimp = q.y < 0.068 || q.y > 0.932;
	if (crimp) n = normalize(vec3(sin(q.x * TAU * 44.0) * 0.55, 0.0, 1.0));
	vec3 l = normalize(vec3(-0.45 + foil_light.x * 1.2, -0.65 + foil_light.y, 0.9));
	float lit = 0.35 + 0.85 * max(dot(n, l), 0.0);
	float shine = pow(max(dot(n, normalize(l + vec3(0.0, 0.0, 1.0))), 0.0), 34.0);

	vec3 ground = tint * mix(0.42, 0.10, smoothstep(0.0, 0.55, q.y));
	vec2 at = vec2((q.x - 0.5) / 1.34 + 0.5, (q.y - 0.625) / (1.34 * 0.9 / ratio) + 0.5);
	float seen = smoothstep(0.24, 0.42, q.y) * smoothstep(0.985, 0.86, q.y);
	vec3 c = mix(ground, texture(art, clamp(at, vec2(0.01), vec2(0.99))).rgb * 1.12, seen);
	if (crimp) c = mix(tint, vec3(0.9, 0.86, 0.78), 0.35) * 0.55;
	float thread = smoothstep(0.004, 0.0, abs(q.y - 0.076)) + smoothstep(0.004, 0.0, abs(q.y - 0.924));
	c = mix(c, vec3(0.95, 0.74, 0.38), thread * 0.8);
	c *= lit;
	float ph = foil_light.x * 1.1 + foil_light.y * 0.8 + foil_light.z * 2.0 + q.x * 0.9 + q.y * 0.6 + b * 0.35;
	c += mix(vec3(1.0), hue(ph), 0.45) * shine * (crimp ? 0.35 : mix(0.55, 0.30, seen));
	c += hue(ph * 1.4) * pow(0.5 + 0.5 * sin(ph * TAU), 6.0) * mix(0.16, 0.05, seen);

	if (strip) {
		c *= 1.0 + 0.5 * smoothstep(0.0, 0.15, bent) - 0.75 * smoothstep(0.15, 0.9, bent);
		c += inside * smoothstep(0.02, 0.0, line - q.y) * step(q.x, tear) * 0.9;
	} else if (cut) {
		float open = smoothstep(0.0, 0.05, tear - q.x);
		c = mix(c, vec3(0.94), open * smoothstep(0.011, 0.005, q.y - line));
		c += inside * open * exp(-(q.y - line) * 16.0) * 0.55;
	}
	COLOR = vec4(c, a) * COLOR;
}
