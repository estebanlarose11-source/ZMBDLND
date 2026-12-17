shader_type spatial;
// R2 : les trottoirs et les parcelles (assets/rues/sol.glb, 12 cm au-dessus de la chaussée). À la vraie échelle :
//  - trottoir de 2,8 m en dalles de béton (concrete_pavement, 1,8 m), joints salis, mousse par endroits ;
//  - au-delà, d'après le plan de l'ancienne ville : pelouses à l'abandon (withered_grass, 2 m), allées et cours en béton
//    rainuré (grooved_concrete_driveway, 1,8 m) ;
//  - feuilles mortes (dry_decay_leaves, 2 m) en tas au bord des pelouses et le long des murs.
// Carte du sol (tools/rues.py) : R = pelouse, G = allée, B = distance au bord de la chaussée (décimètres).

uniform sampler2D map : filter_linear, repeat_disable;
uniform vec4 box = vec4(-110.0, 17.0, 170.0, 222.0);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D walk_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D walk_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D walk_r : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lawn_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lawn_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D drive_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D drive_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float walk_w = 2.8;
uniform float wet = 0.35;
uniform float detail = 1.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float n1(vec2 p) { return texture(noise_tex, p).r; }

vec4 tex2(sampler2D t, vec2 uv, float k) {
	vec2 r = vec2(uv.y * 0.8 - uv.x * 0.6, uv.x * 0.8 + uv.y * 0.6) * 0.73 + 0.37;
	return mix(texture(t, uv), texture(t, r), k);
}

void fragment() {
	vec2 p = wpos.xz;
	vec4 m = texture(map, (p - box.xy) / (box.zw - box.xy));
	float dk = m.b * 25.5;
	float up = smoothstep(0.5, 0.9, wnrm.y);
	float mixk = smoothstep(0.3, 0.7, n1(p * 0.017));
	// trottoir : dalles (pas de rotation, sinon les joints partent en biais)
	float walk = 1.0 - smoothstep(walk_w - 0.15, walk_w + 0.15, dk + (n1(p * 0.4) - 0.5) * 0.25);
	vec2 uw = p / 1.8;
	vec3 c = texture(walk_c, uw).rgb * vec3(0.95, 0.95, 0.96);
	vec3 nrm = texture(walk_n, uw).rgb;
	float rough = mix(0.8, 0.95, texture(walk_r, uw).g);
	// derrière : pelouse ou béton, selon le plan
	float lawn = clamp(m.r * 1.3 - 0.15 + (n1(p * 0.3) - 0.5) * 0.4, 0.0, 1.0) * (1.0 - walk);
	float drive = clamp(m.g * 1.3 - 0.15, 0.0, 1.0) * (1.0 - walk) * (1.0 - lawn);
	vec2 ul = p / 2.0;
	vec3 gc = tex2(lawn_c, ul, mixk).rgb;
	// herbe jaunie par plaques, un peu de terre nue
	gc *= mix(vec3(1.0), vec3(1.12, 1.02, 0.78), smoothstep(0.4, 0.7, n1(p * 0.05)));
	c = mix(c, gc, lawn);
	nrm = mix(nrm, tex2(lawn_n, ul, mixk).rgb, lawn);
	rough = mix(rough, 0.95, lawn);
	vec2 ud = p / 1.8;
	c = mix(c, tex2(drive_c, ud, mixk).rgb * vec3(0.9, 0.9, 0.9), drive);
	nrm = mix(nrm, tex2(drive_n, ud, mixk).rgb, drive);
	// feuilles mortes : en tas au bord des pelouses, contre les bordures du côté trottoir, éparses ailleurs
	float edge = lawn * (1.0 - lawn) * 4.0;
	float lv = smoothstep(0.5, 0.72, n1(p * 0.13 + 2.0)) * (0.25 + edge * 0.7);
	lv = max(lv, smoothstep(0.76, 0.84, n1(p * 0.08 + 9.0)) * 0.5);
	lv = clamp(lv, 0.0, 1.0) * detail * up;
	vec2 ulf = p / 2.0;
	vec3 lc = texture(leaf_c, ulf).rgb;
	lc = mix(vec3(dot(lc, vec3(0.33))), lc, 0.55) * vec3(0.82, 0.78, 0.72);
	c = mix(c, lc, lv * 0.75);
	nrm = mix(nrm, texture(leaf_n, ulf).rgb, lv * 0.9);
	rough = mix(rough, 0.9, lv);
	// crasse et mousse sur les dalles
	float moss = smoothstep(0.62, 0.78, n1(p * 0.07 + 4.0)) * walk * 0.5;
	c = mix(c, c * vec3(0.62, 0.72, 0.5), moss);
	c *= mix(0.84, 1.04, n1(p * 0.029));
	// humide par endroits
	float damp = smoothstep(0.55, 0.7, n1(p * 0.05 + 1.7)) * wet * (1.0 - lawn);
	c *= mix(1.0, 0.75, damp);
	rough = mix(rough, 0.5, damp * 0.5);
	// côtés (12 cm, dans les trous des bâtiments et le long de la chaussée derrière la bordure) : béton sali
	c = mix(c * 0.7, c, up);
	float far = smoothstep(60.0, 160.0, length(wpos - CAMERA_POSITION_WORLD));
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ROUGHNESS = max(rough, 0.7);
	SPECULAR = 0.3;
#endif
	NORMAL_MAP = mix(nrm, vec3(0.5, 0.5, 1.0), far * 0.8);
	NORMAL_MAP_DEPTH = detail;
}
