shader_type canvas_item;
// Lunette du fusil de précision : tout est noir autour d'un cercle, réticule fin, point rouge au centre,
// bord du verre un peu sombre et bleuté, petit reflet.
uniform float a = 0.0;
uniform float t = 0.0;
uniform vec2 dec = vec2(0.0);      // l'œil n'est jamais pile dans l'axe : le bord noir glisse un peu quand l'arme bouge, le réticule reste vrai

void fragment() {
	vec2 sz = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = (FRAGCOORD.xy - sz * 0.5) / sz.y;   // hauteur de l'écran = 1
	float r = length(p);
	float rb = length(p - dec);
	float R = 0.47;
	float px = 1.0 / sz.y;
	float outside = smoothstep(R - 1.5 * px, R + 1.5 * px, rb);
	float rim = smoothstep(R * 0.62, R, rb);           // le verre s'assombrit vers le bord
	// réticule : fil fin au centre, gros traits vers le bord
	float thin = 1.1 * px;
	float thick = 3.2 * px;
	float lx = abs(p.y) < (abs(p.x) > 0.17 ? thick : thin) ? 1.0 : 0.0;
	float ly = abs(p.x) < (abs(p.y) > 0.17 ? thick : thin) ? 1.0 : 0.0;
	float gap = step(0.012, r);                       // petit vide autour du point
	float ret = max(lx, ly) * gap;
	// graduations sur les fils
	float ticks = 0.0;
	for (int i = 1; i < 6; i++) {
		float d = float(i) * 0.03;
		ticks += (abs(abs(p.x) - d) < 1.2 * px && abs(p.y) < 0.008) ? 1.0 : 0.0;
		ticks += (abs(abs(p.y) - d) < 1.2 * px && abs(p.x) < 0.008 && p.y < 0.0) ? 1.0 : 0.0;
	}
	float dotc = 1.0 - smoothstep(2.0 * px, 3.5 * px, r);
	float glow = exp(-r * r / (0.0004)) * 0.35;
	vec3 col = vec3(0.0);
	float al = max(outside, rim * 0.6);
	al = max(al, clamp(ret + ticks, 0.0, 1.0) * 0.92);
	vec3 red = vec3(1.0, 0.12, 0.08);
	col = mix(col, red, max(dotc, glow));
	al = max(al, max(dotc, glow));
	// reflet bleuté sur le verre (haut gauche)
	float sheen = smoothstep(0.32, 0.0, length(p - vec2(-0.16, -0.17))) * 0.10 * (1.0 - outside);
	col += vec3(0.35, 0.55, 0.8) * sheen;
	al = max(al, sheen);
	COLOR = vec4(col, al * a);
}
