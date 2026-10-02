shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform float opacity = 0.76;

void fragment() {
	float edge = smoothstep(0.0, 0.24, UV.y) * (1.0 - smoothstep(0.76, 1.0, UV.y));
	float pulse = 0.84 + 0.16 * sin(UV.x * 62.0 - TIME * 5.0);
	vec3 cyan = vec3(0.16, 0.78, 1.0);
	ALBEDO = cyan;
	EMISSION = cyan * 2.0 * edge * pulse;
	ALPHA = opacity * edge * pulse;
}
