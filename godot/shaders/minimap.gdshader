shader_type canvas_item;
// Mini-carte rectangulaire aux coins ronds, vue légèrement couchée (le haut est plus loin) : l'avant du joueur est en
// haut, le joueur un peu sous le milieu. hud.gd (_paint_map) fait le même calcul pour les repères.

uniform sampler2D map : filter_linear_mipmap, repeat_disable;
uniform vec2 origin;          // coin de la grille (m)
uniform vec2 size;            // taille de la grille (cases)
uniform vec2 player;          // position du joueur (m)
uniform float yaw;
uniform float radius_m = 30.0; // mètres du joueur vers le haut pour une demi-hauteur
uniform vec2 px = vec2(330.0, 200.0);
uniform float cy = 0.64;       // hauteur du joueur dans le cadre
uniform float tilt = 0.24;
uniform float hurt = 0.0;

float rrect(vec2 p, vec2 h, float r) {
	vec2 q = abs(p) - h + r;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 s = vec2((UV.x - 0.5) * 2.0 * px.x / px.y, (cy - UV.y) * 2.0);
	float k = 1.0 / (1.0 - tilt * s.y);
	vec2 fwd = vec2(-sin(yaw), -cos(yaw));
	vec2 right = vec2(cos(yaw), -sin(yaw));
	vec2 w = player + (right * s.x + fwd * s.y) * k * radius_m;
	vec2 uv = (w - origin) / size;
	vec4 m = vec4(0.0);
	if (uv.x >= 0.0 && uv.y >= 0.0 && uv.x <= 1.0 && uv.y <= 1.0) m = texture(map, uv);
	vec3 bg = vec3(0.03, 0.036, 0.045);
	vec3 c = mix(bg, m.rgb * vec3(0.94, 0.97, 1.02), m.a);
	c *= mix(1.0, 0.62, smoothstep(0.35, 1.0, UV.y < cy ? (cy - UV.y) / cy : 0.0));   // le lointain s'assombrit
	float d = rrect((UV - 0.5) * px, px * 0.5 - 1.0, 14.0);
	c *= mix(0.6, 1.0, smoothstep(0.0, 26.0, -d));                                       // bords fondus
	float line = 1.0 - smoothstep(0.7, 1.9, abs(d + 1.4));
	c = mix(c, mix(vec3(0.9, 0.92, 0.95), vec3(0.95, 0.2, 0.12), hurt), line * 0.55);
	COLOR = vec4(c, 0.92 * (1.0 - smoothstep(-0.8, 0.6, d)));
}
