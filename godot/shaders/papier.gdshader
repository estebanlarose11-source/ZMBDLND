shader_type spatial;
// R2 : papiers au sol (atlas tools/papiers.py, 4 × 2 feuilles) ; INSTANCE_CUSTOM.r = numéro de la feuille,
// .g = froissé (relief), .b = sali / mouillé.
render_mode cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
varying vec3 cust;

void vertex() {
	cust = INSTANCE_CUSTOM.rgb;
	// la feuille n'est pas plate : un pli, des coins relevés
	float fold = sin(UV.x * 3.14159) * 0.0;
	VERTEX.y += (abs(UV.x - 0.5) + abs(UV.y - 0.5)) * 0.035 * cust.g + sin(UV.x * 9.0 + cust.r) * 0.006 * cust.g + fold;
}

void fragment() {
	float k = floor(cust.r + 0.5);
	vec2 cell = vec2(mod(k, 4.0), floor(k / 4.0));
	vec4 t = texture(atlas, (cell + UV) / vec2(4.0, 2.0));
	if (t.a < 0.5) discard;
	vec3 c = t.rgb * mix(1.0, 0.62, cust.b);
	ALBEDO = c * 0.9;
	ROUGHNESS = mix(0.85, 0.45, cust.b);
	// pli au milieu
	NORMAL_MAP = vec3(0.5 + sin(UV.x * 18.0 + cust.r * 3.0) * 0.08 * cust.g, 0.5, 1.0);
}
