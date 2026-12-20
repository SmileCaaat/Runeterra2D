shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;

uniform float atlas = 0.0;
uniform float politics = 0.0;
uniform vec3 sky_light = vec3(1.);
uniform vec3 sun_light = vec3(1.);
varying vec3 pigment;
varying vec3 banner;
varying vec3 world;
varying float edge;
varying float road;

float hash(vec2 p) {
	vec3 q = fract(p.xyx*vec3(.1031, .1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}
void vertex(){
	pigment=COLOR.rgb;
	banner=vec3(UV2,UV.x);
	edge=UV.y;
	road=COLOR.a;
	world=VERTEX;
}
void fragment() {
	vec2 p = world.xz;
	float grain = hash(floor(p*23.5))-.5;
	float detail = noise(p*3.)*.57+noise(p*8.44)*.28+noise(p*21.9)*.15-.5;
	float sun = noise(p*.072+vec2(TIME*.017,-TIME*.008))+noise(p*.15+TIME*.027)*.3;
	float track = smoothstep(.405,.73,road+.29*detail);
	float shoulder = smoothstep(.08,.42,road);
	vec3 turf = pigment * vec3(1.052,1.118,1.041);
	float grass = smoothstep(.019,.162,pigment.g-pigment.b)*smoothstep(-.064,.108,pigment.g-pigment.r);
	turf += vec3(.017,.052,-.026)*grass;
	vec3 paint = mix(turf,vec3(.538,.37,.194),shoulder*.41);
	paint = mix(paint,vec3(.893,.768,.49),track*.94);
	paint *= 1.0+detail*.173+grain*.066-.129*smoothstep(.63,1.12,sun);
	float frontier= (1.-smoothstep(.025,.24+atlas*.32,edge))*smoothstep(.06,.92,world.y);
	float dye = mix(politics, .92, atlas*(1.-step(.5,politics)));
	vec3 paper = mix(vec3(.959,.852,.646),banner,.75);
	paint = mix(paint,mix(banner*1.12,paper,atlas*(1.-.8*politics))*(.74+.674*pigment.g),dye*.885);
	paint = mix(paint,vec3(.218,.143,.085),frontier*mix(.26,.81,dye));
	paint += vec3(.22,.178,.114)*dye*(1.-smoothstep(.75,1.0,abs(edge-.5)));
	paint = OUTPUT_IS_SRGB ? paint : pow(max(paint,vec3(0.)),vec3(2.2));
	ALBEDO=paint;
	EMISSION=paint*mix(sky_light*vec3(.44,.53,.613),vec3(.755,.762,.756),atlas);
}
void light() {
	float k = clamp(dot(NORMAL,LIGHT),0.,1.);
	float facet = .4*smoothstep(.11,.26,k)+.36*smoothstep(.39,.52,k)+.24*smoothstep(.7,.8,k);
	k=mix(k,facet,.405);
	DIFFUSE_LIGHT+=mix(sun_light,vec3(1.),atlas)*vec3(.653,.552,.425)*(.05+.95*k)*mix(ATTENUATION,.65,atlas)*mix(1.,.69,atlas);
}
