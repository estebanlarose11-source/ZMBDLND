shader_type spatial;
// R2 : la chaussée de la ville (un plan à y = 0 sous les trottoirs de assets/rues/sol.glb). À la vraie échelle :
//  - bitume usé (asphalt_02, 3 m) et plaques de chaussée abîmée, rapiécée (road_damaged, 2,2 m) ;
//  - caniveaux en béton de 30 cm le long des bordures, feuilles mortes et poussière amassées contre elles ;
//  - marquages usés : ligne du milieu en tirets, passages piétons avant chaque carrefour ;
//  - flaques (il a plu), taches d'huile au milieu des voies.
// Carte du sol (tools/rues.py, assets/rues/sol.png) : A = distance au trottoir depuis la chaussée (décimètres).

uniform sampler2D map : filter_linear, repeat_disable;
uniform vec4 box = vec4(-110.0, 17.0, 170.0, 222.0);
uniform vec3 ax = vec3(-31.0, 29.0, 89.0);     // milieu des rues nord-sud (x)
uniform vec3 az = vec3(25.0, 85.0, 145.0);     // milieu des rues est-ouest (z)
uniform float half_w = 6.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D asph_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asph_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asph_r : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dmg_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dmg_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D conc_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D conc_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wet = 0.3;                       // il a plu dans la journée : flaques, bitume un peu plus sombre
uniform float detail = 1.0;
uniform vec4 hole = vec4(0.0);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float n1(vec2 p) { return texture(noise_tex, p).r; }

// texture « sans motif répété » : deux lectures tournées, mêlées par un bruit lent
vec4 tex2(sampler2D t, vec2 uv, float k) {
	vec2 r = vec2(uv.y * 0.8 - uv.x * 0.6, uv.x * 0.8 + uv.y * 0.6) * 0.73 + 0.37;
	return mix(texture(t, uv), texture(t, r), k);
}

// distance au bord de la peinture d'un trait (0 dedans), largeur w
float band(float d, float w) { return 1.0 - smoothstep(w * 0.5 - 0.01, w * 0.5 + 0.01, abs(d)); }

void fragment() {
	if (wpos.x > hole.x && wpos.x < hole.z && wpos.z > hole.y && wpos.z < hole.w) discard;
	vec2 p = wpos.xz;
	vec2 muv = (p - box.xy) / (box.zw - box.xy);
	float dk = texture(map, muv).a * 25.5;             // m jusqu'au trottoir
	float dcam = length(wpos - CAMERA_POSITION_WORLD);
	float mixk = smoothstep(0.3, 0.7, n1(p * 0.013));
	// bitume, et plaques abîmées / rapiécées
	vec2 ua = p / 3.0;
	vec2 ud = p / 2.2 + vec2(0.31, 0.77);
	vec3 c = tex2(asph_c, ua, mixk).rgb;
	vec3 nrm = tex2(asph_n, ua, mixk).rgb;
	float rough = mix(0.85, 0.95, tex2(asph_r, ua, mixk).g);
	float dmg = smoothstep(0.6, 0.68, n1(p * 0.021 + 3.1)) * 0.85 + smoothstep(0.72, 0.78, n1(p * 0.06)) * 0.4;
	dmg = clamp(dmg, 0.0, 1.0);
	vec3 dc = texture(dmg_c, ud).rgb;
	dc = mix(vec3(dot(dc, vec3(0.3, 0.55, 0.15))), dc, 0.3) * 0.95;     // la photo est ocre : bitume gris
	c = mix(c, dc, dmg);
	nrm = mix(nrm, texture(dmg_n, ud).rgb, dmg);
	// rapiéçages : rectangles de bitume plus noir (tranchées refermées)
	vec2 cell = floor(p / vec2(7.0, 11.0));
	float hh = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	vec2 f = fract(p / vec2(7.0, 11.0));
	float patch = step(0.82, hh) * step(0.15, f.x) * step(f.x, 0.15 + 0.35 * fract(hh * 7.0) + 0.2) * step(0.2, f.y) * step(f.y, 0.75);
	c = mix(c, c * 0.62, patch * 0.8);
	// caniveau en béton (30 cm) contre la bordure, son joint, puis le bitume
	float gut = 1.0 - smoothstep(0.28, 0.32, dk);
	vec2 uc = p / 1.8;
	c = mix(c, texture(conc_c, uc).rgb * vec3(0.78, 0.77, 0.74), gut);
	nrm = mix(nrm, texture(conc_n, uc).rgb, gut);
	// marquages (peinture blanche usée)
	float paint = 0.0;
	for (int i = 0; i < 3; i++) {
		// rue nord-sud i : ligne du milieu (tirets de 3 m, 3,5 m de vide), passages piétons de 4 m avant les carrefours
		float dx = p.x - ax[i];
		float in_x = step(abs(dx), half_w);
		float dzc = min(min(abs(p.y - az.x), abs(p.y - az.y)), abs(p.y - az.z)) - half_w;
		float off_x = step(2.0, dzc);
		paint += in_x * off_x * band(dx, 0.13) * step(fract(p.y / 6.5), 0.46) * step(7.5, dzc);
		paint += in_x * step(1.2, dzc) * step(dzc, 5.2) * step(abs(dx), half_w - 0.7) * step(fract(dx / 1.0 + 0.25), 0.5);
		// rue est-ouest i
		float dz = p.y - az[i];
		float in_z = step(abs(dz), half_w);
		float dxc = min(min(abs(p.x - ax.x), abs(p.x - ax.y)), abs(p.x - ax.z)) - half_w;
		paint += in_z * band(dz, 0.13) * step(fract(p.x / 6.5), 0.46) * step(7.5, dxc);
		paint += in_z * step(1.2, dxc) * step(dxc, 5.2) * step(abs(dz), half_w - 0.7) * step(fract(dz / 1.0 + 0.25), 0.5);
	}
	paint = clamp(paint, 0.0, 1.0) * (1.0 - gut);
	float wear = smoothstep(0.25, 0.75, n1(p * 0.5) * 0.6 + n1(p * 2.3) * 0.4);
	paint *= wear * 0.8;
	c = mix(c, vec3(0.78, 0.78, 0.74), paint);
	rough = mix(rough, 0.7, paint);
	// taches d'huile au milieu des voies
	float oil = smoothstep(0.6, 0.75, n1(p * 0.09 + 7.7)) * (1.0 - gut) * (1.0 - paint);
	c *= 1.0 - 0.3 * oil;
	// feuilles mortes et poussière amassées contre les bordures (et quelques-unes ailleurs)
	float lv = (1.0 - smoothstep(0.15, 0.9 + 0.6 * n1(p * 0.05), dk)) * smoothstep(0.4, 0.62, n1(p * 0.17 + 1.3));
	lv = max(lv, smoothstep(0.8, 0.86, n1(p * 0.11 + 5.0)) * 0.35);
	lv *= detail;
	vec2 ul = p / 2.0;
	vec3 lc = texture(leaf_c, ul).rgb;
	lc = mix(vec3(dot(lc, vec3(0.33))), lc, 0.55) * vec3(0.82, 0.78, 0.72);   // feuilles d'automne ternies, pas orange vif
	c = mix(c, lc, lv * 0.7);
	nrm = mix(nrm, texture(leaf_n, ul).rgb, lv * 0.85);
	rough = mix(rough, 0.9, lv);
	// crasse, poussière
	c *= mix(0.86, 1.04, n1(p * 0.031));
	// flaques : dans les creux (bruit lent), plus près des caniveaux ; bitume humide autour
	float pn = n1(p * 0.045) * 0.65 + n1(p * 0.17) * 0.35 + gut * 0.12;
	float puddle = smoothstep(0.63, 0.66, pn) * smoothstep(0.0, 0.3, wet) * (1.0 - lv);
	float damp = smoothstep(0.5, 0.6, pn) * wet;
	c *= mix(1.0, 0.72, damp);
	c = mix(c, c * 0.45, puddle);
	rough = mix(rough, 0.45, damp * 0.6);
	rough = mix(rough, 0.04, puddle);
	// au loin : le détail fin s'efface (moins de scintillement)
	float far = smoothstep(60.0, 160.0, dcam);
	nrm = mix(nrm, vec3(0.5, 0.5, 1.0), far * 0.8 + puddle);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = mix(0.4, 0.6, puddle);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// PC léger (pas de reflets d'écran) : une flaque lisse renvoyait tout le ciel (on aurait dit de la neige)
	ALBEDO = c * mix(1.0, 0.7, puddle);
	ROUGHNESS = mix(max(rough, 0.65), 0.35, puddle);
	SPECULAR = mix(0.25, 0.3, puddle);
#endif
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 1.0 * detail;
}
