shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float k = 1.0;
void fragment(){ float f = pow(abs(dot(NORMAL, VIEW)), 2.5); float d = clamp((length(VERTEX) - 5.0) / 14.0, 0.0, 1.0); ALBEDO = vec3(1.0, 0.72, 0.28); ALPHA = f * pow(UV.y, 1.6) * 0.16 * d * k * (0.88 + 0.12 * sin(TIME * 2.0)); }