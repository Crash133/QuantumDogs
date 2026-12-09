shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;

uniform sampler2D glyph_mask : filter_linear, repeat_disable;
uniform vec4 tint_color : source_color = vec4(1.0);
uniform float fill_opacity : hint_range(0.0, 1.0) = 0.8;

void fragment() {
	float glyph = texture(glyph_mask, UV).a;
	// A uniform colored tint, with the scene visible through every filled stroke.
	ALBEDO = tint_color.rgb;
	ALPHA = glyph * fill_opacity;
}
