shader_type sky;
// Ciel du dehors (acte 2) : la photo d'un ciel couvert du soir (Poly Haven, CC0), refroidie et assombrie ;
// sous l'horizon, la couleur de la brume (la ville s'y perd au loin).
uniform sampler2D pano : filter_linear;
uniform float energy = 1.0;
uniform vec3 tint = vec3(0.7, 0.78, 1.0);
uniform vec3 haze : source_color = vec3(0.32, 0.36, 0.43);
uniform vec3 glow : source_color = vec3(1.0, 0.55, 0.3);
uniform vec3 glow_dir = vec3(-0.6, 0.12, -0.78);

void sky() {
	vec3 d = normalize(EYEDIR);
	vec2 uv = vec2(atan(d.x, -d.z) / 6.2831853 + 0.5, acos(clamp(d.y, -1.0, 1.0)) / 3.1415927);
	vec3 c = texture(pano, uv).rgb * tint * energy;
	// lueur chaude basse du côté du couchant (et des incendies)
	float g = pow(max(dot(d, normalize(glow_dir)), 0.0), 6.0) * (1.0 - smoothstep(0.0, 0.45, d.y));
	c += glow * g * 0.6 * energy;
	float hz = smoothstep(-0.03, 0.16, d.y);
	COLOR = mix(haze * energy, c, hz);
}
