shader_type canvas_item;
render_mode unshaded;
// The painted subject of an epic card, cut out of its picture: it comes up out of the ground and burns away into light.

uniform sampler2D art : source_color, filter_linear;
uniform sampler2D clear : filter_linear;  // white where the picture shows its background; all cards on one sheet
uniform vec4 cell;  // this card's place on that sheet
uniform vec4 hue : source_color;
uniform bool soft = false;  // a picture that is mostly ground or sky fades out all around
uniform float sunk = 0.0;  // how much of it is still under the ground
uniform float gone = 0.0;  // how much of it has burnt away
uniform float heat = 0.0;  // how much it glows all over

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

void fragment() {
	float shape = 1.0 - texture(clear, cell.xy + clamp(UV, vec2(0.01), vec2(0.99)) * cell.zw).r;
	// the ground swallows its foot, and the picture's own edges never show
	float ground = smoothstep(0.0, 0.2, 1.0 - sunk - UV.y - 0.05 * n2(UV * 9.0));
	float edge = smoothstep(0.0, 0.24, UV.x) * smoothstep(0.0, 0.24, 1.0 - UV.x) * smoothstep(0.0, 0.05, UV.y);
	if (soft) edge *= 1.0 - smoothstep(0.55, 1.0, length((UV - vec2(0.5, 0.52)) * vec2(2.0, 2.0)));
	float grain = n2(UV * 6.0) * 0.65 + n2(UV * 19.0) * 0.35;
	float left = grain * 0.75 + UV.y * 0.25 - gone * 1.15 + 0.08;
	float burnt = 1.0 - smoothstep(0.0, 0.14, left);
	vec3 c = texture(art, UV).rgb * 1.2;
	c = mix(hue.rgb, c, smoothstep(0.25, 0.6, shape));
	c += hue.rgb * (heat * (0.25 + dot(c, vec3(0.33))) + burnt * step(0.001, gone) * 1.2);
	COLOR = vec4(c, smoothstep(0.12, 0.6, shape) * ground * edge * smoothstep(-0.08, 0.0, left) * COLOR.a);
}
