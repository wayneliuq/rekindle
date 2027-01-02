// Rising mist, and how near the edge of a card is: for the cards that Fade (ghost.gdshader) and the glow around them (aura.gdshader).
global uniform vec3 foil_light;  // the tilt of the phone, and a slow clock from 0 to 10

float dice(vec2 q) {
	q = mod(q, 40.0);
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}

float puff(vec2 q) {
	vec2 i = floor(q), f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(dice(i), dice(i + vec2(1.0, 0.0)), f.x), mix(dice(i + vec2(0.0, 1.0)), dice(i + 1.0), f.x), f.y);
}

float mist(vec2 q) {
	float bend = puff(q * 3.0 + vec2(7.0, foil_light.z * 8.0)) - 0.5;
	q.x += bend * 0.16;
	return puff(q * vec2(5.0, 3.6) + vec2(0.0, foil_light.z * 16.0)) * 0.62 + puff(q * vec2(12.0, 8.0) + vec2(3.0, foil_light.z * 32.0)) * 0.38;
}

// Below 0 inside the card.
float card_edge(vec2 q, float high, float rim) {
	vec2 half_ = vec2(0.5, high * 0.5), o = abs(q - half_) - half_ + 0.072 + rim;
	return length(max(o, vec2(0.0))) + min(max(o.x, o.y), 0.0) - 0.072;
}
