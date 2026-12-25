shader_type canvas_item;
// Reflexo que atravessa o logo e pulso dos cristais roxos.

uniform bool animate = true;

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	if (animate) {
		vec2 cell = floor(UV / TEXTURE_PIXEL_SIZE);
		float time = floor(TIME * 20.0) / 20.0;
		float sweep = mod(time, 5.0) * 260.0 - 40.0;
		float offset = cell.x + cell.y * 0.6 - sweep;
		float light = max(base.r, base.g);
		if (light > 0.45 && offset > 0.0 && offset < 13.0) {
			base.rgb = mix(base.rgb, vec3(1.0, 0.98, 0.9), offset > 4.0 && offset < 9.0 ? 0.85 : 0.4);
		}
		if (base.b > 0.95 && base.g < 0.9) {
			base.rgb = mix(base.rgb, vec3(1.0, 0.85, 1.0), 0.35 + 0.35 * sin(time * 2.6));
		}
	}
	COLOR = base;
}
