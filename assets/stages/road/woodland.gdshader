shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;

uniform vec3 leaves : source_color = vec3(.31,.56,.32);
uniform vec3 clay : source_color = vec3(.52,.47,.39);
uniform vec3 haze : source_color = vec3(.58,.79,.81);
uniform bool flowers = false;
varying vec3 paint;
varying vec3 local;

void vertex() {
	vec3 pigment=OUTPUT_IS_SRGB ? pow(COLOR.rgb,vec3(.454545)) : COLOR.rgb;
	local=VERTEX;
	if (flowers) {
		VERTEX.x+=sin(TIME*2.23+VERTEX.z*2.5+VERTEX.x)*.064*smoothstep(.02,.24,VERTEX.y);
	}
	float green=smoothstep(.0,.08,pigment.g-max(pigment.b,pigment.r*.86));
	float light=dot(pigment,vec3(.2,.6,.2));
	vec3 substrate=mix(pigment,clay*(.36+1.5*light),.43);
	paint=mix(substrate,leaves*(.16+1.79*light),green*.87);
	if (flowers) {
		paint=mix(paint,pigment,smoothstep(.60,.86,max(pigment.r,pigment.b)));
	}
	paint=mix(paint,haze,.4*smoothstep(18.,50.,-VERTEX.z));
}

void fragment() {
	vec3 fleck=paint*(1.+.046*sin(dot(local,vec3(3.4,8.,4.2)))*sin(dot(local,vec3(5.,2.83,8.64))));
	ALBEDO=fleck;
	EMISSION=fleck*vec3(.34,.41,.49);
}

void light(){
	float direct=clamp(dot(NORMAL,LIGHT),0.,1.);
	DIFFUSE_LIGHT+=vec3(.55,.47,.36)*(.26+.74*direct)*ATTENUATION;
}
