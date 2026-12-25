shader_type canvas_item;
render_mode blend_add, unshaded;
// The shine on a card, added on top of it: a soft metal sheen, a rainbow foil, a gold sunburst foil, or the splintered hologram of the heroes.
// It stays off the subject, the cost gem, the element sign and all words. Distances are in card widths.

global uniform vec3 foil_light;  // where the light is (tilt of the phone), and how far it has drifted on its own
uniform sampler2D art : source_color, filter_linear;
uniform sampler2D plate : source_color, filter_linear_mipmap;  // the frame of a whole card
uniform sampler2D clear : filter_linear;  // white where the picture shows its background; all cards on one sheet
uniform vec4 cell;  // this card's place on that sheet
uniform vec4 window;  // the picture on the card
uniform vec2 part = vec2(1.0);  // how much of the picture the window shows
uniform int tier = 1;
uniform bool whole = false;
uniform bool signed_ = true;  // an element sign in the corner
uniform float width = 250.0;
uniform float floor_y = 9.0;  // no shine on the picture below this
varying vec2 p;
varying float place;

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

vec3 hue(float a) {
	return 0.5 + 0.5 * cos(TAU * (a + vec3(0.0, 0.33, 0.67)));
}

// a sheet of splinters: x tells one splinter from the next, y is how near its edge is
vec2 splinter(vec2 q) {
	vec2 i = floor(q), f = fract(q);
	float near = 9.0, next = 9.0, own = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 c = vec2(float(x), float(y));
		float d = length(c + 0.15 + 0.7 * vec2(h(i + c), h(i + c + 17.0)) - f);
		if (d < near) { next = near; near = d; own = h(i + c + 5.0); }
		else if (d < next) next = d;
	}
	return vec2(own, next - near);
}

void vertex() {
	p = VERTEX / width;
	place = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).x / 1179.0;  // cards side by side do not all flash at once
}

void fragment() {
	vec2 a = (p - window.xy) / window.zw;
	float on = float(a.x > 0.0 && a.y > 0.0 && a.x < 1.0 && a.y < 1.0 && p.y < floor_y);
	// keep clear of the gem and the element sign
	vec2 g = abs(p - (whole ? vec2(0.134, 0.144) : vec2(0.116, 0.120)));
	vec2 e = p - (whole ? vec2(0.866, 0.133) : vec2(0.116, 0.400));
	float free = smoothstep(0.98, 1.06, whole ? g.x / 0.132 + g.y / 0.155 : g.x / 0.175 + g.y / 0.205);
	if (tier == 4) free = 1.0;  // a hero card has no gem
	if (signed_) free *= smoothstep(whole ? 0.099 : 0.112, whole ? 0.108 : 0.122, length(e));

	float ph = dot(foil_light.xy, vec2(1.1, 0.8)) + foil_light.z + place + dot(p, vec2(0.75, 0.55)) + n2(p * 3.2) * 0.22;
	float pass = 0.5 + 0.5 * sin(ph * TAU);  // the band of light that crosses the card
	vec3 silver = vec3(0.80, 0.90, 1.0), gold = vec3(1.0, 0.76, 0.36);

	// the picture's background
	float lum = dot(texture(art, a * part).rgb, vec3(0.33));
	float bare = texture(clear, cell.xy + clamp(a * part, vec2(0.01), vec2(0.99)) * cell.zw).r;
	vec3 c;
	if (tier == 1) {
		c = silver * (pow(pass, 4.0) * (0.12 + 0.6 * lum) + pow(pass, 40.0) * 0.16) * mix(0.3, 1.0, bare);
	} else {
		vec2 q = p * (whole ? 64.0 : 40.0), i = floor(q), o = vec2(h(i + 3.0), h(i + 11.0));
		float glint = smoothstep(0.10 + 0.24 * o.x * o.y, 0.0, length(fract(q) - 0.3 - 0.4 * o)) * pow(0.5 + 0.5 * sin((h(i) + ph * (1.0 + h(i + 7.0))) * TAU), 24.0);
		if (tier == 2) {
			c = hue(ph * 1.3) * pow(0.5 + 0.5 * sin(ph * TAU * 1.6), 2.0) * (0.16 + 1.0 * lum);
			c += (hue(ph + h(i)) * 0.5 + 0.5) * glint * 0.8;
			c *= mix(0.12, 1.0, bare);
		} else if (tier == 4) {
			vec2 s = splinter(p * (whole ? 9.0 : 5.0));
			float lit = pow(0.5 + 0.5 * sin((ph * 1.4 + s.x) * TAU), 3.0);
			c = hue(ph * 1.2 + s.x * 0.4 + p.y * 0.7) * (0.10 + 0.55 * lit) * (0.30 + 0.75 * lum);
			c += hue(ph + s.x) * smoothstep(0.04, 0.0, s.y) * (0.03 + 0.20 * lit);
			c += (hue(ph + h(i)) * 0.4 + 0.6) * glint * 0.8;
			c *= mix(0.10, 1.0, bare);
			c += hue(ph * 1.2 + p.y * 0.7) * pow(pass, 24.0) * 0.10;  // one thin band of light runs over the hero too
		} else {
			vec2 d = p - (window.xy + window.zw * vec2(0.5, 0.52));
			float ray = atan(d.y, d.x) / TAU * 44.0, r0 = floor(ray), f = fract(ray);
			float own = h(vec2(mod(r0, 44.0), 3.0));
			float beam = pow(0.5 + 0.5 * sin((own + ph * 1.2) * TAU), 2.0) * smoothstep(0.0, 0.12, f) * smoothstep(1.0, 0.88, f) * smoothstep(0.02, 0.30, length(d));
			c = mix(gold, hue(own * 0.5 + ph * 1.2 + length(d)), 0.55) * beam * (0.20 + 0.85 * lum);
			c += gold * pow(pass, 6.0) * (0.10 + 0.3 * lum);
			c += (gold + 0.3) * glint * 0.8;
			c *= mix(0.10, 1.0, bare);
		}
	}
	c *= on;

	// the metal around it
	vec3 rim = tier == 1 ? silver * pow(pass, 4.0) * 0.6 : tier != 3 ? hue(ph * 1.3 + p.y * 0.5) * (0.30 + 0.45 * pass) : mix(gold, hue(ph + p.y * 0.5), 0.35) * (0.45 + 0.75 * pow(pass, 2.0));
	if (whole) {
		vec4 f = texture(plate, p / vec2(1.0, 1332.0 / 972.0));
		float metal = smoothstep(0.25, 0.75, dot(f.rgb, vec3(0.33)));
		c = mix(c, rim * metal * 0.7, f.a);
	} else {
		vec2 half_ = vec2(0.5, 0.69), o = abs(p - half_) - half_ + 0.072;
		float edge = length(max(o, vec2(0.0))) + min(max(o.x, o.y), 0.0) - 0.072;
		float line = smoothstep(-0.024, -0.018, edge) * smoothstep(0.001, -0.004, edge);
		c = mix(c, rim, line);
	}
	COLOR = vec4(c * free * COLOR.rgb, COLOR.a);
}
