shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap;
uniform vec4 ghost_color : source_color = vec4(0.16, 0.66, 0.92, 1.0);
uniform float base_alpha = 0.20;
uniform float edge_alpha = 0.58;
uniform float emission_strength = 1.9;
uniform float noise_strength = 0.28;
uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;
uniform float forward_sign = 1.0;
uniform float tail_fade_strength : hint_range(0.0, 1.0) = 0.42;

uniform float ground_height = 0.0;
varying float world_height;
varying float along_hull;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float flowing_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(cell);
	float b = hash21(cell + vec2(1.0, 0.0));
	float c = hash21(cell + vec2(0.0, 1.0));
	float d = hash21(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	vec3 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_height = world_position.y;
	along_hull = (world_position.x - MODEL_MATRIX[3].x) * forward_sign;
}

void fragment() {
	vec2 flow_uv = UV * vec2(7.0, 5.0) + vec2((TIME * 0.8) * 0.12, -(TIME * 0.8) * 0.19);
	float noise_a = flowing_noise(flow_uv * 5.0);
	float noise_b = flowing_noise(flow_uv * 2.1 + vec2(-(TIME * 0.8) * 0.08, (TIME * 0.8) * 0.05));
	float noise = mix(noise_a, noise_b, 0.48);
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.6);
	float height_fade = smoothstep(-0.06, 0.08, world_height - ground_height);
	float dissolve_noise = flowing_noise(UV * 20.0 + vec2((TIME * 0.8) * 0.04, -(TIME * 0.8) * 0.08));
	float dissolve_mask = smoothstep(dissolve_amount - 0.11, dissolve_amount + 0.11, dissolve_noise);
	float stern_fade = mix(1.0, smoothstep(-0.62, -0.20, along_hull), tail_fade_strength);
	vec3 painted = texture(albedo_texture, UV).rgb;
	vec3 body = ghost_color.rgb * (0.20 + painted * 0.42);
	float alpha_noise = mix(1.0 - noise_strength, 1.0, noise);
	ALBEDO = body;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	ROUGHNESS = 0.84;
	METALLIC = 0.0;
	EMISSION = ghost_color.rgb * (fresnel * emission_strength + noise * 0.12);
	ALPHA = clamp((base_alpha + fresnel * edge_alpha) * alpha_noise * height_fade * stern_fade * dissolve_mask, 0.0, 0.86);
}

