shader_type canvas_item;
// Fond des écrans (titre, pause, fin) : on voit la scène derrière, assombrie sur les bords, grain de film.
uniform float dark = 0.6;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p * vec2(1.0, 1.25));
	float a = mix(dark * 0.35, min(1.0, dark * 1.35), smoothstep(0.1, 0.75, r));
	float g = hash(UV * 731.0 + fract(TIME * 13.0)) * 0.06;
	COLOR = vec4(vec3(0.04, 0.015, 0.012) + g, a);
}
