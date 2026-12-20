shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;

// Use the same vertex paint in the compatibility and HDR renderers.
uniform float warmth = 1.0;
uniform vec3 traveler = vec3(0.0, -1000.0, 0.0);
uniform float reveal = 0.0;
varying vec3 pigment;
varying vec3 world;
void vertex() {
	pigment = OUTPUT_IS_SRGB ? pow(COLOR.rgb, vec3(0.454545)) : COLOR.rgb;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	// A small dithered window through an occluder when the party is actually
	// behind it. Preserve both the silhouette and all other geometry.
	if (reveal > 0.0) {
		vec4 center = PROJECTION_MATRIX * VIEW_MATRIX * vec4(traveler,1.0);
		vec2 delta = (SCREEN_UV - (center.xy/center.w*vec2(.5,-.5)+.5)) * VIEWPORT_SIZE / VIEWPORT_SIZE.y;
		float threshold = reveal * (1.0 - smoothstep(.086,.144,length(delta)));
		float noise = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.005837))));
		if (noise < threshold) { discard; }
	}
	vec3 grain = fract(floor(world * 51.)*vec3(.1031,.1030,.0973));
	grain += dot(grain, grain.yzx+33.33);
	float flecks = fract((grain.x+grain.y)*grain.z)-.5;
	float cloud = sin(world.x*.32 + TIME*.184) * cos(world.z*.51 + world.x*.14 - TIME*.076);
	vec3 paint = pigment * (1.0+0.031*flecks-0.119*smoothstep(0.18,0.87,cloud));
	ALBEDO = paint;
	EMISSION = paint * vec3(.385,.472,.578);
}
void light() {
	float diffuse = max(0.,dot(NORMAL,LIGHT));
	DIFFUSE_LIGHT += vec3(.571,.485,.367) * (.31+.69*diffuse) * ATTENUATION * (.94+.06*warmth);
}
