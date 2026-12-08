// Maillots à motifs des joueurs 3D (08/12/2026, lot 7 de « Créer mon club ») : seul le club créé passe par ici.
// Chaque sommet porte sa position de repos ramenée à sa zone (CUSTOM0, match_joueur_v5.gd maillage_motif) :
// u (côté, ±1 au flanc du torse), v (hauteur, 0 en bas, 1 en haut), devant (> 0) ou dos, avancée sur la manche.
// Le motif est celui de la maquette (ui/maillot.gd, fonction _motif), dessiné dans le repère du maillot de face (300 × 330) :
// il suit le corps au repos et ne glisse pas quand le joueur bouge. Bords lissés à la taille du pixel.
// Rendu visé : GL Compatibility (Forward+ aussi) ; une lecture de texture (blason) par fragment, branches sur des
// uniformes seulement.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

varying vec4 repos;
// 0 maillot, 1 short, 2 chaussettes.
uniform int zone = 0;
// Manches (surface « Shirt ») : 0 comme le corps, 1 deuxième couleur, 2 couleur du col.
uniform bool manche = false;
uniform int manches = 0;
// Motifs dans l'ordre de ui/maillot.gd MOTIFS (0 uni … 13 damier).
uniform int motif = 0;
// 0 polo, 1 rond, 2 en V.
uniform int col = 0;
// 0 unies, 1 cerclées, 2 revers, 3 bicolores.
uniform int chaussettes = 0;
uniform vec3 c1 : source_color = vec3(0.07, 0.15, 0.3);
uniform vec3 c2 : source_color = vec3(0.78, 0.13, 0.18);
uniform vec3 c3 : source_color = vec3(0.96, 0.95, 0.91);
uniform vec3 teinte_short : source_color = vec3(0.96, 0.95, 0.91);
uniform vec3 liseret_short : source_color = vec3(0.07, 0.15, 0.3);
uniform sampler2D blason : source_color, filter_linear_mipmap, repeat_disable;
uniform bool avec_blason = false;
// Cadre du blason dans le repère du maillot : x, y, largeur, hauteur.
uniform vec4 cadre_blason = vec4(175.0, 70.0, 42.0, 44.0);

// Distance signée (positive dedans) à une bande périodique [o, o + l] de période p.
float bande(float t, float o, float l, float p) {
	float x = mod(t - o, p);
	return x < l ? min(x, l - x) : -min(x - l, p - x);
}

// Distance signée à l'intervalle [a, b].
float entre(float t, float a, float b) {
	return min(t - a, b - t);
}

// Motif (deuxième couleur) : distance signée au bord, en unités du maillot de face.
float motif_c2(vec2 s) {
	float x = s.x;
	float y = s.y;
	if (motif == 1) return min(bande(y, 46.0, 22.0, 44.0), y - 46.0);
	if (motif == 2) return max(entre(y, 104.0, 150.0), entre(y, 196.0, 242.0));
	if (motif == 3) return entre(y, 100.0, 156.0);
	if (motif == 4) return bande(x, -6.0, 20.0, 40.0);
	if (motif == 5) return min(bande(x, 4.0, 4.0, 21.0), entre(x, 4.0, 302.0));
	if (motif == 6) return x - 150.0;
	if (motif == 7) return max(min(150.0 - x, 150.0 - y), min(x - 150.0, y - 150.0));
	if (motif == 8) {
		float e = x - (60.0 + (y - 18.0) * 0.50641);
		return min(e, 58.0 - e) * 0.89;
	}
	if (motif == 9) {
		float haut = 70.0 + 80.0 * (1.0 - abs(x - 150.0) / 110.0);
		return min(entre(y, haut, haut + 48.0) * 0.8, 110.0 - abs(x - 150.0));
	}
	if (motif == 10) return 92.0 + 26.0 * (1.0 - abs(x - 150.0) / 150.0) - y;
	if (motif == 11) return max(entre(x, 40.0, 94.0), entre(x, 206.0, 260.0));
	if (motif == 13) {
		vec2 q = vec2(x, y - 10.0) / 30.0;
		vec2 f = fract(q);
		float bord = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)) * 30.0;
		float impair = mod(floor(q.x) + floor(q.y), 2.0);
		return impair > 0.5 ? bord : -bord;
	}
	return -1000.0;
}

// Part de c (0 à 1) selon la distance signée d, lissée sur un pixel.
float couvre(float d) {
	return clamp(0.5 + d / max(fwidth(d), 0.0001), 0.0, 1.0);
}

vec3 maillot(vec2 s, bool devant) {
	vec3 couleur = c1;
	if (motif == 12) {
		couleur = mix(c1, c2, clamp((s.y / 330.0 - 0.25) / 0.75, 0.0, 1.0));
	} else if (motif != 0) {
		couleur = mix(c1, c2, couvre(motif_c2(s)));
	}
	// Détails du devant : calculés partout (dérivées hors branche), posés seulement devant.
	float face = devant ? 1.0 : 0.0;
	float dx = abs(s.x - 150.0);
	if (col == 2) {
		// Encolure en V : intérieur sombre, liseré de la couleur du col.
		float interieur = 22.0 + (46.0 - dx) * 0.9565;
		float exterieur = 28.0 + (54.0 - dx);
		couleur = mix(couleur, c1 * 0.5, face * couvre(min(interieur - s.y, 46.0 - dx)));
		couleur = mix(couleur, c3, face * couvre(min(min(s.y - interieur, exterieur - s.y), 54.0 - dx)));
	} else if (col == 0) {
		// Patte du polo et ses deux boutons.
		couleur = mix(couleur, c1 * 0.85, face * couvre(min(7.0 - dx, entre(s.y, 42.0, 82.0))));
		couleur = mix(couleur, c3, face * couvre(2.6 - length(vec2(dx, s.y - 54.0))));
		couleur = mix(couleur, c3, face * couvre(2.6 - length(vec2(dx, s.y - 70.0))));
	}
	if (avec_blason) {
		vec2 q = (s - cadre_blason.xy) / cadre_blason.zw;
		vec4 ecu = texture(blason, clamp(q, 0.0, 1.0));
		float dedans = step(0.0, q.x) * step(0.0, q.y) * step(q.x, 1.0) * step(q.y, 1.0);
		couleur = mix(couleur, ecu.rgb, ecu.a * dedans * face);
	}
	return couleur;
}

void vertex() {
	repos = CUSTOM0;
}

void fragment() {
	float u = repos.x;
	float v = repos.y;
	bool devant = repos.z > 0.0;
	vec3 couleur;
	if (zone == 1) {
		// Short : liseré au-dessus de l'ourlet, ceinture plus sombre.
		couleur = mix(teinte_short, liseret_short, couvre(entre(v, 0.08, 0.2) * 100.0));
		couleur = mix(couleur, teinte_short * 0.8, couvre((v - 0.89) * 100.0));
	} else if (zone == 2) {
		// Chaussettes : repère de la maquette, haut visible sous le revers (24) jusqu'à la cheville (122).
		float y = 24.0 + (1.0 - v) * 98.0;
		couleur = c1;
		if (chaussettes == 1) couleur = mix(c1, c2, couvre(max(entre(y, 26.0, 38.0), entre(y, 48.0, 60.0))));
		else if (chaussettes == 3) couleur = mix(c1, c2, couvre(60.0 - y));
	} else {
		// Maillot de face : 300 de large (flancs à ±86 du milieu), 330 de haut (encolure à 22, bas à 306).
		vec2 s = vec2(150.0 + u * 86.0, 306.0 - v * 284.0);
		if (manche && manches != 0) couleur = manches == 1 ? c2 : c3;
		else couleur = maillot(s, devant);
		// Poignet : bout de la manche (dernier tiers environ, comme la maquette), couleur du col.
		if (manche) couleur = mix(couleur, c3, couvre((repos.w - 0.72) * 40.0));
	}
	ALBEDO = couleur;
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
}
