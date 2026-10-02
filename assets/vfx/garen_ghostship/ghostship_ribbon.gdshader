shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 ribbon_color : source_color = vec4(0.12, 0.66, 1.0, 0.48);
uniform float glow = 1.15;
uniform float opacity = 1.0;

void fragment() {
	float side_fade = smoothstep(0.0, 0.24, UV.x) * (1.0 - smoothstep(0.76, 1.0, UV.x));
	float flowing_bands = 0.74 + 0.26 * sin(UV.y * 28.0 - TIME * 7.0 + sin(UV.y * 8.0));
	float breakup = 0.84 + 0.16 * sin(UV.y * 53.0 + TIME * 2.0);
	float alpha = side_fade * flowing_bands * breakup * COLOR.a * ribbon_color.a * opacity;
	ALBEDO = ribbon_color.rgb;
	EMISSION = ribbon_color.rgb * glow * alpha;
	ALPHA = alpha;
}
