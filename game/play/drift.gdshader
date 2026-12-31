shader_type canvas_item;
// Bars over those who walk go on with them until they are drawn again: ground.gdshader does the same for the walkers.

uniform float since = 0.0;
uniform float k = 1.0;  // screen pixels per art unit

void vertex() {
	vec3 more = floor(COLOR.rgb / 8.0);
	COLOR.rgb -= more * 8.0;
	if (more.b > 0.0) VERTEX += (more.bg - 512.0) * 0.5 * since * k;
}
