shader_type spatial;
// Le sol de l'aéroport : dalles de béton (joints, taches d'huile), bitume des pistes (traces de gomme), herbe sèche.
// « plan » : une image de l'aéroport vu d'en haut (1 point par mètre) — rouge = bitume, vert = herbe, bleu = usure.
render_mode cull_back;
uniform sampler2D plan : filter_linear_mipmap;
uniform vec4 cadre;                  // x0, z0, largeur, longueur
uniform sampler2D beton_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D beton_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bitume_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bitume_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D herbe_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D herbe_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float humide = 0.0;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; TANGENT = vec3(1, 0, 0); BINORMAL = vec3(0, 0, 1); }
vec3 deux(sampler2D t, vec2 u, float k) {          // deux tailles mélangées : le motif ne se répète pas à l'œil
	vec3 a = texture(t, u).rgb; vec3 b = texture(t, u * 0.273 + vec2(0.37, 0.11)).rgb;
	return mix(a, b, k);
}
void fragment() {
	vec2 u = w.xz;
	vec3 m = texture(plan, (u - cadre.xy) / cadre.zw).rgb;
	float n1 = texture(bruit, u / 210.0).r; float n2 = texture(bruit, u / 37.0 + 0.3).r; float n3 = texture(bruit, u / 9.0).r;
	float lim = (n3 - 0.5) * 0.5;
	float bi = smoothstep(0.42, 0.58, m.r + lim * 0.15), he = smoothstep(0.35, 0.65, m.g + lim);
	// béton : dalles de 7,5 m, chacune sa teinte, joints au goudron
	vec2 q = u / 7.5; vec2 c = floor(q); vec2 f = abs(fract(q) - 0.5);
	float d = (0.5 - max(f.x, f.y)) * 7.5;
	float lw = max(0.012, (fwidth(w.x) + fwidth(w.z)) * 0.5);
	float joint = (1.0 - smoothstep(0.018, 0.018 + lw, d)) * clamp(0.035 / lw, 0.0, 1.0);
	float dal = fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453);
	float loin = smoothstep(12.0, 60.0, -VERTEX.z);
	vec3 bc = deux(beton_c, u / 3.2, 0.35 + 0.4 * loin) * mix(0.86, 1.06, dal) * vec3(0.8, 0.81, 0.82);
	float tache = smoothstep(0.56, 0.8, n2) * 0.38 + smoothstep(0.62, 0.85, n3) * 0.22;
	bc *= 1.0 - tache * (0.4 + m.b); bc = mix(bc, vec3(0.05, 0.048, 0.045), joint * 0.72);
	vec3 tc = deux(bitume_c, u / 3.6, 0.35 + 0.4 * loin) * mix(0.75, 1.15, n1) * 0.92;
	tc *= 1.0 - m.b * 0.45 * (0.6 + 0.4 * n3);          // gomme des atterrissages
	vec3 hc = deux(herbe_c, u / 4.0, 0.45) * mix(0.62, 1.05, n1) * mix(vec3(0.92, 0.9, 0.7), vec3(0.75, 0.86, 0.6), n2);
	vec3 col = mix(mix(bc, tc, bi), hc, he);
	vec3 nb = texture(beton_n, u / 3.2).rgb; vec3 nt = texture(bitume_n, u / 3.6).rgb; vec3 nh = texture(herbe_n, u / 4.0).rgb;
	NORMAL_MAP = mix(mix(nb, nt, bi), nh, he); NORMAL_MAP_DEPTH = mix(0.8, 0.15, loin);
	float flaque = smoothstep(0.6, 0.66, n1 * 0.6 + n2 * 0.4) * humide * (1.0 - he);
	ALBEDO = col * (1.0 - 0.45 * flaque);
	ROUGHNESS = mix(mix(0.86, 0.9, bi), 1.0, he) * (1.0 - 0.82 * flaque);
	NORMAL_MAP_DEPTH *= 1.0 - flaque;
	SPECULAR = 0.4;
}
