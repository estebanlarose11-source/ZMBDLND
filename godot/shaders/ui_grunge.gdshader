shader_type canvas_item;
// Cadres usés de l'écran du sac (sac_ecran.gd) : fond sombre un peu tacheté, bord clair éraflé et rongé par endroits,
// coins écornés, rayures fines. size = taille du cadre en pixels ; seed : chaque cadre a ses propres marques.
uniform vec2 size = vec2(400.0, 300.0);
uniform vec4 bg : source_color = vec4(0.06, 0.055, 0.05, 0.82);
uniform vec4 edge : source_color = vec4(0.62, 0.58, 0.52, 0.85);
uniform float border = 2.0;
uniform float seed = 0.0;
uniform float wear = 1.0;

float hash(vec2 p) { return fract(sin(dot(p + seed * 17.13, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1) * 0.3 + noise(p * 4.7) * 0.15; }

void fragment() {
	vec2 q = UV * size;
	float d = min(min(q.x, size.x - q.x), min(q.y, size.y - q.y));     // distance au bord (px)
	// bord rongé : le contour rentre par endroits
	float bite = fbm(q * 0.035) * 5.0 * wear;
	float corner = 0.0;
	vec2 cq = min(q, size - q);
	if (cq.x < 14.0 && cq.y < 14.0) corner = step(cq.x + cq.y, 6.0 + hash(floor(q / size * 2.0)) * 10.0 * wear);
	float inside = step(bite * 0.35, d) * (1.0 - corner);
	// fond : taches, grain
	float stain = fbm(q * 0.008 + 3.0);
	vec3 c = bg.rgb * (0.8 + 0.45 * stain) + (hash(floor(q)) - 0.5) * 0.02;
	// rayures fines en biais
	float sc = step(0.985, noise(vec2(q.x * 0.02 + q.y * 0.05, q.y * 0.002) * 3.0)) * 0.05 * wear;
	c += sc;
	float a = bg.a;
	// le liseré : clair, cassé par le bruit
	float rim = (1.0 - smoothstep(border, border + 1.2, d - bite * 0.35)) * inside;
	float broken = smoothstep(0.32, 0.5, fbm(q * 0.06 + 11.0));
	rim *= mix(1.0, broken, 0.75 * wear);
	c = mix(c, edge.rgb * (0.75 + 0.35 * noise(q * 0.3)), rim * edge.a);
	// ombre intérieure le long du bord
	c *= 0.82 + 0.18 * smoothstep(0.0, 26.0, d);
	COLOR = vec4(c, max(a, rim * edge.a) * inside);
}
