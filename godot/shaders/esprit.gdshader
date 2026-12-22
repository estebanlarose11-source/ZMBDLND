shader_type spatial;
// Un esprit : à demi transparent, bordé de lumière, la robe qui ondule ; il se défait en fumée quand il meurt.
render_mode blend_mix, depth_draw_always, cull_back, specular_disabled, shadows_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform vec4 teinte : source_color = vec4(0.45, 0.85, 1.0, 1.0);
uniform float bas = 0.0;        // ses pieds (monde)
uniform float haut = 2.0;       // sa taille
uniform float eclaire = 0.0;    // pris dans la lampe : il devient solide
uniform float touche = 0.0;
uniform float fond = 0.0;       // 0 entier, 1 parti
varying vec3 mp;
varying float h;
void vertex() {
	mp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	h = clamp((mp.y - bas) / haut, 0.0, 1.0);
	float k = (1.0 - h) * (1.0 - h) * 0.16;
	vec3 o = vec3(sin(TIME * 2.6 + mp.y * 4.0 + mp.x * 1.7), 0.0, cos(TIME * 2.1 + mp.y * 3.4 + mp.z * 1.9)) * k;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * o;
}
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float l = dot(c, vec3(0.3, 0.6, 0.1));
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float n = texture(bruit, mp.xy * 0.45 + vec2(mp.z * 0.45, -TIME * 0.12)).r;
	float n2 = texture(bruit, mp.zy * 1.1 + vec2(mp.x, -TIME * 0.05)).r;
	float voile = smoothstep(0.02, 0.38, h + (n - 0.5) * 0.35);
	float part = smoothstep(fond * 1.25 - 0.2, fond * 1.25, n2 * 0.75 + h * 0.25);
	vec3 t = mix(teinte.rgb, vec3(1.0, 0.86, 0.62), eclaire * 0.55);
	// la peinture d'origine va du noir au blanc pur : on la resserre, sinon l'esprit a l'air en miettes
	float g = 0.30 + 0.34 * smoothstep(0.0, 1.0, sqrt(max(l, 0.0)));
	ALBEDO = mix(vec3(g), c, 0.10 + 0.12 * eclaire) * mix(t, vec3(1.0), 0.25 + 0.35 * eclaire);
	EMISSION = t * (g * mix(0.42, 0.16, eclaire) + f * mix(0.42, 0.14, eclaire) + (n - 0.4) * 0.12) + vec3(1.0, 0.5, 0.3) * touche * 0.9 + t * 2.0 * (1.0 - part) * step(0.01, fond);
	ROUGHNESS = 0.9;
	ALPHA = clamp((mix(0.52, 0.94, eclaire) + f * 0.4 + touche * 0.3) * voile * part, 0.0, 1.0);
}
