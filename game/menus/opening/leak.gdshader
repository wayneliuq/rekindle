shader_type canvas_item;
render_mode unshaded, blend_add;
// The light that shoots up out of a torn pack. The bottom of the quad is the torn line.

uniform vec3 light = vec3(1.0, 0.8, 0.45);
uniform float from = 0.2;  // the pack's left edge on this quad
uniform float to = 0.8;
uniform float tear = 0.0;
uniform float power = 1.0;
uniform float clock = 0.0;

float h(float x) { return fract(sin(x * 91.7) * 4375.5); }
float n1(float x) { float i = floor(x), f = fract(x); return mix(h(i), h(i + 1.0), f * f * (3.0 - 2.0 * f)); }

void fragment() {
	float up = 1.0 - UV.y;
	float x = 0.5 + (UV.x - 0.5) / (0.62 + 0.55 * up);  // it fans out
	float on = (x - from) / (to - from);
	float open = smoothstep(-0.03, 0.05, on) * smoothstep(tear + 0.03, tear - 0.10, on);
	float beam = 0.35 + 0.9 * pow(n1(on * 15.0 + clock * 0.7), 2.0) + 0.6 * pow(n1(on * 33.0 - clock * 1.1), 3.0);
	vec3 c = light * beam * open * (exp(-up * 3.6) * 0.75 + exp(-up * 22.0) * 0.9) * smoothstep(1.0, 0.7, up);
	COLOR = vec4(c * power * smoothstep(0.0, 0.12, tear), 1.0) * COLOR.a;
}
