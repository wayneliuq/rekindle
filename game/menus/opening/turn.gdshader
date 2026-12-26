shader_type canvas_item;
render_mode unshaded;
// A card that turns in space: the quad is larger than the card, and each point of it looks up where it hits the turned card.

uniform sampler2D front : filter_linear;
uniform sampler2D back : source_color, filter_linear_mipmap;
uniform sampler2D plate : filter_linear_mipmap;  // the frame, for the outline of the front: foil paints over the corners it leaves free
uniform vec4 window = vec4(0.113, 0.083, 0.774, 0.508);
uniform float yaw = 0.0;  // 0 = the front, PI = the back
uniform float pitch = 0.0;
uniform vec2 card = vec2(1.0);  // the card's size as a share of the quad
uniform float high = 1.37;  // height / width of the card
uniform float heat = 0.0;  // light on the back just before it turns
uniform vec3 light = vec3(1.0, 0.77, 0.36);

void fragment() {
	vec2 s = (UV - 0.5) / card * vec2(1.0, high);  // in card widths from the middle
	const float FAR = 2.4;
	// the ray from the eye (0, 0, -FAR) through s meets the plane spanned by the card's two sides
	vec3 u = vec3(cos(yaw), 0.0, sin(yaw));
	vec3 v = vec3(sin(yaw) * sin(pitch), cos(pitch), -cos(yaw) * sin(pitch));
	vec3 n = cross(u, v), ray = vec3(s, FAR);
	float k = FAR * n.z / dot(ray, n);
	vec3 hit = ray * k - vec3(0.0, 0.0, FAR);
	vec2 p = vec2(dot(hit, u), dot(hit, v)) / vec2(1.0, high) + 0.5;
	float facing = cos(yaw) * cos(pitch);
	vec4 c;
	if (facing > 0.0) {
		vec2 w = abs((p - window.xy) / window.zw - 0.5);
		c = vec4(texture(front, p).rgb, max(texture(plate, p).a, float(max(w.x, w.y) < 0.5)));
	}
	else c = texture(back, vec2(1.0 - p.x, p.y));
	vec2 rim = smoothstep(vec2(0.0), vec2(0.004), p) * smoothstep(vec2(0.0), vec2(0.004), 1.0 - p);
	c.a *= rim.x * rim.y * step(0.0, k);
	float glare = exp(-pow((p.x + p.y * 0.35 - 0.67 - sin(yaw) * 2.0) * 3.2, 2.0)) * abs(sin(yaw));
	c.rgb *= 0.55 + 0.45 * abs(facing);
	c.rgb += vec3(1.0, 0.95, 0.85) * glare * 0.55;
	if (facing < 0.0) {
		vec2 e = abs(p - 0.5) * 2.0;
		c.rgb += light * heat * (0.20 + 0.9 * pow(max(e.x, e.y), 10.0) + 1.3 * smoothstep(0.42, 0.85, dot(c.rgb, vec3(0.5))));
	}
	COLOR = c * COLOR;
}
