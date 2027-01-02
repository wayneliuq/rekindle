shader_type canvas_item;
render_mode blend_add, unshaded;
// The pale glow around a card that Fades, with wisps that rise off it. It lies behind the card. Distances are in card widths.
#include "mist.gdshaderinc"

uniform float width = 250.0;
uniform bool whole = false;
varying vec2 p;

void vertex() { p = VERTEX / width; }

void fragment() {
	float high = whole ? 1.37 : 1.38;
	float fog = mist(p * vec2(1.0, 0.8));
	float far = card_edge(p, high, whole ? 0.03 : 0.0);
	float over = smoothstep(0.25, -0.05, p.y);  // the wisps reach higher over the card than beside it
	float reach = mix(0.10, 0.22, over);
	float glow = 1.0 - smoothstep(0.0, reach, far + (0.5 - fog) * 0.10);
	glow *= glow * smoothstep(0.15, 0.75, fog) * smoothstep(-0.16, -0.02, far);
	vec3 moon = mix(vec3(0.50, 0.84, 1.0), vec3(0.70, 0.68, 1.0), smoothstep(0.35, 0.8, fog));
	COLOR = vec4(moon * glow * 0.60 * COLOR.rgb, COLOR.a);
}
