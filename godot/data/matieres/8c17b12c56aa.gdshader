shader_type canvas_item;
uniform int mode = 0;
uniform sampler2D ecran : hint_screen_texture, repeat_disable, filter_linear;
float h(vec2 v){ return fract(sin(dot(v, vec2(12.9898, 78.233))) * 43758.5453); }
float g(vec3 c){ return dot(c, vec3(.3, .59, .11)); }
void fragment(){
	vec2 u = SCREEN_UV; vec2 px = SCREEN_PIXEL_SIZE; vec3 c = texture(ecran, u).rgb;
	float gr = h(floor(FRAGCOORD.xy / 2.0) + floor(TIME * 24.0) * vec2(3.1, 7.7));
	float bord = 1.0 - smoothstep(.45, .95, length((u - .5) * vec2(1.25, 1.05)));
	if (mode == 1) c = pow(c, vec3(.52)) * 1.12;
	else if (mode == 2) { float l = pow(g(c), .42) * 1.25; l *= .9 + .1 * sin(FRAGCOORD.y * 1.6); c = vec3(.18, 1., .28) * (l + (gr - .5) * .14) * (.25 + .75 * bord); }
	else if (mode == 3) { float l = clamp(pow(g(c), .55) * 1.2, 0., 1.); c = mix(vec3(.02, .0, .22), vec3(.55, .0, .55), smoothstep(0., .3, l)); c = mix(c, vec3(1., .35, .0), smoothstep(.25, .6, l)); c = mix(c, vec3(1., 1., .6), smoothstep(.6, .95, l)); }
	else if (mode == 4) { float l = pow(g(c), .7); l = (l - .5) * 1.25 + .55; float ray = step(.9965, h(vec2(floor(FRAGCOORD.x / 2.), floor(TIME * 9.)))); c = vec3(1., .94, .82) * (l * (.92 + .08 * h(vec2(floor(TIME * 14.), 1.))) + (gr - .5) * .12 - ray * .35) * (.3 + .7 * bord); }
	else if (mode == 5) {
		float a = g(texture(ecran, u + vec2(px.x * 1.5, 0.)).rgb) - g(texture(ecran, u - vec2(px.x * 1.5, 0.)).rgb);
		float b = g(texture(ecran, u + vec2(0., px.y * 1.5)).rgb) - g(texture(ecran, u - vec2(0., px.y * 1.5)).rgb);
		float tr = smoothstep(.035, .11, length(vec2(a, b)));
		c = pow(c, vec3(.62)); float l = max(g(c), .001); c = mix(vec3(l), c, 1.7) * (floor(l * 5. + .5) / 5. + .06) / l; c = mix(clamp(c, 0., 1.), vec3(.02), tr);
	} else if (mode == 6) {
		vec2 w = u + .012 * vec2(sin(u.y * 14. + TIME * 1.7), cos(u.x * 12. + TIME * 1.3));
		c = vec3(texture(ecran, w + vec2(.004, 0.)).r, texture(ecran, w).g, texture(ecran, w - vec2(.004, 0.)).b);
		float a = TIME * .7 + g(c) * 3.; float k = cos(a), s = sin(a); vec3 q = vec3(.57735);
		c = pow(c, vec3(.75)); c = c * k + cross(q, c) * s + q * dot(q, c) * (1. - k); c = clamp(c * 1.15, 0., 1.);
	}
	COLOR = vec4(c, 1.);
}