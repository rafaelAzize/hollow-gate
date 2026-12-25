shader_type canvas_item;
// Círculo em pixels que fecha no portal e abre na partida.

uniform vec2 center = vec2(256.0, 144.0);
uniform float radius = 600.0;
const vec2 SCREEN = vec2(512.0, 288.0);

void fragment() {
	vec2 cell = floor(UV * SCREEN);
	float edge = length(cell - center) - radius;
	vec3 color = vec3(0.039, 0.035, 0.075);
	if (edge < 5.0) color = vec3(0.984, 0.863, 1.0);
	else if (edge < 12.0) color = vec3(0.729, 0.310, 1.0);
	else if (edge < 24.0) color = vec3(0.361, 0.176, 0.690);
	else if (edge < 40.0 && mod(cell.x + cell.y, 2.0) < 0.5) color = vec3(0.235, 0.125, 0.431);
	COLOR = vec4(color, edge >= 0.0 ? 1.0 : 0.0);
}
