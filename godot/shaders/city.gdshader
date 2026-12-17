shader_type spatial;
// La ville du propriétaire (« Low Poly City v2 », Riyan, CC BY 4.0), version « après la catastrophe », en plein jour
// (15 décembre 2026 ; la pluie reste possible : wet, rain) :
//  - hauteurs tassées en bas (trottoirs, pelouses) pour que le sol reste presque plat (même calcul que tools/ville.py) ;
//  - rien au sud du mur du complexe (clip_z) ;
//  - pelouses jaunies, poussière, suie ; (sous la pluie : routes qui brillent, flaques, gouttes qui tombent dedans) ;
//  - 2026 : la ville a été évacuée en hâte, des lumières sont restées allumées derrière les vitres (une sur trois environ),
//    quelques télés oubliées qui scintillent en bleu ; elles s'allument avec le courant (lights_on).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float clip_z = 17.0;
uniform vec4 hole = vec4(0.0);   // trou dans le sol (x0, z0, x1, z1) : la trémie de la bouche de métro
uniform float wet = 0.0;
uniform float rain = 0.0;
uniform float detail = 1.0;     // relief fin des sols (0 en qualité BASSE)
// vitres (tools/ville_textures.py) : r = vitre, g = numéro de la fenêtre × r
uniform sampler2D win_tex : filter_linear_mipmap, repeat_enable;
uniform float lights_on = 0.0;
// sol de près (Poly Haven CC0) : bitume usé et fissuré sur les routes (gris), béton fissuré ou sale ailleurs (ocre)
uniform sampler2D asph_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asph_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crack_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crack_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirty_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float ground_detail = 0.0;   // 0 = sans (textures absentes ou qualité BASSE)
// maisons de près : bardage de planches usé sur les murs, bardeaux sur les toits (Poly Haven CC0)
uniform sampler2D siding_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D siding_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roof_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roof_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	float y = VERTEX.y;
	VERTEX.y = y < 0.06 ? y * 0.13 : y - 0.0522;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float n1(vec2 p) { return texture(noise_tex, p).r; }

// petites ondes circulaires des gouttes dans les flaques
vec2 ripples(vec2 p, float t) {
	vec2 acc = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 q = p * (1.7 + float(k) * 0.9) + float(k) * 7.31;
		vec2 id = floor(q);
		vec2 f = fract(q) - 0.5;
		float h = fract(sin(dot(id, vec2(127.1, 311.7))) * 43758.5453);
		float ph = fract(t * 0.9 + h);
		vec2 o = vec2(fract(h * 13.7), fract(h * 71.3)) - 0.5;
		vec2 d = f - o * 0.5;
		float r = length(d);
		float ring = sin((r - ph * 0.5) * 60.0) * smoothstep(0.5 * ph - 0.08, 0.5 * ph, r) * (1.0 - smoothstep(0.5 * ph, 0.5 * ph + 0.05, r));
		acc += d / max(r, 1e-3) * ring * (1.0 - ph);
	}
	return acc;
}

void fragment() {
	if (wpos.z < clip_z) discard;
	if (wpos.y < 0.4 && wpos.x > hole.x && wpos.x < hole.z && wpos.z > hole.y && wpos.z < hole.w) discard;
	vec3 c = texture(albedo_tex, UV).rgb;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	// routes (gris) ou sol ocre (trottoirs, allées, cours), lu dans la couleur du modèle
	float road = 1.0 - smoothstep(0.08, 0.22, (c.r - c.b) / max(lum, 0.02));
	float dcam = length(wpos - CAMERA_POSITION_WORLD);
	// pelouses : plus tondues depuis des semaines, herbe jaunie par le soleil (par plaques)
	float grass = clamp((c.g - max(c.r, c.b)) * 7.0, 0.0, 1.0);
	float dry = 0.55 + 0.45 * n1(wpos.xz * 0.05);
	c = mix(c, mix(vec3(lum) * vec3(0.9, 0.95, 0.55) * 1.05, vec3(lum) * vec3(1.15, 0.98, 0.6) * 1.2, dry), grass * 0.85);
	// la ville a souffert : couleurs ternies, un peu de saleté qui varie
	float dirt = n1(wpos.xz * 0.013) * 0.6 + n1(wpos.xz * 0.06) * 0.4;
	float wall0 = 1.0 - smoothstep(0.25, 0.6, abs(wnrm.y));   // murs : enduits récents, couleurs un peu gardées
	c = mix(c, vec3(lum), 0.25 - 0.13 * wall0) * mix(0.72, 1.0, dirt);
	float up = smoothstep(0.75, 0.95, wnrm.y);
	float ground = up * (1.0 - smoothstep(0.4, 1.2, wpos.y));
	// de près : la vraie matière du sol (la couleur du modèle garde le plan de la ville, la texture donne le grain,
	// les fissures, les taches) ; elle s'efface au loin (sinon le motif se répète)
	float gd = ground_detail * ground * (1.0 - grass) * (1.0 - smoothstep(30.0, 110.0, dcam));
	vec3 dn = vec3(0.5, 0.5, 1.0);
	if (gd > 0.001) {
		vec2 ua = wpos.xz * 0.27;
		vec2 uc = wpos.xz * 0.34 + vec2(0.31, 0.77);
		vec3 da = texture(asph_c, ua).rgb / max(textureLod(asph_c, vec2(0.5), 12.0).rgb, vec3(0.02));
		float wc = smoothstep(0.35, 0.65, n1(wpos.xz * 0.017));
		vec3 dc = mix(texture(crack_c, uc).rgb / max(textureLod(crack_c, vec2(0.5), 12.0).rgb, vec3(0.02)),
			texture(dirty_c, uc).rgb / max(textureLod(dirty_c, vec2(0.5), 12.0).rgb, vec3(0.02)), wc);
		vec3 d = mix(dc, da, road);
		c *= mix(vec3(1.0), clamp(d, vec3(0.0), vec3(2.2)), gd * 0.9);
		vec3 na = texture(asph_n, ua).rgb;
		vec3 nc = mix(texture(crack_n, uc).rgb, vec3(0.5, 0.5, 1.0), wc * 0.6);   // (béton sale : peu de relief)
		dn = mix(vec3(0.5, 0.5, 1.0), mix(nc, na, road), gd);
	}
	// murs des maisons : planches de bardage (la couleur peinte du modèle reste, les planches donnent le grain et les
	// joints) ; toits : bardeaux. Repère de chaque face : t horizontal le long de la face, b vers le haut de la face.
	float near_d = ground_detail * (1.0 - smoothstep(25.0, 85.0, dcam));
	float wd = near_d * wall0 * (1.0 - smoothstep(7.5, 9.5, wpos.y)) * step(0.4, wpos.y)
		* (1.0 - clamp(texture(win_tex, UV).r * 1.6 - 0.25, 0.0, 1.0));      // pas sur les vitres
	float roofm = near_d * step(2.2, wpos.y) * smoothstep(0.3, 0.5, wnrm.y);
	vec3 tt = normalize(vec3(wnrm.z, 0.0, -wnrm.x) + vec3(1e-4, 0.0, 0.0));
	vec3 tb = normalize(cross(wnrm, tt));
	vec2 fuv = vec2(dot(wpos, tt), -dot(wpos, tb));
	vec3 fdn = vec3(0.0);
	if (wd > 0.001) {
		vec2 su = fuv * 0.42;
		float sl = dot(texture(siding_c, su).rgb, vec3(0.33)) / max(dot(textureLod(siding_c, vec2(0.5), 12.0).rgb, vec3(0.33)), 0.02);
		c *= mix(1.0, clamp(sl, 0.3, 1.8), wd * 0.75);
		vec3 sn = texture(siding_n, su).rgb * 2.0 - 1.0;
		fdn += (tt * sn.x + tb * sn.y) * wd;
	}
	if (roofm > 0.001) {
		vec2 ru = fuv * 0.5;
		vec3 rl = texture(roof_c, ru).rgb / max(textureLod(roof_c, vec2(0.5), 12.0).rgb, vec3(0.02));
		c *= mix(vec3(1.0), clamp(rl, vec3(0.2), vec3(2.0)), roofm * 0.85);
		vec3 rn = texture(roof_n, ru).rgb * 2.0 - 1.0;
		fdn += (tt * rn.x + tb * rn.y) * roofm;
	}
	// poussière ocre sur le sol (plus marquée le long des bords, là où le vent l'amasse)
	c = mix(c, c * vec3(1.06, 1.0, 0.88) + vec3(0.025, 0.02, 0.01), ground * (1.0 - grass) * (1.0 - wet) * (0.4 + 0.6 * n1(wpos.xz * 0.21)) * (1.0 - 0.55 * road));
	// le bitume reste plus sombre que les trottoirs
	c *= mix(1.0, 0.86, road * ground * (1.0 - grass));
	// murs : coulures de pluie, crasse en bas, traces de suie (la ville a brûlé par endroits)
	float wall = 1.0 - smoothstep(0.25, 0.6, abs(wnrm.y));
	float along = wpos.x * 0.8 + wpos.z * 0.8;
	// (traînées larges : plus fines, on aurait dit des planches de bois)
	float streak = n1(vec2(along * 0.11, wpos.y * 0.02 + n1(vec2(along * 0.03, 0.3)) * 0.4));
	float soot = smoothstep(0.55, 0.8, n1(wpos.xz * 0.02 + vec2(0.0, wpos.y * 0.03)));
	float grime = 1.0 - smoothstep(0.0, 1.6, wpos.y);
	c *= mix(1.0, mix(0.97, 0.76, streak) * mix(1.0, 0.72, grime) * mix(1.0, 0.5, soot), wall);
	// flaques : sur le sol plat, pas sur l'herbe
	float pn = n1(wpos.xz * 0.035) * 0.7 + n1(wpos.xz * 0.11) * 0.3;
	float puddle = smoothstep(0.56, 0.6, pn) * ground * wet * (1.0 - grass);
	float damp = wet * mix(0.55, 1.0, up);
	c *= mix(1.0, 0.62, damp * (1.0 - grass * 0.5));
	c *= mix(1.0, 0.55, puddle);
	float rough = mix(0.88, mix(0.58, 0.4, ground), damp);
	rough = mix(rough, 0.9, grass * 0.7);
	// vitres : verre lisse qui reflète, et une sur trois allumée de l'intérieur
	vec2 wv = texture(win_tex, UV).rg;
	float wm = clamp(wv.r * 1.6 - 0.25, 0.0, 1.0) * wall;
	vec3 glow = vec3(0.0);
	if (wm > 0.0) {
		float id = wv.g / max(wv.r, 0.02);
		float hh = fract(sin(dot(floor(wpos.xz / 23.0), vec2(41.3, 289.1)) + id * 91.7) * 43758.5453);
		float lit = step(hh, 0.34) * step(hh / 0.34, lights_on);
		float tv = step(0.86, fract(hh * 17.3));
		vec3 col = mix(vec3(1.0, 0.62, 0.32), vec3(0.45, 0.62, 1.0), tv);
		float fl = mix(1.0, 0.55 + 0.45 * sin(TIME * 6.0 + hh * 40.0) * sin(TIME * 2.1 + hh * 9.0), tv);
		glow = col * (0.3 + lum * 1.4) * lit * fl * wm * mix(1.0, 1.9, fract(hh * 5.1));
		c = mix(c, c * 0.5, wm);
		rough = mix(rough, 0.06, wm);
	}
	ROUGHNESS = mix(rough, 0.03, puddle);
	SPECULAR = mix(0.5, 0.65, damp);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// PC léger : sans reflets d'écran, tout le sol mouillé renvoyait le ciel et ressemblait à de la neige ;
	// on garde le miroir des flaques mais le bitume reste sombre et mat.
	c *= mix(1.0, 0.82, wet);
	ROUGHNESS = mix(max(rough, 0.72), 0.12, puddle);
	SPECULAR = mix(0.22, 0.45, puddle);
#endif
	ALBEDO = c;
	EMISSION = glow;
	METALLIC = 0.0;
	// relief : grain du bitume, et les ondes de pluie dans les flaques
	vec2 g = vec2(n1(wpos.xz * 0.9) - n1(wpos.xz * 0.9 + 0.37), n1(wpos.zx * 0.9) - n1(wpos.zx * 0.9 + 0.53)) * 0.22 * detail * ground * (1.0 - puddle);
	g += ripples(wpos.xz, TIME) * 0.35 * puddle * rain * detail;
	vec3 nw = normalize(wnrm + vec3(g.x, 0.0, g.y));
	// relief de la matière du sol (projetée d'en haut : u = x, v = z)
	vec3 tn = dn * 2.0 - 1.0;
	nw = normalize(nw + vec3(tn.x, 0.0, -tn.y) * 0.9 * (1.0 - puddle) + fdn * 0.9);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
}
