shader_type spatial;
render_mode cull_disabled,specular_disabled,ambient_light_disabled;
uniform float atlas=0.0;
uniform vec3 sky_light=vec3(1.);
uniform vec3 sun_light=vec3(1.);
varying vec3 ink;
void vertex(){
	ink=COLOR.rgb;
	VERTEX.y *= 1.0-.75*atlas;
}
void fragment() {
	vec3 leafy = ink*vec3(1.10,1.16,1.087)+vec3(.013,.052,.013);
	vec3 paint=mix(leafy,vec3(.384,.528,.274),atlas);
	paint=OUTPUT_IS_SRGB ? paint : pow(paint,vec3(2.2));
	ALBEDO=paint;
	EMISSION=paint*mix(sky_light*vec3(.473,.526,.587),vec3(.68),atlas);
}
void light(){
	float k=abs(dot(NORMAL,LIGHT));
	k=mix(k,.38*smoothstep(.10,.20,k)+.62*smoothstep(.52,.6,k),.615);
	DIFFUSE_LIGHT+=sun_light*vec3(.74,.64,.472)*(.18+.82*k)*ATTENUATION;
}
