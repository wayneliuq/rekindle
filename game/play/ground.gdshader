shader_type canvas_item;
// Things on the map, without what the map hides (see Field._stand). The camera looks down at 50 degrees, so a point drawn at row y with
// height h stands at depth y + h * cos(50): it hides whatever stands at less.

uniform sampler2D height : filter_linear;
uniform vec2 ends;  // the heights of black and white
uniform vec2 from = vec2(0.0);  // the corner of the map, in art units
uniform vec2 land = vec2(260.0, 353.0);  // its size
const float LEAN = 0.6428;
const float SLACK = 1.2;  // so the ground under a foot and low grass don't nibble at it
uniform float since = 0.0;  // battle time since all this was drawn: who walks goes on until it is drawn again (Field.drift)
varying vec2 at;
varying vec4 tint;
varying vec2 foot;

void vertex() {
	vec4 more = floor(COLOR / 8.0);
	tint = COLOR - more * 8.0;
	foot = more.rg;
	vec2 way = foot.x > 0.0 ? more.ba : more.bg;  // what has no foot has its way in there
	if (more.b > 0.0) VERTEX += (way - 512.0) * 0.5 * since;
	if (foot.x <= 0.0) foot = vec2(0.0);
	at = VERTEX;
}

void fragment() {
	if (foot.x > 0.0) {
		vec4 c = texture(TEXTURE, UV) * tint;
		vec2 uv = (at - from) / land;
		if (all(greaterThan(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0)))) {
			float map = at.y + LEAN * mix(ends.x, ends.y, texture(height, uv).r);
			float mine = max(at.y, foot.x - 1.0) + LEAN * (foot.y / 4.0 - 50.0);
			c.a *= 1.0 - smoothstep(SLACK, SLACK + 0.7, map - mine);
		}
		COLOR = c;
	} else {
		COLOR = texture(TEXTURE, UV) * tint;
	}
}
