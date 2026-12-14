// Zombies : l'image du propriétaire (devant) et la même image plus sombre (dos), le crâne derrière la tête,
// le relief (normal map), les yeux rouges qui brillent dans le noir. Port du matériau de src/game/puppet.js.
// UV2.x = distance au bord de la région (négatif = hors de la région), UV2.y = 0 devant, 1 dos.
shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 scalp : source_color = vec3(0.2);
uniform float neck_v = 0.2;
uniform float eye_v = 0.18;
uniform float wet = 0.0;   // plus brillant quand il est couvert de sang

varying vec2 zs;

void vertex() {
	zs = UV2;
}

void fragment() {
	if (zs.x < 0.0) discard;
	vec4 t = texture(albedo_tex, UV);
	if (t.a < 0.42) discard;
	vec3 c = t.rgb;
	float back = step(0.5, zs.y);
	if (back > 0.5) {
		float hd = 1.0 - smoothstep(neck_v - 0.02, neck_v, UV.y);
		float lum = dot(c, vec3(0.3, 0.59, 0.11));
		c = mix(c * 0.6, scalp * (0.5 + lum * 1.4), hd * 0.88);
	}
	ALBEDO = c;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.85;
	// peau et tissus mats, un peu de brillance sur les zones rouges (sang)
	float red = clamp((c.r - max(c.g, c.b)) * 3.0, 0.0, 1.0);
	ROUGHNESS = mix(0.82, 0.38, red * 0.7 + wet * 0.3);
	SPECULAR = 0.35;
	// yeux rouges (pixels rouge vif dans le haut de la tête, devant seulement) + un peu de lumière propre
	float eye = (1.0 - back) * smoothstep(0.30, 0.55, c.r - max(c.g, c.b)) * smoothstep(0.45, 0.85, c.r) * step(UV.y, eye_v);
	EMISSION = vec3(1.0, 0.12, 0.06) * eye * 3.5 + c * 0.035;
	BACKLIGHT = vec3(0.04, 0.01, 0.01);
}
