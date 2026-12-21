// Murs, sols et plafonds du complexe : matériaux Poly Haven complets (couleur, relief, occlusion / rugosité / métal),
// texture posée à sa vraie taille (tile = mètres par répétition, d'après Poly Haven), et sans répétition visible :
// la texture est lue deux fois avec un décalage choisi par un bruit à grande échelle, puis mélangée (anti_tile),
// plus une variation lente de teinte et de rugosité (macro) et une saleté au pied des murs.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float uv_mul = 1.0;        // UV du maillage (en « s » mètres) → répétitions de la texture
uniform float normal_scale = 1.0;
uniform float rough_k = 1.0;
uniform float metal_k = 0.0;
uniform float ao_light = 0.6;
uniform float anti_tile = 1.0;     // 0 : une seule lecture (qualité BASSE)
uniform float macro_k = 0.3;
uniform float grime_k = 0.0;       // assombrit le pied des murs
uniform float power = 0.0;         // R2 f : courant (0 coupé, 1 rétabli)
uniform float bake_k = 0.0;        // force de la lumière précalculée (rangée dans CUSTOM0 / CUSTOM1)

varying vec3 lpos;
varying vec3 lnrm;
varying vec3 baked;

void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
	baked = mix(CUSTOM0.rgb, CUSTOM1.rgb, power);
}

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV * uv_mul;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	// bruit lent dans le plan de la surface (en mètres)
	vec2 wp = abs(lnrm.y) > 0.5 ? lpos.xz : (abs(lnrm.x) > 0.5 ? lpos.zy : lpos.xy);
	float n1 = texture(tex_noise, wp * 0.045).r;
	float n2 = texture(tex_noise, wp * 0.17 + vec2(0.37, 0.71)).r;
	vec4 col;
	vec3 nor;
	vec3 arm;
	if (anti_tile > 0.5) {
		float l = n1 * 7.0;
		float ia = floor(l);
		float f = fract(l);
		vec2 oa = vec2(hash1(vec2(ia, 1.3)), hash1(vec2(ia, 7.1)));
		vec2 ob = vec2(hash1(vec2(ia + 1.0, 1.3)), hash1(vec2(ia + 1.0, 7.1)));
		vec4 ca = textureGrad(tex_diff, uv + oa, dx, dy);
		vec4 cb = textureGrad(tex_diff, uv + ob, dx, dy);
		float k = smoothstep(0.25, 0.75, f - 0.1 * dot(ca.rgb - cb.rgb, vec3(1.0)));
		col = mix(ca, cb, k);
		nor = mix(textureGrad(tex_nor, uv + oa, dx, dy).rgb, textureGrad(tex_nor, uv + ob, dx, dy).rgb, k);
		arm = mix(textureGrad(tex_arm, uv + oa, dx, dy).rgb, textureGrad(tex_arm, uv + ob, dx, dy).rgb, k);
	} else {
		col = texture(tex_diff, uv);
		nor = texture(tex_nor, uv).rgb;
		arm = texture(tex_arm, uv).rgb;
	}
	float macro = mix(1.0 - macro_k * 0.55, 1.0 + macro_k * 0.2, n1 * 0.7 + n2 * 0.3);
	float grime = 1.0;
	if (grime_k > 0.0 && abs(lnrm.y) < 0.5) {
		grime = 1.0 - grime_k * (1.0 - smoothstep(0.0, 0.7 + n2 * 0.5, lpos.y));
	}
	ALBEDO = col.rgb * tint.rgb * COLOR.rgb * macro * grime;
	NORMAL_MAP = nor;
	NORMAL_MAP_DEPTH = normal_scale;
	AO = arm.r;
	AO_LIGHT_AFFECT = ao_light;
	ROUGHNESS = clamp(arm.g * rough_k + (n2 - 0.5) * 0.12 + (1.0 - grime) * 0.15, 0.04, 1.0);
	METALLIC = arm.b * metal_k;
	// lumière rebondie précalculée : ne dépend pas des lampes en temps réel, l'occlusion des coins la garde dans l'ombre
	EMISSION = ALBEDO * baked * bake_k * mix(1.0, arm.r, 0.6);
}
