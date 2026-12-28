shader_type canvas_item;
// A card that burns away from the bottom right up. `burnt` goes from 0 (whole) to 1 (gone); `room` is the size of the card.
uniform float burnt : hint_range(0.0, 1.0) = 0.0;
uniform vec2 room = vec2(250.0, 345.0);
varying vec2 place;

float dice(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(dice(i), dice(i + vec2(1.0, 0.0)), f.x), mix(dice(i + vec2(0.0, 1.0)), dice(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() { place = VERTEX / room; }

void fragment() {
	vec2 p = place * vec2(1.0, 1.38);
	float rough = noise(p * 5.0) * 0.55 + noise(p * 13.0) * 0.3 + noise(p * 31.0) * 0.15;
	float left = (1.0 - place.y) * 0.75 + (1.0 - place.x) * 0.18 + rough * 0.55 - burnt * 1.55;  // below 0 the card is gone
	vec3 paper = COLOR.rgb * mix(vec3(0.16, 0.11, 0.09), vec3(1.0), smoothstep(0.03, 0.22, left));
	vec3 fire = mix(vec3(1.0, 0.86, 0.45), vec3(0.95, 0.32, 0.08), smoothstep(0.0, 0.05, left));
	COLOR.rgb = mix(fire * 1.15, paper, smoothstep(0.015, 0.06, left));
	COLOR.a *= smoothstep(-0.012, 0.0, left);
}
