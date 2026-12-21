shader_type canvas_item;
// Écran du sac (sac_ecran.gd) : le jeu derrière, flouté, assombri et un peu désaturé, grain léger.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float dark = 0.55;
uniform float spread = 5.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * spread;
	vec3 c = vec3(0.0);
	float wsum = 0.0;
	for (int i = -3; i <= 3; i++) {
		for (int j = -3; j <= 3; j++) {
			float w = exp(-float(i * i + j * j) / 8.0);
			c += texture(screen_tex, SCREEN_UV + vec2(float(i), float(j)) * px).rgb * w;
			wsum += w;
		}
	}
	c /= wsum;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(l), c, 0.55) * (1.0 - dark);
	vec2 p = UV - 0.5;
	c *= 1.0 - smoothstep(0.35, 0.85, length(p * vec2(1.0, 1.2))) * 0.5;
	c += (hash(UV * 913.0 + fract(TIME * 7.0)) - 0.5) * 0.025;
	COLOR = vec4(c, 1.0);
}
