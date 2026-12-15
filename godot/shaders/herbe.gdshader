shader_type spatial;
// Herbes hautes du dehors (acte 2 en plein jour) : des cartes de touffes (assets/nature/herbe_col.webp, 4 rangées,
// touffes Poly Haven CC0 rendues dans Blender, tools/blender/nature/sol.py), posées en croix par milliers (MultiMesh).
//  - INSTANCE_CUSTOM.r = rangée de l'image (0, 1, 2, 3 divisé par 4), .g = couleur (0 = vert, 1 = paille) ;
//  - le vent couche le haut des tiges par vagues qui traversent la pelouse ;
//  - au loin elles rentrent dans le sol (pas de coupure nette au bout de la distance d'affichage) ;
//  - lumière : normales tournées vers le ciel (une touffe n'a pas de face), le soleil bas passe à travers (BACKLIGHT).
render_mode cull_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 green : source_color = vec4(0.78, 0.82, 0.6, 1.0);
uniform vec4 straw : source_color = vec4(0.94, 0.86, 0.7, 1.0);
uniform float alpha_cut = 0.4;
uniform float wind = 1.0;
uniform float fade_far = 70.0;
uniform float translucency = 0.6;

varying float vvar;
varying float vtop;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float row = floor(INSTANCE_CUSTOM.r * 4.0 + 0.5);
	vvar = INSTANCE_CUSTOM.g;
	vtop = 1.0 - UV.y;
	UV.y = (row + UV.y) * 0.25;
	// rentre dans le sol au loin
	float d = distance(o, (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	float f = 1.0 - smoothstep(fade_far * 0.6, fade_far, d);
	VERTEX.y *= f;
	// vent : vagues qui passent (phase tirée de la position dans le monde), plus fort en haut des tiges
	float k = vtop * vtop;
	float t = TIME * 1.3 - dot(o.xz, vec2(0.11, 0.07));
	float g = sin(t) * 0.6 + sin(t * 2.7 + o.x) * 0.25 + 0.35;
	vec3 wdir = (inverse(MODEL_MATRIX) * vec4(0.8, 0.0, 0.6, 0.0)).xyz;
	VERTEX += wdir * g * k * 0.09 * wind;
	VERTEX.y -= abs(g) * k * 0.02 * wind;
}

void fragment() {
	vec4 c = texture(atlas, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	vec3 col = c.rgb * mix(green.rgb, straw.rgb, vvar);
	// le pied des touffes est à l'ombre des tiges
	col *= mix(0.45, 1.0, smoothstep(0.0, 0.55, vtop));
	ALBEDO = col;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(mix(NORMAL * (FRONT_FACING ? 1.0 : -1.0), up, 0.7));
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
	BACKLIGHT = col * translucency;
}
