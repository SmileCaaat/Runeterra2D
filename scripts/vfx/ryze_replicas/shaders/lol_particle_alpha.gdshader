shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler2D atlas : filter_linear, repeat_disable;
uniform vec2 tex_div = vec2(1.0, 1.0);
uniform float orient_mode = 0.0;
uniform float uv_swap = 0.0;
uniform float uv_flip_v = 0.0;
uniform float alpha_ref = 0.0;
uniform float alpha_from_luminance = 0.0;
uniform float radial_softness = 0.0;
uniform float radial_color_strength = 0.0;
uniform vec3 radial_inner_color = vec3(1.0);
uniform vec3 radial_outer_color = vec3(1.0);

varying vec4 tint;
varying float frame_id;
varying float uv_scale;

void vertex() {
	tint = COLOR;
	frame_id = INSTANCE_CUSTOM.x;
	uv_scale = INSTANCE_CUSTOM.w;
	vec2 size = INSTANCE_CUSTOM.yz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 right;
	vec3 up;
	vec3 along = normalize(MODEL_MATRIX[1].xyz);
	if (orient_mode < 0.5) {
		right = normalize(INV_VIEW_MATRIX[0].xyz);
		up = normalize(INV_VIEW_MATRIX[1].xyz);
	} else if (orient_mode < 1.5) {
		up = along;
		right = cross(up, CAMERA_POSITION_WORLD - origin);
		if (length(right) < 0.001) {
			right = cross(up, vec3(0.0, 1.0, 0.0));
		}
		right = normalize(right);
	} else {
		up = along;
		right = cross(vec3(0.0, 1.0, 0.0), along);
		if (length(right) < 0.001) {
			right = vec3(1.0, 0.0, 0.0);
		}
		right = normalize(right);
	}
	vec3 world = origin + right * VERTEX.x * size.x + up * VERTEX.y * size.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	vec2 div = max(tex_div, vec2(1.0));
	float cols = div.x;
	float rows = div.y;
	float f = floor(frame_id + 0.5);
	float col = mod(f, cols);
	float row = floor(f / cols);
	vec2 uv_in = UV;
	if (uv_scale > 0.001) {
		uv_in.y *= uv_scale;
	}
	if (uv_swap > 0.5) {
		uv_in = vec2(UV.y, 1.0 - UV.x);
	}
	if (uv_flip_v > 0.5) {
		uv_in.y = 1.0 - uv_in.y;
	}
	vec2 uv = (vec2(col, row) + uv_in) / div;
	vec4 c = texture(atlas, uv);
	if (alpha_ref > 0.0 && c.a < alpha_ref) {
		discard;
	}
	float radius = length((UV - vec2(0.5)) * 2.0);
	float edge_soft = 1.0 - smoothstep(0.68, 1.0, radius);
	vec3 radial_tint = mix(radial_inner_color, radial_outer_color, smoothstep(0.05, 0.95, radius));
	ALBEDO = c.rgb * tint.rgb * mix(vec3(1.0), radial_tint, radial_color_strength);
	float luminance = dot(c.rgb, vec3(0.2126, 0.7152, 0.0722));
	float source_alpha = c.a * mix(1.0, luminance, alpha_from_luminance);
	ALPHA = source_alpha * tint.a * mix(1.0, edge_soft, radial_softness);
}
