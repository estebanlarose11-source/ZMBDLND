shader_type spatial;
// Vitres des maisons (R2 c). Couleur des sommets : r = numéro de la fenêtre (0..1), g = cassée, b = rideau.
// Verre sombre qui reflète le ciel, poussière et coulures, rideau derrière, éclats restés dans le cadre quand la vitre
// est cassée (derrière : le noir de la pièce) ; quelques fenêtres s'allument quand le courant revient (lights_on).
render_mode cull_back;
#include "res://shaders/vitres.gdshaderinc"
varying flat int v_casse;
varying vec3 v_lieu;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float lights_on = 0.0;

varying vec3 vc;

float h1(float x) { return fract(sin(x * 91.7 + 3.1) * 43758.5453); }

void vertex() {
	vc = COLOR.rgb;
	v_lieu = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_casse = vitre_sommet(v_lieu);
}

void fragment() {
	vec2 uv = UV;
	float id = vc.r;
	float nz = texture(noise_tex, uv * vec2(0.7, 0.9) + id * 7.0).r;
	// la pièce derrière : sombre, un peu plus claire vers le haut (lumière du jour qui entre)
	vec3 room = vec3(0.035, 0.034, 0.032) * (0.6 + 0.8 * uv.y) * (0.7 + 0.6 * h1(id * 13.0));
	// rideau : voilage clair ou tissu, plissé, tiré d'un côté ou des deux
	float curtain = 0.0;
	vec3 ccol = vec3(0.0);
	if (vc.b > 0.5) {
		float side = h1(id * 5.0);
		float open_w = 0.15 + 0.35 * h1(id * 11.0);
		float cov = side < 0.5 ? step(open_w, uv.x) : step(uv.x, 1.0 - open_w);
		if (side > 0.8) cov = step(abs(uv.x - 0.5), 0.5 - open_w * 0.6) < 0.5 ? 1.0 : 0.0;
		float pleat = 0.85 + 0.15 * sin(uv.x * 40.0 + nz * 4.0) * clamp(1.0 - fwidth(uv.x * 40.0) * 0.7, 0.0, 1.0);
		float k = h1(id * 17.0);
		ccol = (k < 0.5 ? vec3(0.62, 0.6, 0.55) : (k < 0.75 ? vec3(0.42, 0.33, 0.25) : vec3(0.36, 0.4, 0.42))) * pleat;
		curtain = cov;
	}
	vec3 behind = mix(room, ccol * 0.35, curtain);
	// verre : sale, coulures verticales, plus sale en bas
	float dirt = smoothstep(0.35, 0.9, nz) * 0.5 + (1.0 - uv.y) * 0.25 + smoothstep(0.6, 0.95, texture(noise_tex, vec2(uv.x * 4.0 + id, uv.y * 0.3)).r) * 0.3;
	dirt = clamp(dirt, 0.0, 1.0);
	vec3 alb = behind + vec3(0.11, 0.105, 0.095) * dirt;
	float rough = mix(0.04, 0.55, dirt);
	float spec = 0.55;
	// vitre cassée : un trou au milieu, des éclats pointus restés dans le cadre
	if (vc.g > 0.5) {
		vec2 c = uv - vec2(0.45 + 0.2 * h1(id * 23.0), 0.5 + 0.2 * h1(id * 29.0));
		float a = atan(c.y, c.x);
		float r = length(c * vec2(1.0, 0.85));
		float jag = 0.28 + 0.16 * h1(floor(a * 2.6) + id * 31.0) + 0.06 * sin(a * 23.0);
		if (r < jag) {
			alb = room * 0.6;
			rough = 1.0;
			spec = 0.0;
		} else {
			// fissures en étoile autour du trou
			float crack = smoothstep(0.985, 1.0, abs(sin(a * 9.0 + id * 40.0))) * smoothstep(jag + 0.25, jag, r);
			alb += vec3(0.25) * crack;
			rough = max(rough, crack);
		}
	}
	if (vitre_tombee(v_casse, v_lieu)) {          // cassée en jeu : le noir de la pièce derrière les éclats
		alb = mix(room, ccol * 0.3, curtain * 0.7);
		rough = 1.0; spec = 0.0;
	} else if (v_casse >= 0) alb += vec3(0.05, 0.06, 0.065);
	ALBEDO = alb;
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = 0.0;
	// lumière chaude derrière quelques fenêtres quand le courant revient
	float lit = step(h1(id * 41.0), 0.14) * lights_on;
	EMISSION = lit * mix(vec3(1.0, 0.72, 0.42), ccol * 1.6 + vec3(0.15, 0.1, 0.05), curtain) * (0.75 + 0.25 * uv.y) * 0.45;
}
