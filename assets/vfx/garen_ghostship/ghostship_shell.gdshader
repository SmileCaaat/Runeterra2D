shader_type spatial;
render_mode blend_add, depth_draw_never, cull_front, unshaded;

uniform vec4 edge_color : source_color = vec4(0.18, 0.78, 1.0, 1.0);
uniform float edge_strength = 2.6;
uniform float edge_opacity = 0.68;
uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;
uniform float forward_sign = 1.0;
uniform float ground_height = 0.0;
varying float world_height;
varying float along_hull;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void vertex() {
	vec3 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_height = world_position.y;
along_hull = (world_position.x - MODEL_MATRIX[3].x) * forward_sign;
}

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.1);
	float dissolve_noise = hash21(floor(UV * 36.0 + vec2((TIME * 0.8) * 0.8, -(TIME * 0.8) * 0.4)));
	float dissolve_mask = smoothstep(dissolve_amount - 0.15, dissolve_amount + 0.15, dissolve_noise);
	float stern_fade = smoothstep(-0.62, -0.18, along_hull);
	float shimmer = 0.82 + 0.18 * sin((TIME * 0.8) * 3.7 + UV.y * 17.0);
	ALBEDO = edge_color.rgb;
	EMISSION = edge_color.rgb * fresnel * edge_strength * shimmer;
	ALPHA = smoothstep(-0.06, 0.08, world_height - ground_height) * fresnel * edge_opacity * dissolve_mask * mix(1.0, stern_fade, 0.36);
}

