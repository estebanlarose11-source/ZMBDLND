shader_type spatial;
// R2 d bis : panneau routier ou plaque de rue (atlas tools/panneaux.py) sur une seule face : devant, le panneau ;
// derrière, la tôle galvanisée grise (avec les mêmes contours, donc la même forme).
render_mode cull_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec4 c = texture(atlas, UV);
	if (c.a < 0.5) {
		discard;
	}
	if (FRONT_FACING) {
		ALBEDO = c.rgb;
		ROUGHNESS = 0.5;
		SPECULAR = 0.5;
	} else {
		float g = 0.36 + 0.06 * dot(c.rgb, vec3(0.33));
		ALBEDO = vec3(g, g * 1.01, g * 1.03);
		METALLIC = 0.55;
		ROUGHNESS = 0.62;
	}
}
