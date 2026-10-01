shader_type spatial;

// LoL-style additive VFX billboard: black = invisible via luminance.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float intensity = 1.6;
uniform bool use_vertex_color = false;
uniform bool billboard = true;

void vertex() {
	if (billboard) {
		vec3 world_pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		vec3 cam_y = normalize((INV_VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		vec3 cam_z = normalize(world_pos - INV_VIEW_MATRIX[3].xyz);
		vec3 cam_x = normalize(cross(cam_y, cam_z));
		cam_y = normalize(cross(cam_z, cam_x));
		float sx = length(MODEL_MATRIX[0].xyz);
		float sy = length(MODEL_MATRIX[1].xyz);
		mat4 bb = mat4(
			vec4(cam_x * sx, 0.0),
			vec4(cam_y * sy, 0.0),
			vec4(cam_z * sx, 0.0),
			vec4(world_pos, 1.0)
		);
		MODELVIEW_MATRIX = VIEW_MATRIX * bb;
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	float mask = max(c.r, max(c.g, c.b));
	vec3 rgb = c.rgb * tint.rgb * intensity;
	float a = mask * tint.a;
	if (use_vertex_color) {
		rgb *= COLOR.rgb;
		a *= COLOR.a;
	}
	ALBEDO = rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}
