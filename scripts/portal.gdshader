shader_type canvas_item;
// Redemoinho do portal em pixels inteiros, com paleta fixa.

const vec2 SIZE = vec2(64.0);
const vec2 CENTER = vec2(31.5, 41.0);
uniform bool animate = true;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 cell = floor(UV * SIZE);
	vec2 rel = (cell - CENTER) * vec2(1.0, 0.92);
	float radius = length(rel);
	float time = animate ? floor(TIME * 12.0) / 12.0 : 0.0;
	// Gira o espaço em espiral para o ruído acompanhar os braços.
	float turn = time * 0.9 - log(radius + 2.0) * 2.1;
	vec2 spun = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * rel;
	float angle = atan(spun.y, spun.x);
	float arms = 0.5 + 0.5 * cos(angle * 2.0);
	float value = pow(arms, 2.2) * 0.62 + noise(spun * 0.22 + 9.0) * 0.36;
	value *= smoothstep(1.0, 9.0, radius) * 0.55 + 0.45;
	value *= 1.0 - 0.45 * smoothstep(24.0, 40.0, radius) * step(cell.y, CENTER.y);
	value += smoothstep(34.0, 62.0, cell.y) * 0.42 - 0.08;

	vec3 color = vec3(0.145, 0.082, 0.306);
	if (value > 0.20) color = vec3(0.235, 0.125, 0.431);
	if (value > 0.36) color = vec3(0.361, 0.176, 0.690);
	if (value > 0.52) color = vec3(0.541, 0.220, 0.910);
	if (value > 0.66) color = vec3(0.729, 0.310, 1.0);
	if (value > 0.86) color = vec3(0.925, 0.561, 1.0);
	if (value > 1.02) color = vec3(0.984, 0.863, 1.0);

	// Centelhas sugadas para o centro.
	float spark = hash(floor(vec2(atan(rel.y, rel.x) * 5.0 + time * 0.8, radius * 0.5 + time * 3.0)));
	if (spark > 0.985 && radius > 5.0) color = vec3(0.925, 0.561, 1.0);

	COLOR = vec4(color, texture(TEXTURE, UV).a);
}
