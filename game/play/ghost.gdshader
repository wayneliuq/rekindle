shader_type canvas_item;
// A card that Fades, drawn as if it were only half here: its edges come off in mist, the map shows through it, and pale light runs over it.
// It lies on everything the card itself draws. Distances are in card widths. `gone` takes it from here (0) to nowhere (1).
// The mist repeats every 40 steps and foil_light.z starts again at 10, so what it is multiplied by must be a multiple of 4.
#include "mist.gdshaderinc"

uniform float width = 250.0;
uniform vec2 at = vec2(0.0);  // where this piece lies on the card
uniform bool whole = false;
uniform bool signed_ = true;  // an element sign in the corner
uniform float dim = 1.0;  // less for a card that cannot be paid for
uniform float gone : hint_range(0.0, 1.0) = 0.0;
varying vec2 p;

void vertex() { p = VERTEX / width + at; }

void fragment() {
	float high = whole ? 1.37 : 1.38;
	float fog = mist(p);
	float deep = -card_edge(p, high, whole ? 0.03 : 0.0);  // how far inside the card
	// the cost, the element and the words stay firm, so that the card can be read
	vec2 gem = abs(p - (whole ? vec2(0.134, 0.144) : vec2(0.116, 0.120))) / (whole ? vec2(0.150, 0.176) : vec2(0.190, 0.222));
	float sign_ = length(p - (whole ? vec2(0.866, 0.133) : vec2(0.116, 0.400))) / 0.118;
	float firm = 1.0 - smoothstep(0.96, 1.12, min(gem.x + gem.y, signed_ ? sign_ : 9.0));
	float low = smoothstep(high * 0.60, high * 0.66, p.y);
	float lum = dot(COLOR.rgb, vec3(0.3, 0.55, 0.15)) / dim;
	float ink = low * smoothstep(0.35, 0.7, lum);

	float here = mix(0.50 + 0.42 * smoothstep(0.30, 0.72, fog), whole ? 0.80 : 0.94, low);
	here = mix(here, 1.0, max(firm, ink));
	float edge = smoothstep(0.0, 0.085, deep - 0.13 * (1.0 - fog) + 0.045);
	here *= max(edge, max(firm, ink * smoothstep(0.0, 0.02, deep)));

	// moonlight: paler and colder, and a band of light that drifts across
	float ph = foil_light.z * 2.0 + dot(foil_light.xy, vec2(1.1, 0.8)) + dot(p, vec2(0.62, 0.42)) + fog * 0.35;
	float band = pow(0.5 + 0.5 * sin(ph * TAU), 5.0);
	vec3 moon = mix(vec3(0.60, 0.90, 1.0), vec3(0.84, 0.74, 1.0), 0.5 + 0.5 * sin((ph + p.y) * TAU));
	float soft = 1.0 - max(firm, ink);
	vec3 c = mix(COLOR.rgb, moon * (0.10 + 1.05 * lum) * dim, 0.42 * soft);
	c += moon * dim * soft * (band * 0.34 + 0.16 * smoothstep(0.55, 0.85, fog)) * (1.0 - 0.55 * low);
	c += moon * dim * soft * (1.0 - smoothstep(0.02, 0.15, deep)) * 0.35;  // the edges glow where they come apart

	float left = fog * 0.7 + 0.3 * p.y / high - gone * 1.25 + 0.1;
	if (gone > 0.0) {
		here *= smoothstep(0.0, 0.16, left);
		c = mix(moon, c, smoothstep(0.05, 0.3, left));
	}
	COLOR = vec4(c, COLOR.a * here);
}
