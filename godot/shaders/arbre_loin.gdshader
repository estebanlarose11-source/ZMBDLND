shader_type spatial;
// Arbres au loin (forêts des collines) : une image de face par sapin (tools/blender/nature/loin.py), tournée vers la
// caméra autour de la verticale ; relief de l'image adouci (on ne voit plus le détail des aiguilles), le soleil bas
// passe à travers le bord des cimes. INSTANCE_CUSTOM.r = numéro de l'image (0, 1, 2), .g = variation de teinte.
render_mode cull_disabled;

uniform sampler2D col_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nor_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform float columns = 3.0;
uniform vec4 tint0 : source_color = vec4(0.62, 0.7, 0.6, 1.0);
uniform vec4 tint1 : source_color = vec4(0.85, 0.85, 0.8, 1.0);
uniform vec4 tint2 : source_color = vec4(0.85, 0.85, 0.8, 1.0);
uniform float alpha_cut = 0.45;

varying float vtype;
varying float vvar;

void vertex() {
	vtype = INSTANCE_CUSTOM.r;
	vvar = INSTANCE_CUSTOM.g;
	// panneau tourné vers la caméra autour de l'axe vertical (comme BILLBOARD_FIXED_Y), à l'échelle de l'arbre
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 uv = vec2((UV.x + floor(vtype + 0.5)) / columns, UV.y);
	vec4 c = texture(col_tex, uv);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	vec4 t = vtype < 0.5 ? tint0 : (vtype < 1.5 ? tint1 : tint2);
	vec3 col = c.rgb * t.rgb * mix(0.8, 1.1, vvar);
	ALBEDO = col;
	// relief : moitié celui de l'image, moitié un tronc de cône (la cime est ronde vue de loin)
	vec3 n = texture(nor_tex, uv).rgb * 2.0 - 1.0;
	vec3 cone = normalize(vec3((UV.x - 0.5) * 1.6, 0.35, 0.8));
	NORMAL_MAP = normalize(mix(cone, n, 0.35)) * 0.5 + 0.5;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	BACKLIGHT = col * 0.45;
}
