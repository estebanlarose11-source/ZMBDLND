// Les murs et les toits de la ville bâtis par le jeu : la matière de la bibliothèque, sans répétition visible, vieillie (patine).
#include "res://shaders/patine.gdshaderinc"
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 teinte : source_color = vec4(1.0);
uniform vec3 uv_ech = vec3(1.0);
uniform vec3 uv_dec = vec3(0.0);
uniform float relief = 1.0;
uniform float metal = 0.0;
uniform float rug = 1.0;
uniform float gris = 0.0;
uniform bool sommets = true;
uniform bool monde = false;         // la matière est posée d'après la place dans le monde (bâtiments ouverts)
varying vec3 v_m;
varying vec3 v_mn;

void vertex() {
	v_m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_mn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (monde) {
		vec3 a = abs(v_mn);
		vec3 t = a.x > a.z && a.x > a.y ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		vec3 b = a.y > a.x && a.y > a.z ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
		UV = vec2(dot(v_m, t), -dot(v_m, b)) * uv_ech.x;
		mat3 inv = transpose(mat3(MODEL_MATRIX));
		TANGENT = normalize(inv * t);
		BINORMAL = normalize(inv * b);
	} else UV = UV * uv_ech.xy + uv_dec.xy;
}

void fragment() {
	// deux lectures mélangées par grandes taches : le motif ne se répète plus d'un bout à l'autre du mur
	vec3 c;
	vec3 arm;
	if (leger) {
		c = texture(t_col, UV).rgb;
		NORMAL_MAP = texture(t_nor, UV).rgb;
		arm = texture(t_arm, UV).rgb;
	} else {
		vec2 dx = dFdx(UV);
		vec2 dy = dFdy(UV);
		float q = texture(t_bruit, (abs(v_mn.y) > 0.5 ? v_m.xz : vec2(v_m.x + v_m.z, v_m.y)) * 0.11).r;
		float k = smoothstep(0.42, 0.58, q);
		vec2 d = vec2(0.0, 0.5);
		c = mix(textureGrad(t_col, UV, dx, dy).rgb, textureGrad(t_col, UV + d, dx, dy).rgb, k);
		NORMAL_MAP = mix(textureGrad(t_nor, UV, dx, dy).rgb, textureGrad(t_nor, UV + d, dx, dy).rgb, k);
		arm = mix(textureGrad(t_arm, UV, dx, dy).rgb, textureGrad(t_arm, UV + d, dx, dy).rgb, k);
	}
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), gris) * teinte.rgb;
	if (sommets) c *= COLOR.rgb;
	float r = arm.g * rug;
	vec3 nn;
	patine(v_m, normalize(v_mn), length(VERTEX), c, r, nn);
	if (FRONT_FACING) NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	NORMAL_MAP_DEPTH = relief;
	ALBEDO = c;
	ROUGHNESS = r;
	METALLIC = metal * arm.b;
	AO = arm.r;
	AO_LIGHT_AFFECT = 0.6;
}
