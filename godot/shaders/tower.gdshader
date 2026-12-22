shader_type spatial;
// Les tours du quartier d'affaires, au loin derrière les pavillons (la ville de 2026), en plein jour :
// façades ambientCG (Facade021A…025A, CC0) posées à l'échelle (12 étages par tuile), vitres qui reflètent le ciel,
// des vitres brisées (trous noirs) et des étages noircis par un incendie ; toit en gravier.

uniform sampler2D fac : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 grid = vec2(12.0, 12.0);              // baies, étages par tuile
uniform vec4 win = vec4(0.17, 0.83, 0.17, 0.83);   // vitre dans sa case : x0, x1, y0, y1
uniform float tile = 42.0;                          // côté d'une tuile de façade (m)
uniform float seed = 0.0;
uniform float broken = 0.07;                        // part des vitres brisées
uniform float fire = 0.0;                           // 0 → 1 : un incendie a noirci quelques étages
uniform float fire_y = 40.0;                        // hauteur de l'incendie (m)

uniform float allume = 0.0;                         // part des fenêtres encore éclairées

varying vec3 lpos;
varying vec3 lnrm;

void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	if (lnrm.y > 0.5) {
		ALBEDO = vec3(0.16, 0.16, 0.15);
		ROUGHNESS = 0.95;
		SPECULAR = 0.3;
	} else {
		float along = abs(lnrm.x) > 0.5 ? lpos.z * sign(lnrm.x) : -lpos.x * sign(lnrm.z);
		float face = abs(lnrm.x) > 0.5 ? (lnrm.x > 0.0 ? 1.0 : 2.0) : (lnrm.z > 0.0 ? 3.0 : 4.0);
		vec2 uv = vec2(along, -lpos.y) / tile;
		vec3 c = texture(fac, uv).rgb;
		vec2 q = uv * grid;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		float inw = step(win.x, f.x) * step(f.x, win.y) * step(win.z, f.y) * step(f.y, win.w);
		float h = hash(cell + vec2(seed * 13.1, face * 7.7));
		float brk = step(h, broken) * inw;
		// étages noircis : une tache de suie qui monte au-dessus des fenêtres brûlées
		float fy = lpos.y - fire_y;
		float burn = fire * (1.0 - smoothstep(0.0, 9.0, abs(fy - 2.0))) * step(0.35, hash(vec2(floor(along / 9.0), face + seed)));
		vec3 alb = c * 0.82;
		alb = mix(alb, vec3(0.025), brk);
		alb = mix(alb, alb * 0.12, burn);
		// léger reflet bleuté des vitres (le ciel) et un peu de poussière qui varie d'une baie à l'autre
		alb = mix(alb, alb * vec3(0.8, 0.88, 1.0) * mix(0.6, 1.0, hash(cell * 1.7)), inw * (1.0 - brk));
		ALBEDO = alb;
		ROUGHNESS = mix(0.85, mix(0.05, 0.22, hash(cell * 3.1)), inw * (1.0 - brk));
		SPECULAR = mix(0.4, 0.75, inw * (1.0 - brk));
		METALLIC = 0.0;
		EMISSION = vec3(1.0, 0.62, 0.3) * 0.9 * inw * (1.0 - brk) * step(hash(cell * 2.3 + seed), allume) * mix(0.4, 1.0, hash(cell * 5.1)) * (0.4 + c.r);
	}
}
