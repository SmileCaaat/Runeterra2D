shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler2D atlas : filter_linear, repeat_enable;
uniform vec2 tex_div = vec2(1.0, 1.0);
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D mult_tex : filter_linear, repeat_disable, hint_default_white;
uniform float warp_strength = 0.012;
uniform float warp_glow = 0.28;
uniform float use_mult = 0.0;
uniform float edge_fade_start = 0.0;
uniform float edge_fade_end = 0.0;
uniform float edge_fade_width = 0.0;
uniform float opacity = 1.0;
uniform float use_gradient = 0.0;
uniform vec3 gradient_start = vec3(1.0);
uniform vec3 gradient_end = vec3(1.0);

varying vec4 particle_tint;
varying vec4 particle_uv_data;

void vertex() {
	particle_tint = COLOR;
	particle_uv_data = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 uv = (UV + particle_uv_data.xy) / max(tex_div, vec2(0.0001));
	vec4 body = texture(atlas, uv);
	vec4 flow_mask = body;
	if (use_mult > 0.5) {
		flow_mask *= texture(mult_tex, UV + particle_uv_data.zw);
	}
	float mask = clamp(max(max(flow_mask.r, flow_mask.g), flow_mask.b), 0.0, 1.0);
	vec2 radial = UV * 2.0 - 1.0;
	vec2 swirl = vec2(-radial.y, radial.x) * (0.5 + 0.5 * length(radial));
	vec2 warped_uv = clamp(SCREEN_UV + swirl * warp_strength * mask, vec2(0.001), vec2(0.999));
	vec3 underlay = texture(screen_texture, warped_uv).rgb;
	vec3 gradient = mix(gradient_start, gradient_end, smoothstep(0.15, 0.9, UV.y));
	vec3 glow = body.rgb * particle_tint.rgb * mix(vec3(1.0), gradient, use_gradient);
	ALBEDO = mix(underlay, glow, warp_glow);
	float edge = 1.0;
	if (edge_fade_width > 0.0) {
		edge = smoothstep(edge_fade_start, edge_fade_start + edge_fade_width, UV.y)
			* (1.0 - smoothstep(edge_fade_end - edge_fade_width, edge_fade_end, UV.y));
	}
	ALPHA = body.a * particle_tint.a * opacity * edge * 0.62;
}
