// Les maisons photographiées du bourg (assets/bourg, bourg.gd) : leurs textures, la patine en plus.
#include "res://shaders/patine.gdshaderinc"
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_mr : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 teinte : source_color = vec4(1.0);
uniform float clair = 1.0;
varying vec3 v_m;
varying vec3 v_mn;

void vertex() {
	v_m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_mn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 t = texture(t_col, UV);
#ifdef DECOUPE
	if (t.a < 0.5) discard;
#endif
	float r = texture(t_mr, UV).g;
	float verre = 1.0 - smoothstep(0.3, 0.45, r);
	vec3 c = t.rgb * clair;
	c /= 1.0 + 0.7 * max(0.0, dot(c, vec3(0.3, 0.59, 0.11)) - 0.12);      // la pierre blanche ne brûle pas au soleil ni sous la lampe
	vec3 nu = c;
	vec3 nn;
	vec3 n = normalize(v_mn);
	patine(v_m, n, length(VERTEX), c, r, nn);
	c = mix(c * teinte.rgb, nu * 0.55, verre);
	nn = mix(nn, n, verre);
	vec3 nv = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	NORMAL = normalize((VIEW_MATRIX * vec4(dot(nv, VIEW) < 0.0 ? -nn : nn, 0.0)).xyz);      // des faces du modèle sont à l'envers : la normale regarde toujours vers l'œil
	NORMAL_MAP = texture(t_nor, UV).rgb;
	NORMAL_MAP_DEPTH = 1.2 * (1.0 - verre);
	ALBEDO = c;
	ROUGHNESS = mix(max(r, 0.6), 0.09, verre);
	SPECULAR = mix(0.4, 0.7, verre);
}
