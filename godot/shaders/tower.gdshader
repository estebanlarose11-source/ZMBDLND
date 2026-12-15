shader_type spatial;
// Les tours du quartier d'affaires, au loin dans la brume (la ville de 2026 derrière les pavillons) :
// façades ambientCG (Facade021A…025A, CC0) posées à l'échelle (12 étages par tuile), une fenêtre sur quatre allumée,
// toit sombre. Les quartiers lointains ont encore du courant : toujours allumées.

uniform sampler2D fac : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 grid = vec2(12.0, 12.0);              // baies, étages par tuile
uniform vec4 win = vec4(0.17, 0.83, 0.17, 0.83);   // vitre dans sa case : x0, x1, y0, y1
uniform float tile = 42.0;                          // côté d'une tuile de façade (m)
uniform float seed = 0.0;
uniform float lit_part = 0.2;

uniform vec3 haze = vec3(0.075, 0.08, 0.13);       // brume sombre : les tours se découpent sur le ciel au lieu de blanchir

varying vec3 lpos;
varying vec3 lnrm;

void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	if (lnrm.y > 0.5) {
		// toit : gravier sombre
		ALBEDO = vec3(0.06, 0.065, 0.07);
		ROUGHNESS = 0.95;
	} else {
		// coordonnée le long de la face (repère du bâtiment : les baies partent d'un coin)
		float along = abs(lnrm.x) > 0.5 ? lpos.z * sign(lnrm.x) : -lpos.x * sign(lnrm.z);
		float face = abs(lnrm.x) > 0.5 ? (lnrm.x > 0.0 ? 1.0 : 2.0) : (lnrm.z > 0.0 ? 3.0 : 4.0);
		vec2 uv = vec2(along, -lpos.y) / tile;
		vec3 c = texture(fac, uv).rgb;
		vec2 q = uv * grid;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		float inw = step(win.x, f.x) * step(f.x, win.y) * step(win.z, f.y) * step(f.y, win.w);
		float h = hash(cell + vec2(seed * 13.1, face * 7.7));
		float lit = step(h, lit_part);
		float cool = step(0.7, fract(h * 23.0));
		vec3 col = mix(vec3(1.0, 0.74, 0.46), vec3(0.78, 0.86, 1.0), cool);
		float lum = dot(c, vec3(0.299, 0.587, 0.114));
		ALBEDO = c * 0.32;
		ROUGHNESS = mix(0.85, 0.2, inw);
		EMISSION = col * (0.3 + lum * 1.8) * lit * inw * mix(1.2, 2.4, fract(h * 7.3));
	}
	METALLIC = 0.0;
	// leur propre brume (plus sombre que celle de la ville), qui remplace celle du décor
	float dist = length(VERTEX);
	FOG = vec4(haze, clamp((dist - 60.0) / 260.0, 0.0, 0.72));
}
