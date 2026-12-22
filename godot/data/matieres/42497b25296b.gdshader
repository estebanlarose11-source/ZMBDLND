shader_type canvas_item;
varying vec2 p;
float h(vec2 v){ return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 v){ vec2 i = floor(v), f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float b(vec2 v){ return n(v) * .5 + n(v * 2.1 + 3.) * .3 + n(v * 4.3 + 9.) * .2; }
void vertex(){ p = VERTEX; }
void fragment(){
	float r = .5 + .5 * sin(TIME * 1.15);
	float m = b(p * vec2(.012, .02) + vec2(-TIME * .10, TIME * .05));
	float bas = smoothstep(.0, 1., m + .22 * r);
	COLOR.a *= mix(1., smoothstep(.34, .62, bas), .72);
	COLOR.rgb *= .9 + .16 * n(p * .35);
}