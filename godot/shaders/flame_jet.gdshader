shader_type spatial;
// Jet du chalumeau : un ruban tourné vers la caméra autour de son axe (du bout du canon vers l'avant), étroit et
// blanc-jaune au départ, qui s'élargit, rougit et se déchire au bout. Bruit qui défile vers l'avant.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float power = 1.0;
uniform float len = 4.5;

void vertex() {
	vec3 S = MODEL_MATRIX[3].xyz;                     // bout du canon
	vec3 D = normalize(MODEL_MATRIX[2].xyz) * -1.0;   // vers l'avant (-Z du nœud)
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	float u = UV.x;                                   // 0 au canon, 1 au bout
	vec3 P = S + D * u * len;
	vec3 side = normalize(cross(D, cam - P));
	float w = mix(0.05, 1.05, pow(u, 0.75));          // largeur (m)
	P += side * (UV.y - 0.5) * w;
	VERTEX = (VIEW_MATRIX * vec4(P, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float u = UV.x;
	float v = (UV.y - 0.5) * 2.0;
	vec2 q = vec2(u * 1.6 - TIME * 3.2, UV.y * 0.9);
	float n = texture(noise_tex, q).r * 0.6 + texture(noise_tex, q * 2.3 + vec2(-TIME * 2.1, 0.37)).r * 0.4;
	float edge = 1.0 - smoothstep(0.35 + 0.4 * n, 1.0, abs(v + (n - 0.5) * 0.6 * u));
	float body = edge * smoothstep(0.0, 0.06, u) * (1.0 - smoothstep(0.55 + 0.35 * n, 1.0, u));
	float f = clamp(body * (n * 1.5 + 0.35 - u * 0.55), 0.0, 1.0);
	vec3 col = mix(vec3(0.85, 0.16, 0.02), vec3(1.0, 0.58, 0.16), smoothstep(0.12, 0.6, f));
	col = mix(col, vec3(1.0, 0.86, 0.55), smoothstep(0.8, 1.0, f) * (1.0 - u));
	ALBEDO = col * f * 0.9 * power;
}
