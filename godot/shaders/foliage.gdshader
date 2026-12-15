shader_type spatial;
// Feuillage des sapins et des pins du dehors (cartes d'aiguilles, modèles Sketchfab CC BY) : transparence découpée,
// deux faces, léger balancement au vent (le modèle fait 1 m de haut : le haut bouge, le pied non), le soleil bas
// passe à travers les aiguilles (BACKLIGHT), chaque arbre un peu différent (teinte tirée de sa position).
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_normal = true;
uniform vec4 tint : source_color = vec4(1.0);
uniform float alpha_cut = 0.42;
uniform float wind = 1.0;
uniform float translucency = 0.55;
uniform float fade_far = 0.0;   // fougères, buissons : rentrent dans le sol au loin (0 = jamais)

varying float vvar;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	vvar = h;
	float k = clamp(VERTEX.y, 0.0, 1.0);
	k *= k;
	float t = TIME * 0.7 + h * 6.2832;
	VERTEX.x += (sin(t) * 0.010 + sin(t * 2.3 + 1.7) * 0.004) * k * wind;
	VERTEX.z += (cos(t * 0.83) * 0.008) * k * wind;
	// les bouts de branches frémissent
	float r = length(VERTEX.xz);
	VERTEX.y += sin(TIME * 2.9 + VERTEX.y * 37.0 + h * 11.0) * 0.0025 * r * wind;
	if (fade_far > 0.0) {
		float d = distance(o, (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
		VERTEX *= 1.0 - smoothstep(fade_far * 0.7, fade_far, d);
	}
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	vec3 col = c.rgb * tint.rgb * mix(0.78, 1.12, vvar);
	// un peu plus sombre au cœur et en bas de l'arbre (les aiguilles du dedans sont à l'ombre)
	ALBEDO = col;
	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 0.7;
	}
	ROUGHNESS = 0.82;
	SPECULAR = 0.28;
	BACKLIGHT = col * translucency;
}
