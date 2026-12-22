shader_type spatial;
// Le verre qu'on voit au travers (vitrines, fenêtres, bowling, club) : couleur, saleté selon la place, et cassé (vitres.gd).
render_mode cull_disabled, shadows_disabled;
#include "res://shaders/vitres.gdshaderinc"
varying flat int v_casse;
varying vec3 v_lieu;
uniform vec4 couleur : source_color = vec4(0.62, 0.72, 0.76, 1.0);
uniform sampler2D sale : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool a_sale = false;
uniform float ech = 0.6;
uniform float rug = 0.08;
uniform float metal = 0.0;
uniform float spec = 0.5;
varying vec3 v_n;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = abs(normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz));
	v_lieu = w;
	v_casse = vitre_sommet(w);
}

void fragment() {
	if (vitre_tombee(v_casse, v_lieu)) discard;
	vec4 c = couleur;
	if (a_sale) c *= texture(sale, (v_n.y > 0.7 ? v_lieu.xz : (v_n.x > v_n.z ? v_lieu.zy : v_lieu.xy)) * vec2(ech, -ech));
	if (v_casse >= 0) c.a = min(1.0, c.a + 0.12);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ROUGHNESS = rug;
	METALLIC = metal;
	SPECULAR = spec;
}
