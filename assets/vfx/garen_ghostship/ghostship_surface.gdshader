shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float opacity = 0.0;
uniform float radius = 0.05;
void fragment() {
 vec2 p = (UV - 0.5) * 2.0;
 float angle = atan(p.y, p.x);
 float wobble = sin(angle * 7.0 + TIME * 1.6) * 0.018 + sin(angle * 13.0) * 0.012;
 float r = length(p) + wobble;
 float band = exp(-pow((r - radius) / 0.045, 2.0));
 float breaks = 0.5 + 0.5 * sin(angle * 5.0 + r * 14.0);
 ALBEDO = vec3(0.15, 0.55, 0.72);
 EMISSION = vec3(0.18, 0.68, 0.94) * 1.2;
 ALPHA = band * (0.25 + breaks * 0.75) * opacity;
}
