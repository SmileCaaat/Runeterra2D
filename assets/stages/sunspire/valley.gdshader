shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;

// Blender bakes the palette and ambient occlusion into linear vertex colours.
// Convert to display space only on the Compatibility renderer.
uniform bool meadow = false;
varying vec3 pigment;
varying vec3 world_pos;
void vertex() {
	pigment = OUTPUT_IS_SRGB ? pow(COLOR.rgb, vec3(0.454545)) : COLOR.rgb;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (meadow) {
		float weight = smoothstep(0.04, 0.26, VERTEX.y);
		VERTEX.x += 0.066 * weight * sin(TIME*2.8 + world_pos.x*1.6 + world_pos.z);
	}
}

void fragment() {
	vec3 paint = pigment;
	if (meadow) { paint *= vec3(0.76, 0.91, 0.87); }
	float dappling = sin(dot(world_pos, vec3(3.2,6.3,2.3))) *
			sin(dot(world_pos, vec3(8.5,-4.6,7.5)));
	paint *= 1.0 + 0.033 * dappling;
	ALBEDO = paint;
	EMISSION = paint * vec3(0.36,0.45,0.53);
}

void light() {
	float diffuse = max(0.0, dot(NORMAL, LIGHT));
	DIFFUSE_LIGHT += vec3(0.51,0.42,0.33) * (0.25 + 0.75*diffuse) * ATTENUATION;
}
