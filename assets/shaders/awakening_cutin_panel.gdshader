shader_type canvas_item;
render_mode unshaded;

uniform sampler2D portrait_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 theme_color : source_color = vec4(0.09, 0.17, 0.28, 1.0);
uniform vec4 accent_color : source_color = vec4(0.35, 0.9, 1.0, 1.0);
uniform float reveal : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D skill_texture : source_color, filter_linear, repeat_disable;
uniform bool enemy = false;
uniform float slant : hint_range(-1.0, 1.0) = -0.17;
uniform float feather : hint_range(0.001, 0.2) = 0.015;
uniform float mirror_mask : hint_range(0.0, 1.0) = 0.0;
uniform float portrait_scale : hint_range(0.25, 3.0) = 1.0;
uniform vec2 portrait_offset = vec2(0.0);
uniform float image_aspect = 0.55;
uniform float panel_aspect = 0.55;
uniform float shine_progress : hint_range(0.0, 1.0) = 0.0;
uniform float global_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float edge_fade : hint_range(0.0, 0.45) = 0.0;
uniform float gradient_alpha_start : hint_range(0.0, 1.0) = 1.0;
uniform float gradient_alpha_end : hint_range(0.0, 1.0) = 1.0;
uniform int gradient_mode = 0; // 0 none, 1 left->right, 2 top->bottom, 3 along slant
uniform int filter_mode = 1; // 0 none, 1 cinematic, 2 cold, 3 warm, 4 ink, 5 chromatic
uniform float filter_strength : hint_range(0.0, 1.0) = 0.12;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.32;
uniform float saturation : hint_range(0.0, 2.0) = 1.05;
uniform float contrast : hint_range(0.2, 2.0) = 1.01;
uniform float brightness : hint_range(-0.5, 0.5) = 0.01;
uniform float theme_mix : hint_range(0.0, 1.0) = 0.045;
uniform float stripe_amount : hint_range(0.0, 0.25) = 0.0;
uniform float edge_glow_amount : hint_range(0.0, 2.0) = 0.6;

vec3 apply_saturation(vec3 color, float amount) {
	float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
	return mix(vec3(luma), color, amount);
}

vec3 apply_contrast(vec3 color, float amount) {
	return (color - 0.5) * amount + 0.5;
}

vec3 apply_filter(vec3 color, vec2 uv, float strength) {
	vec3 out_color = color;
	if (filter_mode == 1) {
		vec3 cinema = apply_contrast(apply_saturation(color, 0.85), 1.18);
		cinema.r *= 1.02;
		cinema.b *= 1.06;
		out_color = cinema;
	} else if (filter_mode == 2) {
		out_color = color * vec3(0.86, 0.96, 1.18);
		out_color = apply_saturation(out_color, 1.15);
	} else if (filter_mode == 3) {
		out_color = color * vec3(1.18, 1.02, 0.86);
		out_color = apply_saturation(out_color, 1.12);
	} else if (filter_mode == 4) {
		vec3 ink = apply_saturation(color, 0.35);
		ink = apply_contrast(ink, 1.55);
		float bands = floor(ink.r * 5.0) / 5.0;
		out_color = mix(ink, vec3(bands), 0.35);
	} else if (filter_mode == 5) {
		float shift = 0.0045 * strength;
		float r = texture(portrait_texture, uv + vec2(shift, 0.0)).r;
		float g = texture(portrait_texture, uv).g;
		float b = texture(portrait_texture, uv - vec2(shift, 0.0)).b;
		out_color = vec3(r, g, b);
	}
	return mix(color, out_color, clamp(strength, 0.0, 1.0));
}

// Distances are measured in panel heights so metal rules and the icon
// stay the same weight on every side, including a two-row composition.
float band(float d, float width, float aa) {
	return 1.0 - smoothstep(width - aa, width + aa, abs(d));
}

void fragment() {
	vec2 uv = UV;
	float axis = mix(uv.x, 1.0 - uv.x, mirror_mask);
	float d = axis + slant * (uv.y - 0.5);
	float aa = max(fwidth(uv.y) * 0.68, 0.0005);
	float wipe = mix(-0.20, 1.20, reveal) - d;
	float mask = smoothstep(-feather, feather, wipe);
	float x = (axis - 0.5) * panel_aspect;
	float ax = abs(x);
	float y = uv.y;
	// Chamfered crown, leaning flanks, pointed lower edge.
	float flank = panel_aspect * 0.458 - abs(x + 0.033 * (y - 0.5));
	float top = y - 0.037 + 0.116 * x;
	float bottom = 0.979 - y - 0.244 * ax;
	float frame = min(min(flank, min(top, bottom)), min(flank + top - 0.060, flank + bottom - 0.033) * 0.7071);
	float silhouette = smoothstep(-aa, aa, frame);
	float backing = smoothstep(-aa, aa, frame + 0.006);
	float shadow = smoothstep(-0.021, 0.0, frame) * 0.55;

	// Cover crop in source space. The portrait stays unmirrored.
	vec2 sample_uv = uv - 0.5;
	sample_uv *= min(vec2(panel_aspect/image_aspect, image_aspect/panel_aspect), vec2(1.0));
	sample_uv /= max(0.001, portrait_scale * (1.0 + (1.0 - shine_progress) * 0.045));
	sample_uv += vec2(0.5) + portrait_offset;
	vec4 art = texture(portrait_texture, sample_uv);
	vec3 ink = vec3(0.026, 0.045, 0.086);
	vec3 team = enemy ? vec3(1.0, 0.29, 0.21) : accent_color.rgb;
	vec3 gold = mix(vec3(0.70, 0.44, 0.18), vec3(1.0, 0.92, 0.65),
			0.5 + 0.5 * cos(14.0 * (x + y * 0.72)));
	vec3 color = mix(art.rgb, art.rgb * theme_color.rgb * 1.25, theme_mix);
	color = apply_contrast(apply_saturation(color, saturation), contrast) + brightness;
	color = apply_filter(color, sample_uv, filter_strength);
	color = mix(theme_color.rgb * 0.48, color, art.a);
	color *= 1.0 - smoothstep(0.27, 0.68, distance(uv, vec2(0.5, 0.31))) * vignette_strength;
	float sweep = band(d - mix(-0.26, 1.28, shine_progress), 0.012, 0.135);
	color += team * (0.13 * sweep + smoothstep(0.82, 1.0, sin(d * 150.0)) * stripe_amount);
	// Quiet, opaque type bed, with a narrow pool of team light at the base.
	color = mix(color, ink + theme_color.rgb * 0.055, smoothstep(0.43, 0.765, y));
	color += team * max(0.0, 1.0 - length(vec2(x * 3.7, (y - 0.96) * 8.4))) * 0.18;
	color += team * (1.0 - smoothstep(0.01, 0.084, frame)) * 0.28 * edge_glow_amount;
	color = mix(color, ink, band(frame - 0.004, 0.005, aa));
	color = mix(color, gold + sweep * 0.27, band(frame - 0.0025, 0.0025, aa));
	color = mix(color, gold, band(frame - 0.012, 0.001, aa) * 0.73);
	// A bevelled skill seal with tapered wings straddling the art and type.
	float h = y - 0.653;
	float wing = 1.0 - smoothstep(0.182, 0.222, ax);
	float rule = band(h, max(0.0, 0.004 - ax * 0.015), aa) * wing;
	float inlay = band(h - 0.012, 0.001, aa) * (1.0 - smoothstep(0.09, 0.18, ax));
	color = mix(color, gold, max(rule, inlay));
	float jewel = ax + abs(h);
	color = mix(color, ink, 1.0 - smoothstep(0.075 - aa, 0.075 + aa, jewel));
	color = mix(color, gold, band((jewel - 0.068) * 0.7071, 0.003, aa));
	vec2 icon_uv = (uv - vec2(0.5, 0.653)) * vec2(panel_aspect, 1.0) / 0.111 + 0.5;
	vec4 icon = texture(skill_texture, icon_uv);
	color = mix(color, icon.rgb, icon.a * (1.0 - smoothstep(0.054 - aa, 0.054 + aa, jewel)));
	float gem = ax + abs(y - 0.923);
	color = mix(color, gold, band(gem - 0.021, 0.0019, aa));
	color = mix(color, team + 0.21, 1.0 - smoothstep(0.011 - aa, 0.011 + aa, gem));
	color = mix(color, team, band(bottom - 0.021, 0.0021, aa) * (1.0 - smoothstep(0.104, 0.20, ax)));
	color += team * band(wipe, 0.008, 0.034) * edge_glow_amount;
	float t = gradient_mode == 1 ? axis : (gradient_mode == 2 ? y : clamp(d, 0.0, 1.0));
	float gradient = gradient_mode == 0 ? 1.0 : mix(gradient_alpha_start, gradient_alpha_end, t);
	float edge = edge_fade <= 0.0 ? 1.0 : smoothstep(0.0, edge_fade, frame);
	float alpha = max(shadow, backing) * mask * global_alpha * gradient * edge;
	COLOR = vec4(mix(ink * 0.5, color, silhouette), clamp(alpha, 0.0, 1.0));
}
