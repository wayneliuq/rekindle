shader_type canvas_item;
// Things on the map, without what the map hides (see Field._stand). The camera looks down at 50 degrees, so a point drawn at row y with
// height h stands at depth y + h * cos(50): it hides whatever stands at less.

uniform sampler2D height : filter_linear;
uniform vec2 ends;  // the heights of black and white
const vec2 MAP = vec2(260.0, 353.0);
const float LEAN = 0.6428;
const float SLACK = 1.2;  // so the ground under a foot and low grass don't nibble at it
varying vec2 at;
varying vec4 tint;
varying vec2 foot;

void vertex() {
	at = VERTEX;
	foot = floor(COLOR.rg / 8.0);
	tint = vec4(COLOR.rg - foot * 8.0, COLOR.ba);
}

void fragment() {
	if (foot.x > 0.0) {
		vec4 c = texture(TEXTURE, UV) * tint;
		vec2 uv = at / MAP;
		if (all(greaterThan(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0)))) {
			float map = at.y + LEAN * mix(ends.x, ends.y, texture(height, uv).r);
			float mine = max(at.y, foot.x - 1.0) + LEAN * (foot.y / 4.0 - 50.0);
			c.a *= 1.0 - smoothstep(SLACK, SLACK + 0.7, map - mine);
		}
		COLOR = c;
	}
}
