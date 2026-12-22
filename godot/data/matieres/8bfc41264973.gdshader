shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float t = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float edge = smoothstep(0.90, 0.955, r) * (1.0 - smoothstep(0.975, 1.0, r));
	float dash = step(0.5, fract(atan(p.y, p.x) * 6.0 / 3.14159 + t * 0.15));
	float inner = smoothstep(0.2, 0.95, r) * (1.0 - step(0.955, r)) * 0.06;
	float a = edge * (0.55 + 0.45 * dash) + inner;
	ALBEDO = vec3(0.25, 1.0, 0.35) * (0.7 + 0.3 * sin(t * 3.0));
	ALPHA = clamp(a, 0.0, 1.0);
}
