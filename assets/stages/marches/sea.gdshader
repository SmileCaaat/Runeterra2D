shader_type spatial;
render_mode unshaded,cull_disabled;
uniform float atlas=0.0;
uniform vec3 sky_light=vec3(1.);
varying vec2 p;
varying float depth;
void vertex() {
	p=VERTEX.xz;
	depth=MODEL_MATRIX[3].y>.032 ? -VERTEX.y : 6.0;
	VERTEX.y=0.;
}
float sea(vec2 uv,float t) {
	return sin(uv.y+uv.x*.27+cos(uv.y*.54+uv.x*.31+t))*cos(uv.x*.56-uv.y*.67+t);
}
void fragment(){
	float time=TIME*.65;
	float large=sea(p*.053,0.)*.58+sea(p*.107,0.)*.42;
	float w=sea(p*vec2(.85,3.51),time);
	float s=sea(p*vec2(2.67,14.7)+w*.69,time*1.3);
	float glitter=smoothstep(.821,.99,s)*smoothstep(.33,.9,w)*.34;
	vec3 v = mix(vec3(.037,.261,.409),vec3(.041,.515,.641),.47+.42*large);
	v=mix(vec3(.29,.753,.702),v,smoothstep(-.72,2.88,depth));
	v+=vec3(.021*w+.024*s+glitter);
	v+=vec3(.24,.246,.178)*(1.-smoothstep(.01,.26,abs(depth+w*.11+.22)));
	vec3 chart=mix(vec3(.095,.281,.395),vec3(.242,.527,.582),.51+large*.46);
	// Two ink washes beyond the beach and fine loxodromes engraved on the sea.
	chart += vec3(.142,.211,.136)*(1.-smoothstep(.1,3.91,depth));
	chart += vec3(.139,.149,.103)*(1.-smoothstep(.05,.42,abs(depth-1.54)));
	vec2 compass = p+vec2(244.,57.);
	float angle = atan(compass.y,compass.x);
	float rays = abs(sin(angle*12.)*length(compass)/12.);
	vec2 line = abs(fract((p+vec2(244.,57.))/53.+.5)-.5)*53.;
	float ink = 1.-smoothstep(.02,.48,min(min(line.x,line.y),rays));
	chart += vec3(.072,.066,.038)*ink;
	chart += (fract(sin(dot(floor(p*1.97),vec2(12.9898,78.233)))*43758.45)-.5)*.025;
	vec3 water=mix(v*sky_light,chart,atlas);
	ALBEDO=OUTPUT_IS_SRGB ? water : pow(water,vec3(2.2));
}
