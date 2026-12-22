shader_type spatial;
// Sols des quartiers : herbe, sous-bois, terre et bitume fondus l'un dans l'autre (avant : des bords en marches d'escalier
// de 50 cm). La carte (assets/quartiers_fondu.png, faite par tools/quartiers.py) donne la part de chacun : R herbe,
// V sous-bois, B terre, le reste bitume. Le bord est déplacé par du bruit : une bordure de pelouse n'est jamais droite.
uniform sampler2D carte : filter_linear, repeat_disable;
uniform vec4 zone;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform sampler2D c0 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D c1 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D c2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D c3 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n0 : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n1 : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n2 : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n3 : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 t0 = vec3(1.0);
uniform vec3 t1 = vec3(1.0);
uniform vec3 t2 = vec3(1.0);
uniform vec3 t3 = vec3(1.0);
uniform vec4 ech = vec4(0.5);

varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wp.xz;
	vec2 j = vec2(texture(bruit, p * 0.11).r, texture(bruit, p * 0.11 + 0.37).r) - 0.5;
	j += (vec2(texture(bruit, p * 0.6).r, texture(bruit, p * 0.6 + 0.61).r) - 0.5) * 0.5;
	vec3 m = texture(carte, (p + j * 1.4 - zone.xy) / zone.zw).rgb;
	vec4 w = vec4(m, max(0.0, 1.0 - m.r - m.g - m.b));
	w = pow(w, vec4(3.0));
	w /= max(1e-4, w.x + w.y + w.z + w.w);
	vec2 dx = dFdx(p); vec2 dy = dFdy(p);
	vec3 c = vec3(0.0); vec3 n = vec3(0.0);
	if (w.x > 0.01) { c += w.x * t0 * textureGrad(c0, p * ech.x, dx * ech.x, dy * ech.x).rgb; n += w.x * textureGrad(n0, p * ech.x, dx * ech.x, dy * ech.x).rgb; }
	if (w.y > 0.01) { c += w.y * t1 * textureGrad(c1, p * ech.y, dx * ech.y, dy * ech.y).rgb; n += w.y * textureGrad(n1, p * ech.y, dx * ech.y, dy * ech.y).rgb; }
	if (w.z > 0.01) { c += w.z * t2 * textureGrad(c2, p * ech.z, dx * ech.z, dy * ech.z).rgb; n += w.z * textureGrad(n2, p * ech.z, dx * ech.z, dy * ech.z).rgb; }
	if (w.w > 0.01) { c += w.w * t3 * textureGrad(c3, p * ech.w, dx * ech.w, dy * ech.w).rgb; n += w.w * textureGrad(n3, p * ech.w, dx * ech.w, dy * ech.w).rgb; }
	ALBEDO = c * COLOR.rgb * mix(0.82, 1.1, texture(bruit, p * 0.03).r);
	EMISSION = ALBEDO * 0.10;                 // à l'ombre des maisons, l'herbe reste de l'herbe (elle était noire)
	NORMAL_MAP = n;
	ROUGHNESS = 0.93;
	SPECULAR = 0.25;
}
