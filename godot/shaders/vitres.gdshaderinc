// Vitres cassées (vitres.gd) : une image de 256 x 2 points, une colonne par vitre (coin bas, coin haut) ; les sommets de
// la vitre se reconnaissent à leur place, et il n'en reste que des éclats pointus dans le cadre.
global uniform sampler2D vitres_tex : filter_nearest, repeat_disable;
global uniform int vitres_n;

int vitre_sommet(vec3 w) {
	for (int i = 0; i < vitres_n; i++) {
		vec3 a = texelFetch(vitres_tex, ivec2(i, 0), 0).xyz;
		vec3 b = texelFetch(vitres_tex, ivec2(i, 1), 0).xyz;
		if (all(greaterThan(w, a - 0.012)) && all(lessThan(w, b + 0.012))) return i;
	}
	return -1;
}
float v_h(float x) { return fract(sin(x * 127.1 + 11.7) * 43758.5453); }
float v_dent(float s, float g, float larg, float haut) {
	float k = s / larg + v_h(g) * 5.0;
	float i = floor(k);
	float f = fract(k);
	float p = 0.2 + 0.6 * v_h(i + g * 3.1);
	return (f < p ? f / p : (1.0 - f) / (1.0 - p)) * haut * (0.15 + 0.85 * v_h(i * 1.7 + g));
}
// vrai : ce point de la vitre est tombé
bool vitre_tombee(int v_casse, vec3 v_lieu) {
	if (v_casse < 0) return false;
	vec3 a = texelFetch(vitres_tex, ivec2(v_casse, 0), 0).xyz;
	vec3 b = texelFetch(vitres_tex, ivec2(v_casse, 1), 0).xyz;
	bool lx = b.x - a.x > b.z - a.z;
	float s = lx ? v_lieu.x - a.x : v_lieu.z - a.z;
	float l = lx ? b.x - a.x : b.z - a.z;
	float y = v_lieu.y - a.y;
	float h = b.y - a.y;
	float g = floor(a.x * 7.0) + floor(a.z * 13.0);
	float k = min(l, h) * 0.32;
	if (y < v_dent(s, g, 0.24, k)) return false;
	if (h - y < v_dent(s, g + 5.0, 0.31, k * 1.25)) return false;
	if (s < v_dent(y, g + 9.0, 0.27, k * 0.8)) return false;
	if (l - s < v_dent(y, g + 13.0, 0.29, k * 0.8)) return false;
	return true;
}
