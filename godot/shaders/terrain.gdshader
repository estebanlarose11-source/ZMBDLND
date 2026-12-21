shader_type spatial;
// Collines et montagnes autour de la ville (acte 2 en plein jour). Textures Poly Haven (CC0) projetées d'en haut :
// herbe sèche dans les creux, sous-bois de pins sous les forêts, roche sur les pentes fortes et les sommets.
// Au loin, la forêt (carte forest_map, la même que celle qui place les arbres) devient une couleur de cimes sombres :
// les arbres posés un par un s'arrêtent vers 1 300 m, les montagnes plus loin restent boisées. La brume fait le reste.

uniform sampler2D grass_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_map : filter_linear;          // r = densité de la forêt
uniform vec4 map_rect = vec4(-2600.0, -2400.0, 5300.0, 5200.0);   // x0, z0, largeur, profondeur
uniform vec3 canopy : source_color = vec3(0.075, 0.105, 0.085);
uniform vec3 dry : source_color = vec3(0.62, 0.55, 0.40);

varying vec3 wpos;
uniform vec4 hole = vec4(0.0);   // trou dans le sol (x0, z0, x1, z1) : la trémie de la bouche de métro
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float n1(vec2 p) { return texture(noise_tex, p).r; }

void fragment() {
	if (wpos.x > hole.x && wpos.x < hole.z && wpos.z > hole.y && wpos.z < hole.w && wpos.y < 0.4) discard;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	vec2 p = wpos.xz;
	float slope = 1.0 - clamp(wnrm.y, 0.0, 1.0);
	vec2 muv = (p - map_rect.xy) / map_rect.zw;
	float forest = texture(forest_map, muv).r;
	float var = n1(p * 0.0021) * 0.6 + n1(p * 0.011) * 0.4;
	// échelle des textures qui grandit avec la distance (pas de motif répété à perte de vue)
	float far = smoothstep(60.0, 420.0, dist);
	float s = mix(0.16, 0.035, far);
	vec3 g = texture(grass_c, p * s).rgb;
	vec3 gn = texture(grass_n, p * s).rgb;
	vec3 f = texture(forest_c, p * s * 1.1).rgb;
	vec3 fn = texture(forest_n, p * s * 1.1).rgb;
	// roche des pentes : projetée sur le côté qui fait face à la pente
	vec2 ruv = abs(wnrm.x) > abs(wnrm.z) ? wpos.zy : wpos.xy;
	vec3 r = texture(rock_c, ruv * mix(0.06, 0.012, far)).rgb;
	vec3 rn = texture(rock_n, ruv * mix(0.06, 0.012, far)).rgb;
	vec3 m = texture(macro_c, p * 0.0009).rgb;
	// herbe de fin d'été : verte dans les creux, jaunie par plaques, plus terne (la photo est très verte et très claire)
	float yel = smoothstep(0.35, 0.75, n1(p * 0.006) * 0.7 + n1(p * 0.05) * 0.3);
	g = mix(g, vec3(dot(g, vec3(0.3, 0.59, 0.11))) * vec3(1.02, 0.94, 0.66), yel * 0.6);
	g = mix(vec3(dot(g, vec3(0.3, 0.59, 0.11))), g, 0.75) * 0.82 * mix(0.8, 1.1, var);
	float fl = smoothstep(0.15, 0.55, forest);
	// sous les sapins : aiguilles et terre, à l'ombre des cimes
	vec3 col = mix(g, f * 0.6, fl);
	vec3 nm = mix(gn, fn, fl);
	float rk = smoothstep(0.32, 0.55, slope + (n1(p * 0.03) - 0.5) * 0.25);
	// la forêt grimpe sur les pentes des montagnes (la roche ne perce qu'aux endroits les plus raides)
	rk *= 1.0 - smoothstep(0.25, 0.7, forest) * 0.75 * smoothstep(200.0, 700.0, dist);
	rk = max(rk, smoothstep(700.0, 900.0, wpos.y) * 0.85);
	// granit gris (la texture est ocre : elle rendait les montagnes roses)
	r = mix(vec3(dot(r, vec3(0.3, 0.59, 0.11))) * vec3(0.95, 0.97, 1.0), r, 0.35) * 0.85;
	col = mix(col, r, rk);
	nm = mix(nm, rn, rk);
	// au loin : grandes taches de couleur (photo aérienne), et les forêts deviennent des cimes sombres
	col = mix(col, col * 0.45 + m * 0.75, far * 0.6);
	float cf = smoothstep(0.2, 0.6, forest) * smoothstep(150.0, 900.0, dist) * (1.0 - rk * 0.8);
	col = mix(col, canopy * mix(0.75, 1.25, var), cf);
	ALBEDO = col;
	NORMAL_MAP = mix(nm, vec3(0.5, 0.5, 1.0), far * 0.7);
	ROUGHNESS = mix(0.92, 0.8, rk);
	SPECULAR = 0.3;
}
