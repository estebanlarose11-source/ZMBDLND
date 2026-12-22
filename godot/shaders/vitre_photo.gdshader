shader_type spatial;
// Le carreau d'une fenêtre photographiée (bourg.gd) : rien tant que la vitre est entière ; cassée, le noir de la pièce dans le
// trou (les petits bois et les éclats de la photo restent).
render_mode cull_disabled, shadows_disabled, ambient_light_disabled;
#include "res://shaders/vitres.gdshaderinc"
uniform sampler2D t_mr : hint_default_white, filter_linear_mipmap, repeat_enable;
varying flat int v_casse;
varying vec3 v_lieu;

void vertex() {
	v_lieu = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_casse = vitre_sommet(v_lieu);
	if (v_casse < 0) VERTEX = vec3(0.0, -50.0, 0.0);
}

void fragment() {
	if (!vitre_tombee(v_casse, v_lieu)) discard;
	if (texture(t_mr, UV).g > 0.45) discard;
	ALBEDO = vec3(0.004, 0.0045, 0.005);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
