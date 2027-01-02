// Lettre de l'ancien coach : grain du papier et lumière de la lampe, communs à l'enveloppe et aux papiers posés.
// Coordonnées « bureau » : unités du bloc (776 de haut), la lampe vers (1300, 285).
float hasard(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1.0, 0.0)), f.x), mix(hasard(i + vec2(0.0, 1.0)), hasard(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Grain : fibres larges, puis poudre fine. Centré sur zéro.
float fibres(vec2 q) {
	return (bruit(q * vec2(0.09, 0.22)) - 0.5) * 0.9 + (bruit(q * 0.55) - 0.5) * 0.7 + (bruit(q * 1.7) - 0.5) * 0.8;
}

vec3 lampe(vec2 bureau) {
	float k = smoothstep(250.0, 1250.0, distance(bureau, vec2(1300.0, 285.0)));
	return mix(vec3(1.0, 0.965, 0.885), vec3(0.945, 0.935, 0.915) * 0.86, k);
}
