shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform sampler2D sprite_texture : source_color, filter_linear;
uniform bool luminance_alpha = false;
void vertex() {
 float sx = length(MODEL_MATRIX[0].xyz);
 float sy = length(MODEL_MATRIX[1].xyz);
 // Preserve each particle's randomized Z rotation while orienting its quad toward the camera.
 float a = INSTANCE_CUSTOM.x;
 vec3 right = INV_VIEW_MATRIX[0].xyz * cos(a) + INV_VIEW_MATRIX[1].xyz * sin(a);
 vec3 up = -INV_VIEW_MATRIX[0].xyz * sin(a) + INV_VIEW_MATRIX[1].xyz * cos(a);
 MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right * sx, 0.0), vec4(up * sy, 0.0), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
 vec4 tex = texture(sprite_texture, UV);
 float alpha = luminance_alpha ? tex.r : tex.a;
 ALBEDO = COLOR.rgb * (luminance_alpha ? vec3(1.0) : tex.rgb);
 EMISSION = ALBEDO * 0.35;
 ALPHA = alpha * COLOR.a;
}


