shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

uniform float strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	ALBEDO = vec3(0.9, 0.96, 1.0);
	ALPHA = strength;
}
