shader_type canvas_item;
// Voile du HUD : vignette, blessure (bords rouges), alarme (bords qui pulsent), direction du dernier coup reçu.
uniform float hurt = 0.0;
uniform float alarm = 0.0;
uniform float vig = 1.0;
uniform float hit_a = 0.0;
uniform float hit_ang = 0.0;
uniform float aspect = 1.7778;
uniform float puff = 0.0;      // étape 23 : essoufflé, un voile sombre qui bat sur les bords

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float r = length(p * vec2(0.6, 1.0));
	float a = smoothstep(0.3, 0.95, r) * 0.5 * vig;
	a = max(a, smoothstep(0.12, 0.72, r) * puff);
	vec3 col = vec3(0.0);
	float h = smoothstep(0.16, 0.8, r) * hurt;
	h = clamp(h * 1.35, 0.0, 1.0);
	col = mix(col, vec3(0.42, 0.0, 0.0), h);
	a = max(a, h * 0.88);
	float al = smoothstep(0.42, 1.0, r) * alarm;
	col = mix(col, vec3(0.75, 0.06, 0.02), al);
	a = max(a, al * 0.55);
	float ang = atan(p.x, -p.y);
	float d = abs(mod(ang - hit_ang + PI, TAU) - PI);
	float rr = length(p);
	float arc = (1.0 - smoothstep(0.0, 0.5, d)) * smoothstep(0.2, 0.29, rr) * (1.0 - smoothstep(0.31, 0.44, rr));
	col = mix(col, vec3(1.0, 0.1, 0.03), clamp(arc * hit_a * 1.2, 0.0, 1.0));
	a = max(a, arc * hit_a * 0.85);
	COLOR = vec4(col, a);
}
