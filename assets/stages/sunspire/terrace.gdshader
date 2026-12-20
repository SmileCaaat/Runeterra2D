shader_type spatial;
render_mode specular_disabled;

uniform vec3 limestone : source_color = vec3(0.42, 0.49, 0.52);
uniform vec3 slate : source_color = vec3(0.15, 0.24, 0.31);
uniform vec3 brass : source_color = vec3(0.74, 0.57, 0.33);
uniform vec3 turf : source_color = vec3(0.115, 0.284, 0.23);
uniform bool show_grid = false;
varying vec3 local;
varying vec2 half_extent;

void vertex() {
	local = VERTEX;
	// BoxMesh has the same absolute X/Z at all corners.
	half_extent = abs(VERTEX.xz);
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise_at(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(cell), hash(cell+vec2(1,0)), f.x),
			mix(hash(cell+vec2(0,1)), hash(cell+vec2(1,1)), f.x), f.y);
}

float stroke(float d, float half_width) {
	float aa = max(fwidth(d)*0.6, 0.001);
	return 1.0 - smoothstep(half_width-aa, half_width+aa, abs(d));
}

// Fine inlay around the central wind rose. This uses metres, never screen UV.
vec3 crest(vec3 base, vec2 p) {
	float r = length(p);
	vec2 axis = abs(p);
	vec2 diag = abs(vec2(p.x+p.y, p.x-p.y)) * 0.707107;
	float star = min(min(axis.x,axis.y)*4.7 + max(axis.x,axis.y),
			min(diag.x,diag.y)*4.8 + max(diag.x,diag.y) + 0.4);
	base = mix(base, slate, 0.5 * (1.0-smoothstep(1.62,1.67,r)));
	base = mix(base, brass, 0.67 * (1.0-smoothstep(1.99,2.02,star)));
	base = mix(base, slate, 0.51 * (1.0-smoothstep(1.48,1.52,star)));
	float filigree = max(stroke(r-1.71,0.041),stroke(r-1.54,0.014));
	filigree = max(filigree, stroke(r-0.37,0.04));
	return mix(base, brass, 0.83 * filigree);
}

void fragment() {
	vec2 p = local.xz;
	vec2 to_edge = half_extent - abs(p);
	float rim = min(to_edge.x, to_edge.y);
	float grain = noise_at(p*29.0);
	float chips = noise_at(p*7.3);
	float shade = noise_at(p*0.145);
	float stains = noise_at(p*0.72) + chips*0.22 + grain*0.13;
	// Stagger the courses, then chip the corners independently of the grid.
	vec2 stone = p + 0.053 * vec2(chips,stains) + 0.015 * grain;
	float row = floor(stone.y);
	vec2 cell = vec2(1.28 + 0.68 * hash(vec2(0.4,row)), 1.0);
	vec2 tile = stone / cell;
	tile.x += hash(vec2(0.6,row));
	vec2 uv = fract(tile) - 0.5;
	vec2 gap = (0.5-abs(uv)) * cell;
	float seed = hash(floor(tile));
	float joint = min(min(gap.x, gap.y), (gap.x+gap.y-0.04-0.13*seed)*0.71);
	float lip = stroke(joint-0.038,0.014);
	float seam = 1.0 - smoothstep(0.002,0.046,joint);
	vec3 base = limestone * (0.63 + seed*0.25 + stains*0.23 + grain*0.065);
	base *= 1.0 - seam*0.52 + lip*0.18;
	base = crest(base,p);

	// Weathered paving opens up into moss and grass off the practice lane.
	float lane = abs(p.y + sin(p.x*0.37)*0.61);
	float wear = smoothstep(2.2, 7.8, lane) * smoothstep(4.6, 6.9, length(p));
	float trail = abs(abs(p.x)-15.0 + sin(p.y*0.91));
	wear *= smoothstep(0.38, 3.05, trail);
	float edge = 1.0 - smoothstep(0.6, 2.6, rim);
	float growth = max(wear,edge) + (stains-0.68)*0.69 + (seed-0.5)*0.42;
	float moss = smoothstep(0.48,1.05,growth + seam*0.29);
	float flecks = smoothstep(0.73,0.82,stains);
	vec3 grass = turf * (0.62+0.58*stains+grain*0.19) + flecks*vec3(0.037,0.031,0.003);
	base = mix(base, grass, moss);
	float speckle = noise_at(p*0.43) + 0.23*stains;
	float light = smoothstep(0.23,0.83,shade*0.72 + speckle*0.41);
	base *= mix(vec3(0.52,0.67,0.84),vec3(1.16,1.07,0.92),light);

	// Physical perimeter trim and optional one-metre measurement overlay.
	base = mix(base, slate, 0.91 * (1.0-smoothstep(0.37,0.4,rim)));
	base = mix(base, brass, max(stroke(rim-0.09,0.022),stroke(rim-0.36,0.018)));
	vec2 tick = abs(fract(p+0.5)-0.5);
	float along = to_edge.x < to_edge.y ? tick.y : tick.x;
	base = mix(base, brass, 1.0 - smoothstep(0.07,0.09,along+abs(rim-0.225)));
	if (show_grid) {
		base = mix(base, vec3(0.25,0.83,0.91), 0.77*stroke(min(tick.x,tick.y),0.016));
	}
	ALBEDO = local.y < 0.249 ? mix(slate,brass,stroke(local.y-0.12,0.026)) : base;
	ROUGHNESS = 0.93;
}
