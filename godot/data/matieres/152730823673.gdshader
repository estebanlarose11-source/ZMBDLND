// Particules (étincelles, fumée, sang, poussière) : des carrés face à la caméra, une instance par particule.
// Taille = échelle de l'instance, rotation = INSTANCE_CUSTOM.x, couleur et opacité = COLOR.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, skip_vertex_transform, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float soft = 0.25;          // fondu près des murs et du sol (m)
uniform float self_light = 0.0;     // un peu de lumière propre (fumée claire, poussière)
uniform float emission = 0.0;       // étincelles : brillent dans le noir
uniform float lit = 1.0;
uniform float light_max = 1000.0;   // R3 : le sang ne brille pas sous la lampe collée à la caméra (lumière plafonnée)

varying float vdepth;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	float r = INSTANCE_CUSTOM.x;
	float st = INSTANCE_CUSTOM.y;   // étirement (étincelles)
	vec2 v = VERTEX.xy * s;
	v.y *= 1.0 + st;
	v = mat2(vec2(cos(r), sin(r)), vec2(-sin(r), cos(r))) * v;
	vec4 vp = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	vp.xy += v;
	VERTEX = vp.xyz;
	vdepth = -vp.z;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec4 t = texture(tex, UV);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// OpenGL (PC léger) : la texture de profondeur n'y est pas remplie (elle lit 0 : tout semblait « derrière le
	// mur » et les particules disparaissaient). Pas de fondu près des murs ici : seulement près de la caméra.
	float fade = 1.0;
#else
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 up = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float scene_z = -up.z / up.w;
	float fade = clamp((scene_z - vdepth) / soft, 0.0, 1.0);
#endif
	fade *= clamp((vdepth - 0.08) / 0.3, 0.0, 1.0);
	ALBEDO = t.rgb * COLOR.rgb * (lit + self_light + emission);
	EMISSION = t.rgb * COLOR.rgb * (self_light + emission);
	ALPHA = t.a * COLOR.a * fade;
	ROUGHNESS = 0.9;
}

void light() {
	float w = max(0.0, (dot(NORMAL, LIGHT) + 0.9) / 3.61);      // même enveloppe que diffuse_lambert_wrap (rugosité 0,9)
	vec3 l = ATTENUATION * LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += w * min(l, vec3(light_max));
}
