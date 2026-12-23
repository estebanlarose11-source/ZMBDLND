shader_type spatial;
// Peinture des avions : la couleur d'origine du modèle (vitres, moteurs, pneus) et, sur les parties blanches, la livrée
// d'une compagnie inventée (dérive, bande, ventre, moteurs), les rivets, la crasse et les coulures.
render_mode cull_back;
uniform sampler2D base : source_color, filter_nearest;
uniform vec4 teinte : source_color = vec4(1.0);
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform vec3 c1 : source_color = vec3(0.05, 0.2, 0.35);
uniform vec3 c2 : source_color = vec3(0.75, 0.55, 0.15);
uniform vec3 fond : source_color = vec3(0.86, 0.87, 0.86);
uniform vec4 mes = vec4(18.8, 3.25, 2.05, 5.6);    // demi-longueur, axe du fuselage, rayon, hauteur où commence la dérive
uniform int genre = 0;
uniform float sale = 0.5;
uniform mat4 place = mat4(1.0);          // du maillage au modèle entier (nez vers +z)
varying vec3 p; varying vec3 nn;
void vertex() { p = (place * vec4(VERTEX, 1.0)).xyz; nn = NORMAL; }
void fragment() {
	vec3 b = texture(base, UV).rgb * teinte.rgb;
	float bl = step(0.55, min(b.r, min(b.g, b.b)));     // partie blanche = peinture
	float t = p.z / mes.x;                                // -1 = queue, 1 = nez
	float h = (p.y - mes.y) / mes.z;                      // -1 = ventre, 1 = dos
	bool fus = abs(p.x) < mes.z * 1.12 && p.y < mes.w;
	bool der = p.y > mes.w - 0.2 && abs(p.x) < 0.9 && t < -0.4;
	vec3 col = fond;
	if (genre == 0) {                                      // bande qui remonte vers la queue
		float y = h + 0.15 - smoothstep(0.35, -0.95, t) * 1.7;
		if (fus) { col = mix(col, c1, step(y, -0.35)); col = mix(col, c2, step(abs(y + 0.28), 0.07)); }
		if (der) { col = c1; col = mix(col, c2, step(abs(p.y - mes.w - 1.4 - (t + 0.85) * 6.0), 0.45)); }
	} else if (genre == 1) {                                // queue entière, ventre gris
		if (fus) { col = mix(col, vec3(0.55, 0.57, 0.6), step(h, -0.42)); col = mix(col, c1, step(t + h * 0.12, -0.55)); col = mix(col, c2, step(abs(t + h * 0.12 + 0.535), 0.015)); }
		if (der) { float r = length(vec2((t + 0.86) * mes.x, p.y - mes.w - 2.3)); col = mix(c1, c2, step(r, 1.25)); col = mix(col, c1, step(length(vec2((t + 0.86) * mes.x - 0.5, p.y - mes.w - 2.6)), 1.0)); }
	} else if (genre == 2) {                                // deux filets sous les hublots, nez peint
		if (fus) { col = mix(col, c1, step(abs(h + 0.12), 0.09)); col = mix(col, c2, step(abs(h + 0.3), 0.05)); col = mix(col, c1, step(0.86, t + h * 0.05)); }
		if (der) { col = mix(c1, fond, step(0.5, fract((p.y + p.z * 0.6) * 0.55))); }
	} else {                                                // cargo : gris mat
		col = mix(fond, fond * 0.8, step(h, -0.2)); if (der) col = c1;
	}
	if (abs(p.x) > mes.z * 1.2 && !der) { col = mix(vec3(0.62, 0.64, 0.65), fond, 0.25); if (p.y < mes.y - 0.1 && t > 0.0) col = mix(c1, col, 0.15); }
	float d1 = texture(bruit, p.zy * vec2(0.05, 0.16) + 0.1).r; float d2 = texture(bruit, p.xz * 0.21).r; float d3 = texture(bruit, p.zy * vec2(0.9, 0.09)).r;
	// rivets : lignes de tôle fines tous les 1,6 m
	float l = abs(fract(p.z / 1.6) - 0.5) * 1.6; float fw = fwidth(p.z) * 1.2 + 0.008;
	float ligne = (1.0 - smoothstep(0.004, 0.004 + fw, 0.8 - l)) * clamp(0.02 / fw, 0.0, 1.0);
	float cras = clamp(smoothstep(0.42, 0.85, d1) * 0.55 + smoothstep(0.5, 0.9, d3) * 0.45 * step(h, 0.6) + max(0.0, -h) * 0.22 * d2, 0.0, 1.0) * sale;
	col = mix(col, col * vec3(0.5, 0.46, 0.38), cras); col *= 1.0 - ligne * 0.35;
	vec3 autre = b; autre = mix(autre, autre * vec3(0.72, 0.68, 0.6), sale * 0.5 * d2);
	ALBEDO = mix(autre, col, bl);
	bool vit = b.r < 0.12 && b.g < 0.12 && b.b < 0.14;
	ROUGHNESS = vit ? 0.12 : mix(0.38, 0.8, clamp(cras + d2 * 0.3, 0.0, 1.0));
	METALLIC = 0.0; SPECULAR = 0.5;
}
