shader_type spatial;
render_mode cull_back, depth_draw_opaque;
// La horde (horde.gd) : chaque sommet va chercher sa place dans l'animation enregistrée par
// tools/blender/zombies/horde.py (une colonne par sommet, une rangée par image ; 2e UV = numéro du sommet).
// Par zombie (INSTANCE_CUSTOM) : x, y = les deux images à mélanger, z = mélange, w = teinte propre à chacun.

uniform sampler2D vat_pos : filter_nearest, repeat_disable;
uniform sampler2D vat_nrm : filter_nearest, repeat_disable;
uniform float vat_w = 1.0;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform float alpha_cut = 0.0;
uniform float rough = 0.82;
uniform float dust = 0.0;          // poussière et sang séché sur le bas du corps

varying float v_var;
varying float v_low;

void vertex() {
	int ix = int(UV2.x * vat_w);
	ivec2 a = ivec2(ix, int(INSTANCE_CUSTOM.x + 0.5));
	ivec2 b = ivec2(ix, int(INSTANCE_CUSTOM.y + 0.5));
	float t = INSTANCE_CUSTOM.z;
	VERTEX = mix(texelFetch(vat_pos, a, 0).xyz, texelFetch(vat_pos, b, 0).xyz, t);
	NORMAL = normalize(mix(texelFetch(vat_nrm, a, 0).xyz, texelFetch(vat_nrm, b, 0).xyz, t) * 2.0 - 1.0);
	v_var = INSTANCE_CUSTOM.w;
	v_low = clamp(1.0 - VERTEX.y / 0.9, 0.0, 1.0);
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	if (alpha_cut > 0.0 && c.a < alpha_cut) discard;
	vec3 col = c.rgb * tint.rgb;
	// chacun sa teinte (plus ou moins pâle, plus ou moins sale)
	float v = v_var;
	col *= mix(0.78, 1.08, v);
	col = mix(col, vec3(dot(col, vec3(0.3, 0.59, 0.11))) * vec3(1.02, 1.0, 0.94), 0.25 * fract(v * 7.31));
	col = mix(col, col * vec3(0.62, 0.52, 0.42), dust * v_low * 0.7);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
