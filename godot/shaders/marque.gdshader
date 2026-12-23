shader_type spatial;
// Peinture au sol (lignes de piste, places d'avion, route des voiturettes) : usée, et ramenée d'un rien vers l'œil pour
// ne jamais clignoter avec le béton dessous.
render_mode depth_draw_opaque, cull_back, skip_vertex_transform;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.9975; NORMAL = MODELVIEW_NORMAL_MATRIX * NORMAL; }
void fragment() {
	float n = texture(bruit, w.xz / 2.3).r * 0.55 + texture(bruit, w.xz / 11.0).r * 0.45;
	ALBEDO = COLOR.rgb * mix(0.62, 1.0, n);
	ALPHA = COLOR.a * smoothstep(0.2, 0.5, n + 0.16);
	ROUGHNESS = 0.75;
}
