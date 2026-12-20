shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec2 p;

void vertex(){
	p = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
float waves(vec2 v) {
	return sin(v.y*2.+v.x*.88 + sin(v.y*1.44 - TIME*1.27) + sin(v.x*1.32-TIME*.81)*1.3 + TIME*.64)
		* cos(v.x*.7+v.y*1.81+TIME*.71);
}
void fragment(){
	float sw = waves(p * vec2(1., 1.64));
	float short_wave = waves(p * vec2(3.64,7.95)+sw*.8);
	float glitter = smoothstep(.934,.993,short_wave) * smoothstep(.01,.89,sw);
	vec3 tint = mix(vec3(.086,.42,.572),vec3(.147,.704,.732),.5+.37*cos(p.y*.68 + p.x*.53)+.125*sw);
	tint += .031*short_wave + .065*sw*sw + glitter*vec3(.64,.59,.42);
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(tint,vec3(2.2));
}
