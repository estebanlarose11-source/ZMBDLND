shader_type sky;
// Ciel du dehors (acte 2, plein jour, demande du propriétaire du 15 décembre 2026 : « en plein jour comme sur l'image ») :
// la photo d'un ciel couvert de fin d'après-midi (Poly Haven « Kloppenheim 07 pure sky », CC0, depuis R2), tournée pour que la trouée
// soit devant à gauche quand on sort du complexe. Sous 9° : plus la photo (ses montagnes du désert) mais une brume chaude
// tirée du ciel juste au-dessus ; nos montagnes et nos forêts s'y découpent. Le soleil est dessiné à partir de la vraie
// lumière (LIGHT0) : il est toujours là où les ombres le disent.
uniform sampler2D pano : filter_linear;
uniform float rot = 0.0;               // tour de la photo (fraction de tour)
uniform float energy = 1.0;
uniform vec3 tint = vec3(1.0);
uniform float clip = 7.0;              // la photo plafonnée (son soleil fait 500 000 : c'est la lumière qui fait le soleil)
uniform vec3 haze : source_color = vec3(0.92, 0.82, 0.62);
uniform float haze_mix = 0.45;
uniform float horizon = 0.155;         // sin(9°) : sous cette hauteur, la brume
uniform vec3 below : source_color = vec3(0.34, 0.32, 0.28);
uniform vec3 mie : source_color = vec3(1.0, 0.68, 0.38);
uniform float mie_k = 1.0;
uniform float disc = 1.0;
uniform float sat = 0.6;               // ciel moins saturé (le bleu de la photo, multiplié, devenait outremer)
uniform float soft = 3.0;              // plafond doux de la luminosité du ciel

vec3 pano_at(vec3 d) {
	vec2 uv = vec2(fract(atan(d.x, -d.z) / 6.2831853 + 0.5 + rot), acos(clamp(d.y, -1.0, 1.0)) / 3.1415927);
	return min(texture(pano, uv).rgb, vec3(clip));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 c = pano_at(d) * tint;
	c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, sat);
	float sg = LIGHT0_ENABLED ? max(dot(d, LIGHT0_DIRECTION), 0.0) : 0.0;
	// la brume de l'horizon : le ciel pris à 10°, réchauffé, qui s'éclaircit vers le bas
	vec3 hd = normalize(vec3(d.x, 0.0, d.z) + vec3(0.0, 0.176, 0.0) * max(length(d.xz), 0.001));
	vec3 hz = pano_at(hd) * tint;
	// brume dorée du côté du soleil, gris bleuté de l'autre côté
	vec3 hcol = mix(vec3(0.72, 0.78, 0.86), haze, smoothstep(0.0, 0.9, sg));
	hz = mix(hz, hcol * dot(hz, vec3(0.3, 0.5, 0.2)) * 1.5, haze_mix);
	// voile de brume qui monte haut dans le ciel (le bleu ne devient franc qu'au-dessus de 40°)
	c = mix(hz, c, mix(0.45, 1.0, smoothstep(horizon, 0.7, d.y)));
	float k = smoothstep(horizon - 0.05, horizon + 0.04, d.y);
	c = mix(hz * (1.0 + 0.35 * (1.0 - smoothstep(-0.02, horizon, d.y))), c, k);
	// sous l'horizon (ce qui dépasse sous le terrain, et la lumière renvoyée par le sol)
	c = mix(below * dot(hz, vec3(0.33)) * 1.4, c, smoothstep(-0.12, 0.0, d.y));
	if (LIGHT0_ENABLED) {
		float cs = dot(d, LIGHT0_DIRECTION);
		float g = max(cs, 0.0);
		// halo (diffusion par la brume) puis le disque
		c += mie * LIGHT0_COLOR * mie_k * (pow(g, 8.0) * 0.12 + pow(g, 64.0) * 0.5 + pow(g, 900.0) * 4.0);
		float r = max(LIGHT0_SIZE * 0.5, 0.0045);
		float a = acos(clamp(cs, -1.0, 1.0));
		if (!AT_CUBEMAP_PASS) {
			c += LIGHT0_COLOR * LIGHT0_ENERGY * disc * 40.0 * (1.0 - smoothstep(r * 0.85, r * 1.1, a));
		}
	}
	// autour du soleil, la photo est très lumineuse : adoucie (sinon tout le côté du soleil devient blanc)
	c = c / (1.0 + c / soft);
	COLOR = c * energy;
}
