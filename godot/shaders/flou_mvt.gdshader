shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Flou de mouvement (scripts/mouvement.gd) : chaque point est étalé sur le chemin qu'il a parcouru à l'écran pendant l'ouverture de
// l'obturateur. L'arme, ou le véhicule vu de derrière, reste nette : elle bouge avec la caméra.
uniform sampler2D ecran : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 tour = vec3(0.0);        // de combien la caméra a tourné (radians, dans son repère)
uniform vec3 avance = vec3(0.0);      // de combien elle a avancé (mètres, dans son repère)
uniform vec2 demi = vec2(1.0, 0.6);   // tangentes du demi-champ de vision
uniform vec3 bas = vec3(0.0, -1.0, 0.0);
uniform float haut = 1.6;             // hauteur de l'œil au-dessus du sol
uniform vec2 na = vec2(0.7, 1.1);     // ce qui reste net : une capsule de na à nb, de rayon r (l'écran a 1 de haut)
uniform vec2 nb = vec2(0.6, 0.6);
uniform float r = 0.0;
uniform float maxi = 0.05;
uniform int pas = 8;

float net(vec2 uv, float f) {
	if (r <= 0.0) return 0.0;
	vec2 k = vec2(f, 1.0); vec2 p = (uv - na) * k; vec2 d = (nb - na) * k;
	float t = clamp(dot(p, d) / max(dot(d, d), 1e-5), 0.0, 1.0);
	return 1.0 - smoothstep(r * 0.75, r * 1.35, length(p - d * t));
}

void fragment() {
	float f = demi.x / demi.y;
	vec2 s = (SCREEN_UV * 2.0 - 1.0) * vec2(1.0, -1.0);
	vec3 d = vec3(s * demi, -1.0);
	float vers = dot(d, bas);
	float t = vers > 0.0 ? min(haut / max(vers, 1e-3), 20.0) : 20.0;      // le sol, sinon des façades à 20 m
	vec3 p = d * t;
	vec3 q = p + cross(tour, p) + avance;                                  // le même point, vu par la caméra d'avant
	vec2 v = q.z < -0.05 ? ((q.xy / -q.z) / demi - s) * vec2(0.5, -0.5) : vec2(0.0);
	float l = length(v * vec2(f, 1.0));
	v *= min(1.0, maxi * f / max(l, 1e-5)) * (1.0 - net(SCREEN_UV, f));
	vec3 c = textureLod(ecran, SCREEN_UV, 0.0).rgb; float n = 1.0;
	if (length(v / SCREEN_PIXEL_SIZE) > 1.0) {
		float g = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;      // bruit doux : pas de bandes
		for (int i = 0; i < pas; i++) {
			vec2 u = SCREEN_UV + v * ((float(i) + 0.5 + g * 0.8) / float(pas) - 0.5);
			float w = 1.0 - net(u, f);
			c += textureLod(ecran, u, 0.0).rgb * w; n += w;
		}
	}
	COLOR = vec4(c / n, 1.0);
}
