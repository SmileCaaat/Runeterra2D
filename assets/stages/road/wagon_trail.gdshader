shader_type spatial;
render_mode specular_disabled;

// Only the top of the shared collision deck receives the trail paint.
// Region palettes and shallow water change colour only, never walkability.
uniform vec3 soil : source_color = vec3(0.60,0.48,0.32);
uniform vec3 turf : source_color = vec3(0.22,0.47,0.28);
uniform vec3 rock : source_color = vec3(0.56,0.59,0.52);
uniform bool shallow = false;
uniform bool show_grid = false;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

float scatter(vec2 p) {
	vec3 u=fract(p.xyx*vec3(0.1031,0.1030,0.0973));
	u+=dot(u,u.yzx+33.33);
	return fract((u.x+u.y)*u.z);
}

float wash(vec2 p) {
	vec2 i=floor(p);
	vec2 v=smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(scatter(i),scatter(i+vec2(1,0)),v.x),
			mix(scatter(i+vec2(0,1)),scatter(i+vec2(1,1)),v.x),v.y);
}

void fragment() {
	vec2 p=local.xz;
	float noise=wash(p*1.56)+.48*wash(p*3.4)+.22*wash(p*9.5);
	float dapple=wash(p*.41+vec2(23.1,5.4))+.34*noise;
	float grain=scatter(floor(p*vec2(11.,26.)));
	float road=p.y+1.18*sin(p.x*.36)+.36*sin(p.x*.84);
	float bend=abs(road);
	float green=smoothstep(2.9,5.25,bend+.68*sin(.5*p.x)+2.4*(noise-.72));
	float path=abs(bend-1.08+.12*wash(p*.75));
	float rut=(1.-smoothstep(.02,.21,path))*smoothstep(.10,.64,noise);
	vec3 mud=soil*(.74+.31*noise+.05*grain-.21*rut);
	mud+=vec3(.043,.024,.014)*(1.-smoothstep(.01,.067,abs(path-.21)));
	vec3 meadow=turf*(.55+.32*noise+.07*grain)+smoothstep(.96,1.32,noise)*vec3(.048,.052,.014);
	vec3 paint=mix(mud,meadow,green);
	// Small rubble, irregular seams and flecks of exposed bedrock.
	vec2 j=p*vec2(1.17,1.66)+vec2(.08*noise);
	j.x+=floor(j.y)*.5;
	vec2 key=floor(j);
	vec2 uv=fract(j)-.5;
	float seed=scatter(key);
	vec2 shape=abs(uv+vec2(scatter(key+3.8),scatter(key-2.2))*.11-.055);
	float dist=max(max(shape.x,shape.y),dot(shape,vec2(.66,.77)));
	float island=mix(.033,.42,pow(seed,2.5));
	float slab=1.-smoothstep(island-.025,island+.014,dist);
	float border=1.-smoothstep(.003,.036,abs(dist-island));
	float keep=smoothstep(.29,.72,dapple-.13*green);
	paint*=1.-.17*border*keep;
	paint=mix(paint,rock*(.77+.22*seed+.11*noise+.10*uv.y),slab*keep*.87);
	if (shallow) {
		float stream=abs(p.x-.61*p.y+1.3*sin(.58*p.y)-1.24)+1.21*(noise-.7);
		float water=1.-smoothstep(2.5,3.35,stream);
		float wave=sin(dot(p,vec2(2.6,8.4))+TIME*1.89+noise*8.);
		float ripple=wash(p*vec2(1.26,1.4)-TIME*vec2(.28,.26));
		vec3 pool=mix(vec3(.12,.48,.54),vec3(.45,.78,.76),dapple*.65);
		paint=mix(paint,pool,water*.80);
		paint+=vec3(.28,.39,.42)*water*smoothstep(.68,.99,wave)*smoothstep(.47,.76,ripple);
		paint+=vec3(.14,.18,.17)*(1.-smoothstep(.03,.20,abs(stream-2.86)))*smoothstep(.14,.61,ripple);
	}
	paint*=mix(vec3(.57,.68,.82),vec3(.94,.94,.96),smoothstep(.30,1.32,dapple));
	if (show_grid) {
		vec2 v=abs(fract(p+.5)-.5);
		paint=mix(paint,vec3(.23,.81,.91),1.-smoothstep(.009,.024,min(v.x,v.y)));
	}
	ALBEDO=local.y<.249 ? rock*.64 : paint * vec3(.81,.86,.9);
	ROUGHNESS=.94;
}
