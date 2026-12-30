shader_type canvas_item;
render_mode unshaded;
// One layer of a card with depth. Distances are in the frame picture's pixels, from the corner of the card's window.

global uniform vec3 foil_light;  // the tilt of the phone, or of the card under a finger
uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform vec4 covers;  // what the picture covers
uniform vec2 seen;  // the corner of this layer
uniform float u = 1.0;
uniform vec2 slide;
uniform float stands = 0.0;  // the height that stays in place, 0 = none
uniform bool in_front = false;
varying vec2 at;

void vertex() {
	at = VERTEX / u + seen;
}

void fragment() {
	float grows = stands > 0.0 ? max(0.0, 1.0 - at.y / stands) * 1.3 : 1.0;
	vec2 uv = (at + clamp(foil_light.xy, vec2(-0.8), vec2(0.8)) * slide * grows - covers.xy) / covers.zw;
	COLOR = texture(picture, uv);
	if (in_front) {
		vec2 gem = abs(at - vec2(18.0, 27.0)) / vec2(126.0, 152.0);
		float free = min((gem.x + gem.y - 1.0) * 90.0, length(at - vec2(738.0, 18.0)) - 102.0);  // the gem, and the element sign
		COLOR.a *= smoothstep(-1.0, 1.0, free);
	}
}
