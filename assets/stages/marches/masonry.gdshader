shader_type spatial;
render_mode cull_disabled,specular_disabled,ambient_light_disabled;
// A shared shader keeps terrain lighting in sync across every miniature.
// Only cloth marked with a UV mask by the model baker takes dye.
instance uniform vec4 flag_color : source_color = vec4(0.);
uniform float atlas = 0.0;
uniform vec3 sky_light=vec3(1.);
uniform vec3 sun_light=vec3(1.);
varying vec3 pigment;
void vertex(){
	pigment=OUTPUT_IS_SRGB ? pow(COLOR.rgb,vec3(.454545)) : COLOR.rgb;
	if (UV.x > 0.5 && flag_color.a > 0.5) {
		float relief = clamp(max(max(pigment.r,pigment.b),pigment.g)*1.27,0.58,1.1);
		pigment = flag_color.rgb * relief;
	}
}
void fragment(){
	vec3 paint=mix(pigment, vec3(.39,.31,.246),atlas*.64);
	ALBEDO=paint;
	EMISSION=paint*(sky_light*vec3(.445,.481,.581));
}
void light(){
	float k=max(dot(NORMAL,LIGHT),0.);
	k=mix(k,.46*smoothstep(.19,.28,k)+.54*smoothstep(.6,.73,k),.7);
	DIFFUSE_LIGHT+=vec3(.72,.59,.445)*sun_light*(.23+.77*k)*ATTENUATION;
}
