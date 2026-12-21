// Traçantes et arcs électriques : un ruban qui va de a à b (transformation de l'instance), plus fort au bout.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled;

void fragment() {
	float along = UV.x;
	float across = 1.0 - abs(UV.y * 2.0 - 1.0);
	float a = smoothstep(0.0, 0.6, across) * (0.25 + 0.75 * along) * COLOR.a;
	ALBEDO = COLOR.rgb * 4.0 * a;
	ALPHA = a;
}
