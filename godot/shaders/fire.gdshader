shader_type spatial;
// Flamme (feu de bidon, épave qui brûle) : quad toujours tourné vers la caméra (axe vertical fixe), bruit qui monte.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float seed = 0.0;
uniform float power = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	float h = 1.0 - UV.y;                       // 0 en bas, 1 en haut
	float x = (UV.x - 0.5) * 2.0;
	vec2 q = vec2(UV.x * 0.9 + seed, UV.y * 0.8 + TIME * 1.3);
	float n = texture(noise_tex, q).r * 0.6 + texture(noise_tex, q * 2.1 + vec2(seed * 0.3, TIME * 0.9)).r * 0.4;
	float w = 1.0 - smoothstep(0.15, 1.0, abs(x + (n - 0.5) * 0.5 * h) / (1.0 - h * 0.75));
	float f = clamp(w * (n * 1.9 - h * 1.35 + 0.1), 0.0, 1.0);
	f *= smoothstep(0.0, 0.08, h) * 0.6 + 0.4;
	vec3 col = mix(vec3(0.9, 0.16, 0.02), vec3(1.0, 0.62, 0.18), smoothstep(0.15, 0.7, f));
	col = mix(col, vec3(1.0, 0.92, 0.7), smoothstep(0.75, 1.0, f));
	ALBEDO = col * f * 2.6 * power;
}
