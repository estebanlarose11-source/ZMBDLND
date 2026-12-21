shader_type canvas_item;
// Mini-carte ronde : la grille du complexe (1 pixel = 1 case de 1 m), tournée pour que l'avant du joueur soit en haut.

uniform sampler2D map : filter_linear, repeat_disable;
uniform vec2 origin;          // coin de la grille (m)
uniform vec2 size;            // taille de la grille (cases)
uniform vec2 player;          // position du joueur (m)
uniform float yaw;
uniform float radius_m = 30.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 1.0) {
		COLOR = vec4(0.0);
	} else {
		vec2 fwd = vec2(-sin(yaw), -cos(yaw));
		vec2 right = vec2(cos(yaw), -sin(yaw));
		vec2 w = player + right * p.x * radius_m + fwd * (-p.y) * radius_m;
		vec2 uv = (w - origin) / size;
		vec4 m = vec4(0.0);
		if (uv.x >= 0.0 && uv.y >= 0.0 && uv.x <= 1.0 && uv.y <= 1.0) m = texture(map, uv);
		vec3 bg = vec3(0.025, 0.03, 0.035);
		vec3 c = mix(bg, m.rgb, m.a);
		// fondu doux vers le bord, puis un liseré clair
		c *= mix(1.0, 0.55, smoothstep(0.55, 0.97, r));
		float ring = smoothstep(0.93, 0.955, r) * (1.0 - smoothstep(0.985, 1.0, r));
		c = mix(c, vec3(0.82, 0.78, 0.66), ring * 0.85);
		COLOR = vec4(c, 0.86 * (1.0 - smoothstep(0.99, 1.0, r)) + ring * 0.1);
	}
}
