shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float strength = 0.5;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p * vec2(1.0, 1.0));
	// carré aux coins arrondis, très flou : plus sombre au centre, rien au bord
	vec2 q = abs(p);
	float box = length(max(q - vec2(0.45), 0.0)) + min(max(q.x, q.y) - 0.45, 0.0);
	float k = 1.0 - smoothstep(-0.45, 0.55, box);
	k *= k;
	ALBEDO = vec3(1.0 - strength * k * COLOR.a);
}