shader_type spatial;
// Pluie : un cylindre ouvert autour de la caméra, des traits fins qui tombent (le coût ne dépend pas du nombre de gouttes).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float cols = 160.0;
uniform float rows = 9.0;
uniform float speed = 2.2;
uniform float seed = 0.0;
uniform vec4 tint : source_color = vec4(0.72, 0.78, 0.88, 0.32);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 uv = vec2(UV.x * cols, UV.y * rows);
	float id = floor(uv.x);
	float r = hash(vec2(id, seed));
	float r2 = hash(vec2(id * 1.7, seed + 3.1));
	float y = fract(uv.y + TIME * speed * (0.85 + 0.3 * r) + r2 * 7.0);
	float xf = abs(fract(uv.x) - 0.5);
	float line = 1.0 - smoothstep(0.012, 0.05, xf);
	float len = 0.08 + 0.1 * r;
	float seg = smoothstep(0.0, 0.03, y) * (1.0 - smoothstep(len - 0.05, len, y));
	float keep = step(r2, 0.5 * amount + 0.12);
	float tw = 0.55 + 0.45 * hash(vec2(id, floor(uv.y + TIME * speed * (0.85 + 0.3 * r) + r2 * 7.0)));
	float edge = smoothstep(0.0, 0.12, UV.y) * (1.0 - smoothstep(0.88, 1.0, UV.y));
	ALBEDO = tint.rgb;
	ALPHA = tint.a * line * seg * keep * edge * amount * tw;
}
