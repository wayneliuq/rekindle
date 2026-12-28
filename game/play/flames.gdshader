shader_type canvas_item;
// Flames that rise from the outline of a chip or a gem. See flames.gd for what the vertex colour holds.
uniform float pace = 1.0;
varying vec4 its;

float dice(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(dice(i), dice(i + vec2(1.0, 0.0)), f.x), mix(dice(i + vec2(0.0, 1.0)), dice(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() { its = COLOR; }

void fragment() {
	float wide = its.r * 8.0;
	vec2 p = vec2((UV.x - 0.5) * (wide + 0.7), UV.y * 2.15 - 1.4);  // the middle is 0, the thing is 1 high
	float t = TIME * pace;
	vec2 q = abs(p) - vec2(wide * 0.5, 0.5) + 0.2;
	float chip = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.2;
	float gem = (abs(p.x) / 0.43 + abs(p.y) / 0.5 - 1.0) * 0.33;
	float far = mix(chip, gem, step(0.25, its.g));  // how far outside the outline
	float rough = noise(vec2(p.x * 6.0 + its.b * 40.0, p.y * 3.0 + t * 2.6)) * 0.65 + noise(vec2(p.x * 13.0, p.y * 6.0 + t * 4.4)) * 0.35;
	float up = smoothstep(0.55, -0.45, p.y);
	bool low = its.g > 0.25 && its.g < 0.75;
	float reach = 0.05 + up * (0.1 + 0.75 * rough * rough) * (low ? 0.55 : 1.0);
	float heat = clamp(1.0 - far / reach, 0.0, 1.0);
	vec3 fire = mix(vec3(0.85, 0.16, 0.03), vec3(1.0, 0.5, 0.1), smoothstep(0.1, 0.5, heat));
	fire = mix(fire, vec3(1.0, 0.86, 0.42), smoothstep(0.5, 0.95, heat));
	COLOR = vec4(fire, smoothstep(0.0, 0.35, heat) * smoothstep(-0.05, -0.01, far) * its.a);
	if (low) COLOR.a *= smoothstep(-0.98, -0.8, p.y);
	COLOR.rgb *= mix(0.5, 1.0, its.a);
}
