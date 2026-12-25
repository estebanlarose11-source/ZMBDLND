shader_type sky;
// Le ciel de l'aéroport, à toute heure : les vrais nuages d'une photo (Poly Haven « Kloppenheim 07 pure sky ») éclairés par
// nos couleurs, la lueur du soleil (ou de la lune) là où est la vraie lumière, la brume de l'horizon, les étoiles.
uniform sampler2D pano : filter_linear;
uniform vec3 haut : source_color = vec3(0.1, 0.2, 0.4);
uniform vec3 bas : source_color = vec3(0.9, 0.6, 0.4);
uniform vec3 nuage : source_color = vec3(1.0, 0.8, 0.6);
uniform vec3 ombre : source_color = vec3(0.3, 0.3, 0.4);
uniform vec3 lueur : source_color = vec3(1.0, 0.6, 0.3);
uniform float lueur_k = 1.0;
uniform float etoiles = 0.0;
uniform float energie = 1.0;
uniform float disque = 1.0;
float h3(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void sky() {
	vec3 d = normalize(EYEDIR);
	float y = max(d.y, 0.0);
	vec3 c = mix(bas, haut, pow(smoothstep(0.0, 0.62, y), 0.62));
	vec2 uv = vec2(fract(atan(d.x, -d.z) / 6.2831853 + 0.5 + 0.18), acos(clamp(d.y, -1.0, 1.0)) / 3.1415927);
	vec3 p = min(texture(pano, uv).rgb, vec3(6.0));
	float l = dot(p, vec3(0.3, 0.55, 0.15)); float bleu = clamp((p.b - p.r) / max(l, 0.02), 0.0, 1.0);
	float nu = (1.0 - smoothstep(0.12, 0.62, bleu)) * smoothstep(0.03, 0.22, d.y);
	float sg = LIGHT0_ENABLED && LIGHT0_ENERGY > 0.001 ? max(dot(d, LIGHT0_DIRECTION), 0.0) : 0.0;
	vec3 nc = mix(ombre, nuage, clamp(l * 0.85 - 0.15, 0.0, 1.0)); nc += lueur * lueur_k * pow(sg, 6.0) * 0.4;
	float st = 0.0;
	if (etoiles > 0.0 && !AT_CUBEMAP_PASS) {
		vec3 q = floor(d * 260.0); float r = h3(q);
		vec3 f = fract(d * 260.0) - 0.5;
		st = step(0.9965, r) * smoothstep(0.35, 0.0, length(f)) * (0.4 + 2.0 * h3(q + 7.0)) * smoothstep(0.05, 0.4, d.y);
	}
	c += vec3(0.85, 0.92, 1.0) * st * etoiles;
	c = mix(c, nc, nu * 0.82);
	c += lueur * lueur_k * (pow(sg, 5.0) * 0.28 * (1.0 - y) + pow(sg, 60.0) * 0.8 + pow(sg, 700.0) * 3.0);
	if (LIGHT0_ENABLED && LIGHT0_ENERGY > 0.001 && !AT_CUBEMAP_PASS) { float a = acos(clamp(dot(d, LIGHT0_DIRECTION), -1.0, 1.0)); c += LIGHT0_COLOR * disque * (1.0 - smoothstep(0.0055, 0.0068, a)) * (1.0 - nu * 0.7); }
	c = mix(bas * 0.75, c, smoothstep(-0.02, 0.03, d.y)); c = mix(bas * 0.35, c, smoothstep(-0.35, 0.0, d.y));
	COLOR = c * energie;
}
