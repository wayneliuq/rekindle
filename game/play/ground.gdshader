shader_type canvas_item;
// Things on the map, and the parts of the map that stand in front of them (see Field._stand). The camera looks down at 50 degrees, so a
// point drawn at row y with height h stands at depth y + h * cos(50): it hides whatever stands at less.

uniform sampler2D height : filter_linear;
uniform vec2 ends;
const float ROWS = 353.0;
const float LEAN = 0.6428;
const float SLACK = 1.2;  // so the ground under a foot and low grass don't nibble at it
varying vec4 said;

void vertex() {
	said = COLOR;
}

void fragment() {
	if (said.a > 1.5) {
		float y = UV.y * ROWS;
		float stands = y + LEAN * mix(ends.x, ends.y, texture(height, UV).r);
		float foot = max(y, said.r * 400.0) + LEAN * (said.g * 100.0 - 50.0);
		COLOR = vec4(texture(TEXTURE, UV).rgb, smoothstep(SLACK, SLACK + 0.7, stands - foot));
	}
}
