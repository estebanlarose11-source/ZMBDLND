// R5 a : boîtes, conserves, cartons et classeurs des rayons. Une seule texture (atlas 8 × 5 d'emballages, dessiné par
// tools/emballages.py) ; la couleur de chaque instance du MultiMesh choisit la case (r : colonne, g : rangée) et
// la teinte (b : 1 = neuf, plus bas = sali ou passé au soleil).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float rough = 0.62;

varying vec2 cell;
varying float shade;

void vertex() {
	cell = floor(COLOR.rg * vec2(8.0, 5.0));
	shade = COLOR.b;
}

void fragment() {
	vec2 uv = (cell + clamp(UV, vec2(0.004), vec2(0.996))) / vec2(8.0, 5.0);
	vec3 c = texture(atlas, uv).rgb;
	ALBEDO = c * shade;
	ROUGHNESS = rough + (1.0 - shade) * 0.3;
	SPECULAR = 0.35;
}
