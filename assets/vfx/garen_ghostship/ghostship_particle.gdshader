shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 particle_color : source_color = vec4(0.12, 0.74, 1.0, 0.42);
uniform float glow = 1.4;
uniform float softness = 1.6;
uniform int shape_mode = 0; // 0: wake streak, 1: soft sea mist, 2: radial splash spray.

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float alpha_shape = 0.0;
	if (shape_mode == 0) {
		float along = 1.0 - abs(p.y);
		float sway = sin(p.y * 9.0 + TIME * 2.4) * 0.11;
		float width = 0.045 + 0.30 * pow(max(along, 0.0), 0.68);
		float body = 1.0 - smoothstep(width, width + 0.16, abs(p.x - sway));
		float fade = smoothstep(-1.0, -0.72, p.y) * (1.0 - smoothstep(0.62, 1.0, p.y));
		float broken_foam = 0.72 + 0.28 * sin(p.y * 28.0 + sin(p.y * 8.0 + TIME));
		alpha_shape = body * fade * broken_foam;
	} else if (shape_mode == 1) {
		float radius = length(p);
		float cloudy = 0.72 + 0.16 * sin(p.x * 8.0 + TIME * 0.8) * sin(p.y * 7.0 - TIME * 0.55);
		alpha_shape = (1.0 - smoothstep(0.18, 1.0, radius)) * cloudy;
	} else {
		float radius = length(p);
		float angle = atan(p.y, p.x);
		float spokes = pow(max(sin(angle * 7.0 + cos(angle * 3.0) * 0.72 + TIME * 0.35), 0.0), 2.2);
		float splash_front = 1.0 - smoothstep(0.53 + spokes * 0.34, 0.86 + spokes * 0.34, radius);
		float inner_gap = smoothstep(0.19, 0.46, radius);
		float edge_breakup = 0.78 + 0.22 * sin(angle * 19.0 + radius * 24.0);
		alpha_shape = splash_front * inner_gap * edge_breakup;
	}
	float alpha = clamp(alpha_shape, 0.0, 1.0) * particle_color.a;
	ALBEDO = particle_color.rgb;
	EMISSION = particle_color.rgb * glow * alpha_shape;
	ALPHA = alpha;
}
