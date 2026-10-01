uniform sampler2D atlas : filter_linear, repeat_enable;
uniform vec2 tex_div = vec2(1.0, 1.0);
uniform float clamp_uv = 0.0;
uniform float alpha_ref = 0.0;
// Hand-tuned, not in the bin: fade width at both mesh v ends, and an opacity gain.
uniform float edge_fade = 0.0;
uniform float edge_fade_x = 0.0;
uniform float opacity = 1.0;
// Hand-tuned: blend toward head_color at mesh v = 1; head_color.a is the strength.
uniform vec4 head_color = vec4(0.0);
// League textureMult: a second texture on the mesh UVs with its own scroll, multiplied in.
uniform sampler2D mult_tex : filter_linear, repeat_disable, hint_default_white;
uniform float use_mult = 0.0;

varying vec4 particle_tint;
varying vec4 particle_uv_data;

void vertex() {
	particle_tint = COLOR;
	particle_uv_data = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 uv = (UV + particle_uv_data.xy) / max(tex_div, vec2(0.0001));
	if (clamp_uv > 0.5) {
		uv = clamp(uv, vec2(0.001), vec2(0.999));
	}
	vec4 c = texture(atlas, uv);
	if (use_mult > 0.5) {
		c *= texture(mult_tex, UV + particle_uv_data.zw);
	}
	if (alpha_ref > 0.0 && c.a < alpha_ref) {
		discard;
	}
	float edge = 1.0;
	if (edge_fade > 0.0) {
		edge = smoothstep(0.0, edge_fade, UV.y) * smoothstep(0.0, edge_fade, 1.0 - UV.y);
	}
	if (edge_fade_x > 0.0) {
		edge *= smoothstep(0.0, edge_fade_x, UV.x) * smoothstep(0.0, edge_fade_x, 1.0 - UV.x);
	}
	float a = clamp(c.a * opacity, 0.0, 1.0) * edge;
	vec3 col = mix(particle_tint.rgb, head_color.rgb, head_color.a * smoothstep(0.2, 1.0, UV.y));
#ifdef PREMUL
	ALBEDO = c.rgb * a * col;
#else
	ALBEDO = c.rgb * col;
#endif
	ALPHA = a * particle_tint.a;
}
