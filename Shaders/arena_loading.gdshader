shader_type canvas_item;
render_mode unshaded;

uniform bool reduced_motion = false;

float noise(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	float t = reduced_motion ? 0.0 : TIME;
	vec2 pixel = floor(FRAGCOORD.xy);
	float grain = noise(floor(pixel * 0.5) + floor(t * 12.0) * vec2(17.0, 31.0));
	float line = mod(pixel.y, 3.0) < 1.0 ? 0.58 : 1.0;
	float sweep = max(0.0, 1.0 - abs(fract(UV.y - t * 0.12) - 0.5) * 12.0);
	vec2 edge = UV * (1.0 - UV);
	float vignette = 0.35 + 0.65 * sqrt(16.0 * edge.x * edge.y);
	float phosphor = (0.035 + 0.16 * grain * grain + 0.045 * sweep) * line * vignette;
	COLOR = vec4(vec3(1.0, 0.82, 0.57) * phosphor, COLOR.a);
}
