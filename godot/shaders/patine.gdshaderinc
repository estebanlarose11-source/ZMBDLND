// La vieille peau des façades : taches larges, coulures sous les toits, humidité et saleté au pied des murs, mousse sur les
// toits, grain du crépi de près. Tout se calcule à la place du mur dans le monde : deux murs voisins ne se ressemblent jamais.
uniform sampler2D t_bruit : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_grain : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float vieux = 1.0;
uniform float grain = 1.0;
uniform bool leger = false;         // « PC léger » : moitié moins de lectures d'images

float pt_rampe(float t) {
	t = clamp(t, 0.0, 1.0);
	float c = 0.24;
	if (t < c) return t * t / (2.0 * c * (1.0 - c));
	if (t > 1.0 - c) return 1.0 - (1.0 - t) * (1.0 - t) / (2.0 * c * (1.0 - c));
	return (t - c * 0.5) / (1.0 - c);
}
// la colline du Bois des Pins (relief.gd)
float pt_sol(vec2 p) {
	if (p.x > -76.0 || p.y > 16.5) return 0.0;
	return 2.6 * pt_rampe((16.5 - p.y) / 15.0) + 4.6 * pt_rampe((-14.5 - p.y) / 18.5);
}
void patine(vec3 w, vec3 n, float dist, inout vec3 alb, inout float rug, inout vec3 nn) {
	vec3 a = abs(n);
	bool mur = a.y < 0.35;
	vec2 p = !mur ? w.xz : (a.x > a.z ? w.zy : w.xy);
	float n1 = texture(t_bruit, p * 0.047 + w.xz * 0.013).r;
	float n2 = leger ? n1 : texture(t_bruit, p * 0.19 + vec2(0.37, 0.71)).r;
	float tache = n1 * 0.6 + n2 * 0.4;
	alb *= mix(1.0, mix(0.74, 1.16, tache), vieux);
	if (mur) {
		float haut = w.y - pt_sol(w.xz);
		float n3 = texture(t_bruit, vec2(p.x * 0.83, p.y * 0.045)).r;
		float n5 = leger ? n3 : texture(t_bruit, vec2(p.x * 2.7, p.y * 0.11) + 0.3).r;
		float coule = smoothstep(0.5, 0.78, n3 * 0.65 + n5 * 0.35) * smoothstep(0.25, 0.65, tache);
		alb *= mix(vec3(1.0), vec3(0.6, 0.58, 0.54), coule * 0.7 * vieux);
		float pied = 1.0 - smoothstep(0.05, 0.45 + n3 * 1.5, haut);
		alb *= mix(vec3(1.0), vec3(0.46, 0.47, 0.4), pied * 0.75 * vieux);
		float bas = 1.0 - smoothstep(0.0, 0.16 + n5 * 0.12, haut);
		alb *= 1.0 - bas * 0.45 * vieux;
		rug = mix(rug, min(rug, 0.72), pied * 0.5);
	} else if (n.y > 0.35) {
		float mousse = smoothstep(0.55, 0.8, tache) * smoothstep(0.35, 0.6, texture(t_bruit, p * 0.9).r);
		alb = mix(alb, alb * vec3(0.72, 0.8, 0.45), mousse * 0.8 * vieux);
	}
	float pres = (1.0 - smoothstep(5.0, 15.0, dist)) * grain;
	if (pres > 0.01) {
		vec3 g = texture(t_grain, p * 0.85).rgb * 2.0 - 1.0;
		vec3 t = a.x > a.z && mur ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		vec3 b = mur ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0);
		nn = normalize(n + (t * g.x + b * g.y) * 0.8 * pres);
		alb *= 1.0 + (g.x + g.y) * 0.16 * pres;
	} else nn = n;
}
