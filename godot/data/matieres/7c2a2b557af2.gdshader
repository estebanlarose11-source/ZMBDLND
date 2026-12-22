shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, diffuse_burley, specular_schlick_ggx;
uniform vec4 col : source_color = vec4(1.0);
uniform float k = 0.4;
uniform float veins = 0.5;
uniform float wet = 0.3;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 u = UV * 38.0;
	float n = vn(u) * 0.6 + vn(u * 2.3 + 7.0) * 0.4;
	float vein = 1.0 - smoothstep(0.0, 0.05, abs(vn(u * 0.7 + 3.0) - 0.5));       // fines lignes sombres
	float mott = smoothstep(0.35, 0.75, vn(u * 0.25));                              // marbrures
	vec3 c = col.rgb * mix(0.82, 1.08, n) * (1.0 - mott * veins * 0.3);
	c = mix(c, c * vec3(0.55, 0.58, 0.75), vein * veins);
	ALBEDO = c;
	ALPHA = k * (0.75 + 0.25 * n);
	ROUGHNESS = mix(0.85, 0.32, wet * (0.6 + 0.4 * n));
	SPECULAR = 0.5;
}