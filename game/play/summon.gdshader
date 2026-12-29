shader_type canvas_item;
render_mode unshaded;
// The band across the battle in which an epic card is summoned. In it is one of eight skies, in front of that a black shape against
// its light (`shape`, one for each card), which may reach out over the band's upper edge. Around it the battle is a little darker.
// p is measured in screen widths from the middle of the screen, down is positive; q is a place in the picture, measured the same way.

uniform int sky = 0;  // the order of Summon.SKIES
uniform float t = 0.0;  // seconds since it began
uniform float open = 1.0;  // how far it has opened, 0 to 1
uniform float drawn = 1.0;  // how much of its line of light has run across the screen before that
uniform float tall = 2.17;  // the screen's height for its width
uniform float middle = 0.0;  // how high the band's middle is
uniform float half_ = 0.33;  // half its height
uniform float slant = 0.1;  // how much it climbs to the right
uniform float dim = 0.5;  // how dark the battle gets around it
uniform float height = -0.3;  // what is in its middle, as a height in the picture,
uniform float large = 0.85;  // and how large the picture is
uniform float out_ = 0.0;  // how far the shape may reach out above
uniform vec4 low : source_color;  // the sky's darkest colour,
uniform vec4 mid : source_color;  // its own colour
uniform vec4 lit : source_color;  // and its light
uniform sampler2D shape : filter_linear_mipmap, repeat_disable;  // alpha: the black shape
uniform sampler2D painted : source_color, filter_linear_mipmap, repeat_disable;  // a painting to use instead of the sky
uniform bool has_painting = false;
uniform float rise = 0.0;  // how much the shape comes up from below while it shows
uniform vec2 sun = vec2(0.0, -0.25);  // where the light is in the picture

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

float fbm(vec2 q) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * n2(q);
		q = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * q + 7.3;
		a *= 0.5;
	}
	return v;
}

// shafts of light from a point, turning slowly
float shafts(vec2 v, float many, float speed) {
	vec2 way = normalize(v + 0.0001) * many;
	float s = n2(way + vec2(t * speed, 9.0)) * 0.6 + n2(way * 2.7 + vec2(5.0, -t * speed * 1.4)) * 0.4;
	return pow(s, 2.2);
}

// small lights that drift by; `way` is where to, `size` how large they are
float motes(vec2 p, float grid, vec2 way, float size) {
	vec2 q = p * grid - way * t * grid;
	vec2 i = floor(q);
	vec2 at = 0.2 + 0.6 * vec2(h(i), h(i + 9.0));
	float d = length(fract(q) - at);
	return smoothstep(size, 0.0, d) * step(0.55, h(i + 4.0)) * (0.5 + 0.5 * sin(t * 7.0 + h(i) * 40.0));
}

vec3 deep(vec2 p) {
	float up = clamp(0.5 - p.y / tall, 0.0, 1.0);
	vec3 c = mix(low.rgb, mid.rgb, pow(up, 1.6));
	vec2 v = p - vec2(0.12, -tall * 0.62);
	c += lit.rgb * shafts(v, 5.0, 0.5) * 1.5 * exp(-length(v) * 0.75);
	c += lit.rgb * exp(-length(p - sun) * 3.4) * 0.55;
	float w = fbm(p * 3.0 + vec2(t * 0.25, -t * 0.4));
	c *= 0.72 + 0.6 * w;
	c += lit.rgb * (motes(p, 9.0, vec2(0.03, -0.5), 0.09) + motes(p + 3.0, 17.0, vec2(-0.04, -0.35), 0.12) * 0.6);
	return c;
}

vec3 blaze(vec2 p) {
	vec2 v = p - sun;
	float d = length(v), r = 0.31;
	vec2 way = normalize(v + 0.0001);
	vec3 c = mix(mid.rgb, low.rgb, smoothstep(0.2, 1.25, d));
	c += lit.rgb * shafts(v, 6.0, 0.35) * 0.95 * exp(-d * 0.9);
	float tongues = fbm(way * (3.0 + 0.8 * d - t * 0.35) + d * 1.5) + 0.5 * fbm(way * (9.0 - t * 1.1) + d * 4.0);
	c += lit.rgb * pow(clamp(r * 1.22 / max(d, r * 0.8), 0.0, 1.0), 4.5) * (0.5 + 1.3 * tongues);
	float face = smoothstep(r + 0.006, r - 0.006, d);
	float boil = fbm(v * 9.0 + vec2(t * 0.5, -t * 0.3)) + 0.4 * fbm(v * 24.0 - t * 0.6);
	c = mix(c, mix(lit.rgb, vec3(1.0, 0.97, 0.86), clamp(0.35 + boil * 0.75 - d, 0.0, 1.0)) * 1.12, face);
	c += lit.rgb * (motes(p, 10.0, vec2(0.05, -0.8), 0.08) + motes(p + 2.0, 19.0, vec2(-0.06, -1.1), 0.1) * 0.7);
	return c;
}

float bolt(vec2 p, float at, float seed) {
	float x = at + 0.30 * (fbm(vec2(p.y * 2.3, seed)) - 0.5) + 0.05 * (n2(vec2(p.y * 21.0, seed)) - 0.5);
	float d = abs(p.x - x);
	return (0.0035 / (d + 0.0015) * 0.9 + 0.30 * exp(-d * 11.0));
}

vec3 storm(vec2 p) {
	vec2 q = p * vec2(1.6, 2.3);
	float a = fbm(q + vec2(t * 0.35, 0.0));
	float b = fbm(q * 1.7 + a * 1.9 - vec2(t * 0.5, 0.2));
	float body = smoothstep(0.25, 0.85, b);
	vec3 c = mix(low.rgb, mid.rgb, body);
	float beat = floor(t * 9.0);
	float flash = step(0.45, h(vec2(beat, 3.0))) * (1.0 - fract(t * 9.0));
	c += lit.rgb * pow(b, 3.0) * (0.55 + 2.2 * flash);
	c += lit.rgb * bolt(p, (h(vec2(beat, 1.0)) - 0.5) * 0.8, beat) * flash * smoothstep(0.75, -0.2, p.y);
	vec2 rain = vec2(p.x + p.y * 0.18, p.y * 0.055 - t * 0.85);
	c += lit.rgb * 0.22 * smoothstep(0.80, 1.0, n2(rain * vec2(170.0, 90.0)));
	return c;
}

vec3 fire(vec2 p) {
	float up = 0.5 - p.y / tall;
	vec2 q = vec2(p.x * 2.4, p.y * 1.25 + t * 1.25);
	float w = fbm(q * 1.5 + vec2(0.0, t * 0.6));
	float f = fbm(q * 1.9 + vec2(w * 1.6 - 0.8, w * 0.9));
	float f2 = fbm(q * 4.6 + vec2(w * 2.0, t * 1.4));
	float heat = clamp(f * 1.05 + f2 * 0.35 + 0.42 - up * 0.62, 0.0, 1.4);
	vec3 c = mix(low.rgb, mid.rgb, smoothstep(0.42, 0.78, heat));
	c = mix(c, lit.rgb, smoothstep(0.72, 1.0, heat));
	c = mix(c, vec3(1.0, 0.95, 0.78), smoothstep(0.98, 1.28, heat));
	c += lit.rgb * (motes(p, 9.0, vec2(0.12, -1.2), 0.08) + motes(p + 5.0, 18.0, vec2(-0.1, -1.7), 0.1));
	return c;
}

vec3 wood(vec2 p) {
	vec2 v = p - sun;
	float d = length(v);
	vec3 c = mix(mid.rgb, low.rgb, smoothstep(0.0, 1.15, d));
	c += lit.rgb * exp(-d * 3.2) * 0.95;
	c += lit.rgb * shafts(v, 4.5, 0.25) * 1.1 * exp(-d * 1.0);
	c *= 0.75 + 0.5 * fbm(p * 2.2 + vec2(t * 0.16, 0.0));
	c += lit.rgb * (motes(p, 7.0, vec2(0.10, -0.18), 0.085) + motes(p + 1.7, 14.0, vec2(-0.08, -0.25), 0.1) * 0.8);
	return c;
}

vec3 frost(vec2 p) {
	vec2 v = p - sun;
	float d = length(v);
	vec2 q = p * 4.6, i = floor(q), f = fract(q);
	float near = 9.0, next = 9.0, own = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 c = vec2(float(x), float(y));
		float e = length(c + 0.1 + 0.8 * vec2(h(i + c), h(i + c + 17.0)) - f);
		if (e < near) { next = near; near = e; own = h(i + c + 5.0); }
		else if (e < next) next = e;
	}
	float reach = smoothstep(0.0, 0.25, t * 2.4 - d);
	float glance = 0.5 + 0.5 * sin(own * 30.0 + t * 1.6 + p.y * 2.0);
	vec3 c = mix(low.rgb, mid.rgb, 0.25 + 0.55 * own * glance + 0.35 * fbm(p * 5.0));
	c = mix(c, mid.rgb, exp(-d * 1.8) * 0.8);
	c += lit.rgb * (exp(-d * 3.0) * 0.75 + pow(glance, 10.0) * 0.3);
	c += lit.rgb * reach * (0.75 * smoothstep(0.055, 0.0, next - near) + 0.25 * smoothstep(0.2, 0.0, next - near));
	c += vec3(0.9) * (motes(p, 9.0, vec2(-0.12, 0.35), 0.09) + motes(p + 4.0, 19.0, vec2(-0.2, 0.55), 0.11));
	return c;
}

float gear(vec2 v, float r, float teeth, float turn) {
	float a = atan(v.x, v.y) + turn, d = length(v);
	float rim = r + r * 0.085 * smoothstep(-0.35, 0.35, sin(a * teeth));
	float body = smoothstep(0.006, -0.006, d - rim) * smoothstep(-0.006, 0.006, d - r * 0.72);
	float spokes = smoothstep(r * 0.07, r * 0.055, abs(sin(a * 2.5)) * d) * step(d, r * 0.75);
	return max(max(body, spokes), smoothstep(0.006, -0.006, d - r * 0.2));
}

vec3 forge(vec2 p) {
	vec2 v = p - sun;
	float d = length(v);
	vec3 c = mix(mid.rgb, low.rgb, smoothstep(0.0, 1.05, d));
	c += lit.rgb * exp(-d * 2.6) * 0.95;
	c += lit.rgb * shafts(v, 5.0, 0.4) * 0.8 * exp(-d * 1.1);
	c *= 0.8 + 0.4 * fbm(p * 3.0 + vec2(0.0, t * 0.5));
	float far = gear(p - vec2(-0.36, -0.52), 0.40, 18.0, t * 0.8) + gear(p - vec2(0.42, 0.20), 0.36, 16.0, -t * 0.9);
	c = mix(c, c * 0.42 + low.rgb * 0.3, clamp(far, 0.0, 1.0) * 0.8);
	float close = gear(p - vec2(0.52, -0.86), 0.48, 22.0, t * 0.6) + gear(p - vec2(-0.56, 0.62), 0.50, 22.0, -t * 0.6);
	c = mix(c, low.rgb * 0.5, clamp(close, 0.0, 1.0) * 0.92);
	c += lit.rgb * (motes(p, 10.0, vec2(0.25, -0.9), 0.07) + motes(p + 2.0, 20.0, vec2(-0.2, -1.2), 0.09));
	return c;
}

vec3 night(vec2 p) {
	float sea = 0.30;
	vec2 q = p;
	float under = smoothstep(sea - 0.002, sea + 0.002, p.y);
	if (p.y > sea) {
		float down = p.y - sea;
		q.y = sea - down * 1.3;
		q.x += (n2(vec2(p.x * 7.0, down * 60.0 / (0.25 + down) - t * 4.0)) - 0.5) * 0.10 * (0.25 + down * 2.0);
	}
	vec2 v = q - sun;
	float d = length(v), r = 0.33;
	vec3 c = mix(mid.rgb, low.rgb, smoothstep(0.0, 1.2, d));
	c += lit.rgb * 0.5 * exp(-max(0.0, d - r) * 4.5);
	c += vec3(0.8, 0.9, 1.0) * smoothstep(0.93, 1.0, n2(q * 90.0)) * smoothstep(r, r + 0.3, d) * (0.6 + 0.4 * sin(t * 5.0 + q.x * 90.0));
	float face = smoothstep(r + 0.004, r - 0.004, d);
	float spots = fbm(v * 6.0 + 3.0) * 0.55 + fbm(v * 15.0) * 0.25;
	c = mix(c, lit.rgb * (1.12 - spots * 0.75) + 0.12, face);
	c = mix(c, c * 0.62 + mid.rgb * 0.10, under);
	return c;
}

vec3 heaven(vec2 q) {
	if (has_painting) return texture(painted, vec2(q.x, q.y - height) * 0.92 + 0.5).rgb;
	if (sky == 0) return deep(q);
	if (sky == 1) return blaze(q);
	if (sky == 2) return storm(q);
	if (sky == 3) return fire(q);
	if (sky == 4) return wood(q);
	if (sky == 5) return frost(q);
	if (sky == 6) return forge(q);
	return night(q);
}

vec4 form(vec2 q, float blur) {
	vec2 u = clamp(q / vec2(1.0, 1.25) + vec2(0.5, 0.62), vec2(0.004), vec2(0.996));  // it goes on as it ends
	return textureLod(shape, u, blur) * step(0.0, q.y + 0.775);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.0, tall);
	float y = p.y - middle + p.x * slant;  // from the band's middle
	vec2 q = vec2(p.x, p.y - middle) / large * (1.0 - 0.03 * t) + vec2(0.0, height);
	float torn = 0.016 * (n2(vec2(p.x * 11.0, t * 1.5 + 7.0 * step(0.0, y))) - 0.5) + 0.008 * (n2(vec2(p.x * 60.0, 3.0 * step(0.0, y))) - 0.5);
	float off = abs(y) - half_ * open + torn * open;  // below 0 is in the band

	// the battle around it
	vec4 around = vec4(low.rgb * 0.35, dim * open * (0.75 + 0.25 * smoothstep(0.5, 0.0, off)));

	// the picture in it
	vec2 at = q + vec2(0.0, -rise);
	vec4 its = form(at, 0.0);
	vec2 to_light = normalize(sun - at + 0.0001);
	float rim = clamp(its.a - form(at + to_light * 0.012, 2.0).a, 0.0, 1.0);
	vec3 dark = low.rgb * 0.20;
	vec3 shine = mix(lit.rgb, vec3(1.0), 0.35) * (1.0 + 0.25 * sin(t * 9.0));
	float in_band = smoothstep(0.004, -0.004, off);
	float over = 0.0;
	vec3 c = vec3(0.0);
	if (off < 0.01) {
		c = heaven(q * (1.03 - 0.05 * t));
		c = mix(c, dark, its.a) + lit.rgb * rim * 1.25;
		c = mix(c, shine, its.a * its.r * smoothstep(0.25, 0.6, t));
		c = mix(c, low.rgb * 0.5, 0.80 * smoothstep(half_ * 0.05, half_ * 0.75, y));  // words are read on its lower part
		c *= 1.0 - 0.35 * smoothstep(0.30, 0.55, abs(p.x));
	} else if (y < 0.0 && off < out_) {  // the shape reaches out of it
		over = its.a * smoothstep(out_, out_ * 0.6, off) * smoothstep(0.7, 1.0, open);
		c = mix(dark, shine, its.r) + lit.rgb * rim * 1.1;
	}
	float a = max(in_band, over);

	// its edges burn, and a fine line runs beside them
	float glow = exp(-abs(off) * 90.0) + 0.28 * exp(-max(off, 0.0) * 16.0) * (1.0 - in_band);
	float fine = smoothstep(0.0022, 0.0008, abs(off + 0.020)) * 0.55 * smoothstep(0.6, 1.0, open);
	glow *= step(p.x, -0.5 + drawn * 1.02);
	glow *= 1.0 - over;
	vec3 hot = lit.rgb + 0.25;
	vec4 all = vec4(mix(around.rgb, c, a), mix(around.a, 1.0, a));
	all.rgb = mix(all.rgb, lit.rgb, fine * (1.0 - its.a * 0.4));
	float g = clamp(glow, 0.0, 1.0) * step(0.001, drawn);
	all.rgb = mix(all.rgb, hot, g);
	all.a = max(all.a, g);
	COLOR = vec4(all.rgb, all.a * COLOR.a);
}
