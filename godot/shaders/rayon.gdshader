// R2 f : rayon de lumière dans l'air poussiéreux (jour entre des planches, sous une porte condamnée…).
// Une boîte allongée, ajoutée à l'image : douce sur les bords, qui s'éteint en s'éloignant de la fente,
// grains de poussière qui passent lentement, invisible quand la caméra est dedans.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 col : source_color = vec4(0.82, 0.86, 0.95, 1.0);
uniform float energy = 0.12;
uniform vec3 size = vec3(1.0, 0.06, 3.0);
uniform sampler2D noise : hint_default_white, repeat_enable, filter_linear_mipmap;

varying vec3 lp;
varying vec3 wp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = clamp(0.5 - lp.z / size.z, 0.0, 1.0);          // 0 à la fente, 1 au bout
	float along = smoothstep(0.0, 0.06, t) * pow(1.0 - t, 1.7);
	float facing = abs(dot(NORMAL, VIEW));
	float ex = 1.0 - smoothstep(0.55, 1.0, abs(lp.x) / (size.x * 0.5));
	float ey = 1.0 - smoothstep(0.35, 1.0, abs(lp.y) / (size.y * 0.5));
	// fondu sur les bords de la face (pas dans l'axe de la face elle-même, qui est toujours au bord)
	float edge = abs(ln.x) > 0.5 ? ey : (abs(ln.y) > 0.5 ? ex : ex * ey);
	float d = length(VERTEX);
	float near = smoothstep(0.25, 1.4, d);
	float dust = 0.55 + 0.9 * texture(noise, wp.xz * 0.45 + vec2(TIME * 0.015, wp.y * 0.3 - TIME * 0.008)).r;
	ALBEDO = col.rgb * energy * along * edge * near * dust * mix(0.35, 1.0, facing);
}
