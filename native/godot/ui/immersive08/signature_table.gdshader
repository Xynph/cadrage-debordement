shader_type canvas_item;
// Scène de la signature (signature_joueur.gd), une pièce par calque, calculée en unités autour de son centre : la table,
// le contrat, le stylo, le tirage et leurs ombres, sous une seule lampe. Cible : GL Compatibility.
#include "res://ui/immersive08/lettre_commun.gdshaderinc"
uniform int piece = 0; // 0 table, 1 contrat, 2 stylo, 3 ombre d'un rectangle, 4 tirage
uniform int genre = 0; // table, contrat, stylo et tirage : 0 recrue, 1 jeune du centre, 2 joueur libre, 3 prolongation
uniform vec2 origine; // coin du calque dans le repère de la pièce
uniform float u = 1.0;
uniform vec2 org; // centre de la pièce sur la table
uniform vec2 axe = vec2(1.0, 0.0);
uniform vec2 t = vec2(600.0, 800.0);
uniform vec2 lampe_ou = vec2(230.0, -110.0);
uniform float hauteur = 0.0;
uniform vec3 club : source_color = vec3(0.2, 0.3, 0.35);
uniform vec3 papier : source_color = vec3(0.949, 0.925, 0.863);
uniform sampler2D blason : hint_default_transparent, filter_linear_mipmap;
varying vec2 p;

void vertex() { p = VERTEX / u + origine; }

float couvre(float d) { return 1.0 - smoothstep(-0.8, 0.8, d / max(fwidth(d), 0.0001)); }

float boite(vec2 q, vec2 dim, float r) {
	vec2 d = abs(q) - dim * 0.5 + r;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

vec4 dessus(vec4 fond, vec3 c, float a) {
	float total = a + fond.a * (1.0 - a);
	return vec4((c * a + fond.rgb * fond.a * (1.0 - a)) / max(total, 0.0001), total);
}

float veines(vec2 q) {
	float onde = bruit(q * vec2(0.004, 0.018)) * 26.0;
	float l = bruit(vec2(q.x * 0.010, q.y * 0.11 + onde * 0.35));
	return l * 0.55 + bruit(vec2(q.x * 0.035, q.y * 0.62 + onde)) * 0.30 + bruit(vec2(q.x * 0.10, q.y * 2.1)) * 0.15;
}

vec3 surface() {
	if (genre == 0) {
		// Bureau du président : acajou et sous-main de cuir à filet doré.
		vec3 c = mix(vec3(0.105, 0.045, 0.025), vec3(0.330, 0.165, 0.085), veines(p));
		float d = boite(p, vec2(1500.0, 880.0), 16.0);
		c *= 1.0 - 0.45 * (1.0 - smoothstep(0.0, 26.0, d));
		float grain = bruit(p * 0.35) * 0.5 + bruit(p * 0.9) * 0.5;
		vec3 cuir = vec3(0.050, 0.118, 0.092) * (0.78 + 0.44 * grain);
		cuir *= 1.0 + 0.25 * (1.0 - smoothstep(0.0, 3.0, abs(d + 2.5)));
		float filet = 1.0 - smoothstep(1.3, 2.6, abs(d + 30.0));
		filet = max(filet, 0.7 * (1.0 - smoothstep(0.6, 1.6, abs(d + 38.0))));
		cuir = mix(cuir, vec3(0.62, 0.46, 0.22) * (0.75 + 0.5 * grain), filet * 0.85);
		return mix(c, cuir, couvre(d));
	}
	if (genre == 1) {
		// Table du centre de formation : chêne clair, trois lames.
		float lame = floor((p.y + 1000.0) / 310.0);
		float joint = abs(fract((p.y + 1000.0) / 310.0) - 0.5) * 310.0;
		vec3 c = mix(vec3(0.335, 0.220, 0.125), vec3(0.610, 0.450, 0.285), veines(p + vec2(lame * 731.0, lame * 97.0)));
		c *= 0.94 + 0.12 * hasard(vec2(lame, 2.0));
		return c * (1.0 - 0.55 * smoothstep(152.5, 154.6, joint));
	}
	if (genre == 2) {
		// Banc du vestiaire : lattes sombres et vernies, vissées.
		float lame = floor((p.y + 1000.0) / 190.0);
		float fy = fract((p.y + 1000.0) / 190.0) * 190.0;
		float creux = min(fy, 190.0 - fy);
		vec3 c = mix(vec3(0.120, 0.082, 0.056), vec3(0.315, 0.220, 0.145), veines(p + vec2(lame * 517.0, lame * 61.0)));
		c *= 0.90 + 0.20 * hasard(vec2(lame, 5.0));
		c *= 1.0 + 0.35 * (smoothstep(5.0, 9.0, creux) - smoothstep(9.0, 15.0, creux));
		c *= smoothstep(1.5, 7.0, creux) * 0.92 + 0.08;
		vec2 v = vec2(abs(p.x) - 720.0, fy - 95.0);
		float vis = length(v) - 11.0;
		vec3 acier = vec3(0.34, 0.33, 0.31) * (0.8 + 0.5 * smoothstep(-8.0, 8.0, v.x - v.y)) * (1.0 - 0.7 * (1.0 - smoothstep(1.0, 2.4, abs(v.x * 0.8 + v.y * 0.6))));
		c *= 1.0 - 0.5 * (1.0 - smoothstep(0.0, 7.0, vis));
		return mix(c, acier, couvre(vis));
	}
	// Prolongation : table de presse nappée aux couleurs du club, blason brodé ton sur ton.
	float trame = 0.5 + 0.25 * sin(p.x * 1.9) * sin(p.y * 1.9) + 0.35 * (bruit(p * vec2(0.9, 0.25)) - 0.5) + 0.35 * (bruit(p * vec2(0.25, 0.9)) - 0.5);
	float plis = bruit(vec2(p.x * 0.0042 + p.y * 0.0011, 3.0)) + 0.5 * bruit(vec2(p.x * 0.011 - p.y * 0.002, 9.0));
	vec3 c = club * (0.62 + 0.36 * trame) * (0.72 + 0.42 * plis);
	vec2 b = (p - vec2(0.0, -10.0)) / 760.0 + 0.5;
	if (b.x > 0.0 && b.x < 1.0 && b.y > 0.0 && b.y < 1.0) {
		vec4 e = texture(blason, b);
		float fil = 0.5 + 0.5 * sin((p.x + p.y) * 1.3);
		c = mix(c, c * (0.75 + 0.9 * dot(e.rgb, vec3(0.3, 0.6, 0.1))) + vec3(0.03) * fil, e.a * 0.75);
	}
	return c;
}

// Petites lignes d'un contrat : des mots à l'encre grise, trop fins pour être lus.
float mots(vec2 q, float fin) {
	float pas = 21.0;
	float rang = floor(q.y / pas);
	float y = fract(q.y / pas) * pas;
	float x = q.x + hasard(vec2(rang, 4.0)) * 40.0;
	// Mots de longueurs inégales.
	float cours = x + 46.0 * bruit(vec2(x * 0.021, rang * 3.0));
	float dans = smoothstep(0.02, 0.07, fract(cours / 47.0)) * (1.0 - smoothstep(0.82, 0.87, fract(cours / 47.0))) * step(q.x, fin * (mod(rang, 5.0) == 4.0 ? 0.45 : 1.0)) * step(0.0, q.x);
	// Imprimé serré vu de haut : des lettres qu'on devine.
	float lettre = 0.30 + 0.70 * smoothstep(0.28, 0.66, bruit(vec2(x * 0.58, rang * 7.0)));
	float corps = smoothstep(5.5, 7.5, y) * (1.0 - smoothstep(12.0, 13.5, y));
	float cran = floor(x / 4.6);
	float tige = step(0.80, hasard(vec2(cran, rang + 2.0))) * smoothstep(0.10, 0.35, fract(x / 4.6)) * (1.0 - smoothstep(0.45, 0.70, fract(x / 4.6)));
	float hampe = tige * smoothstep(2.0, 3.5, y) * (1.0 - smoothstep(12.0, 13.5, y));
	return dans * max(lettre * corps, hampe * 0.8);
}

vec4 contrat() {
	vec4 c = vec4(0.0);
	float grain = fibres(p);
	if (genre == 2) {
		// Porte-bloc du terrain : panneau de fibres, pince d'acier.
		float d = boite(p - vec2(0.0, -14.0), t + vec2(64.0, 92.0), 20.0);
		vec3 fibre = vec3(0.325, 0.205, 0.115) * (0.82 + 0.36 * bruit(p * 0.8)) * (1.0 + 0.3 * (1.0 - smoothstep(0.0, 3.0, abs(d + 2.0))));
		c = dessus(c, fibre, couvre(d));
		c.rgb *= 1.0 - 0.45 * (1.0 - smoothstep(-2.0, 12.0, boite(p - vec2(-5.0, 7.0), t, 3.0)));
	} else if (genre == 0) {
		// Chemise de cuir du club sous le contrat.
		float d = boite(p, t + vec2(56.0, 50.0), 12.0);
		vec3 peau = club * (0.50 + 0.35 * bruit(p * 0.5)) * (1.0 + 0.5 * (1.0 - smoothstep(0.0, 2.5, abs(d + 2.0))));
		peau = mix(peau, peau * 1.9 + 0.03, (1.0 - smoothstep(0.6, 1.8, abs(d + 12.0))) * step(0.45, fract((p.x + p.y) / 15.0)));
		c = dessus(c, peau, couvre(d));
		c.rgb *= 1.0 - 0.5 * (1.0 - smoothstep(-2.0, 12.0, boite(p - vec2(-4.0, 6.0), t, 3.0)));
	}
	// Le double, dessous, un peu de travers.
	vec2 s = mat2(vec2(0.9998, 0.0200), vec2(-0.0200, 0.9998)) * (p - vec2(7.0, 5.0));
	float d2 = boite(s, t, 2.0);
	c = dessus(c, papier * 0.86, couvre(d2));
	float d = boite(p, t, 2.0);
	c.rgb *= 1.0 - 0.30 * (1.0 - smoothstep(-1.0, 9.0, boite(p - vec2(-3.0, 4.0), t, 2.0)));
	vec3 f = papier * (1.0 + 0.030 * grain);
	vec2 q = p + t * 0.5;
	vec3 gris = vec3(0.23, 0.22, 0.22);
	// Filet du club en tête, articles, cadres des signatures.
	f = mix(f, club, (1.0 - smoothstep(4.0, 5.0, abs(q.y - 132.0))) * step(52.0, q.x) * step(q.x, t.x - 52.0) * 0.9);
	if (q.y > 372.0 && q.y < 582.0) f = mix(f, gris, 0.58 * mots(q - vec2(52.0, 372.0), t.x - 104.0));
	float trait = (1.0 - smoothstep(0.5, 1.4, abs(q.y - 735.0))) * (step(52.0, q.x) * step(q.x, 262.0) + step(300.0, q.x) * step(q.x, t.x - 46.0));
	f = mix(f, gris, 0.55 * trait);
	c = dessus(c, f, couvre(d));
	if (genre == 2) {
		float pi_ = boite(p - vec2(0.0, -t.y * 0.5 - 22.0), vec2(210.0, 62.0), 12.0);
		c.rgb *= 1.0 - 0.5 * (1.0 - smoothstep(-2.0, 14.0, boite(p - vec2(-5.0, -t.y * 0.5 - 13.0), vec2(210.0, 62.0), 12.0)));
		float y = p.y + t.y * 0.5 + 22.0;
		vec3 acier = vec3(0.58, 0.58, 0.57) * (0.62 + 0.55 * exp(-pow((y + 12.0) / 9.0, 2.0)) + 0.18 * exp(-pow((y - 18.0) / 5.0, 2.0)) - 0.25 * smoothstep(10.0, 30.0, y));
		c = dessus(c, acier, couvre(pi_));
	}
	return c;
}

// Demi-largeur du stylo à `x` de la pointe, selon le modèle.
float flanc(float x) {
	if (genre == 1) return x < 34.0 ? mix(1.2, 8.5, x / 34.0) : x < 330.0 ? 10.5 : x < 336.0 ? 9.5 : x < 372.0 ? 5.0 : 0.0;
	if (genre == 2) return x < 10.0 ? 2.4 : x < 46.0 ? mix(5.0, 11.0, (x - 10.0) / 36.0) : x < 380.0 ? 13.0 : 0.0;
	return x < 50.0 ? mix(0.8, 9.0, pow(x / 50.0, 0.8)) : x < 128.0 ? mix(10.5, 14.0, (x - 50.0) / 78.0) : x < 400.0 ? mix(16.5, 14.0, (x - 128.0) / 272.0) : x < 424.0 ? 14.0 * sqrt(max(0.0, 1.0 - pow((x - 400.0) / 24.0, 2.0))) : 0.0;
}

float stylo_d(vec2 q) { return max(max(abs(q.y) - flanc(clamp(q.x, 0.0, 440.0)), -q.x), q.x - 424.0); }

vec4 stylo() {
	// Ombre portée : elle s'écarte de la pointe quand le stylo se lève.
	vec2 dec = vec2(axe.x * -1.0 + axe.y * 0.75, axe.y * 1.0 + axe.x * 0.75);
	vec2 o = p - dec * (6.0 + hauteur * 0.55);
	o.y -= dec.y * clamp(o.x, 0.0, 430.0) * 0.085;
	float flou = 5.0 + clamp(o.x, 0.0, 430.0) * 0.035 + hauteur * 0.10;
	float ombre = (1.0 - smoothstep(-flou, flou, stylo_d(o))) * 0.46;
	vec4 c = vec4(0.0, 0.0, 0.0, ombre);
	float w = max(flanc(p.x), 0.1);
	float y = clamp(p.y / w, -1.0, 1.0);
	float rond = sqrt(max(0.0, 1.0 - y * y));
	float x = p.x;
	float reflet = exp(-pow((y + 0.42) / 0.13, 2.0));
	float bord = exp(-pow((y - 0.72) / 0.12, 2.0));
	vec3 metal = vec3(0.60, 0.60, 0.59) * (0.35 + 0.55 * rond) + vec3(0.55) * reflet + vec3(0.16) * bord;
	vec3 or_ = vec3(0.70, 0.50, 0.22) * (0.35 + 0.65 * rond) + vec3(0.60, 0.48, 0.28) * reflet;
	vec3 laque;
	vec3 col;
	if (genre == 1) {
		laque = club * (0.38 + 0.75 * rond) + vec3(0.42) * reflet * 0.7;
		col = x < 34.0 || x > 330.0 ? metal : laque;
		if (x > 176.0 && x < 182.0) col = metal;
		// Agrafe.
		if (x > 205.0 && x < 322.0 && abs(p.y) < 3.4) col = metal * 1.15;
	} else if (genre == 2) {
		laque = vec3(0.060, 0.060, 0.066) * (0.5 + 0.9 * rond) + vec3(0.30) * reflet;
		vec3 blanc = vec3(0.80, 0.79, 0.76) * (0.42 + 0.62 * rond) + vec3(0.10) * reflet;
		col = x < 46.0 ? laque : x > 352.0 ? laque : blanc;
		if (x > 120.0 && x < 250.0 && abs(y) < 0.62) col = club * (0.45 + 0.7 * rond);
	} else {
		vec3 pate = genre == 3 ? club * 0.55 : vec3(0.030, 0.030, 0.036);
		vec3 garniture = genre == 3 ? metal : or_;
		laque = pate * (0.45 + 0.95 * rond) + vec3(0.62, 0.64, 0.66) * reflet * 0.75 + vec3(0.10) * bord;
		col = laque;
		if (x < 50.0) {
			col = garniture * 1.05;
			if (x > 6.0 && x < 34.0 && abs(p.y) < 0.55) col *= 0.25;
			if (length(vec2(x - 35.0, p.y)) < 2.2) col *= 0.2;
		}
		if ((x > 126.0 && x < 134.0) || (x > 268.0 && x < 272.0) || (x > 276.0 && x < 284.0) || (x > 394.0 && x < 399.0)) col = garniture;
	}
	return dessus(c, col, couvre(stylo_d(p)));
}

vec4 tirage() {
	vec2 q = p + t * 0.5;
	float coin = genre == 2 ? 22.0 : genre == 3 ? 3.0 : 2.0;
	float d = boite(p, t, coin);
	vec3 c;
	if (genre == 3) {
		// Cadre de noyer pour le mur du club, biseau, passe-partout et plaque de laiton.
		float b = -d;
		bool montant = abs(p.x) * t.y > abs(p.y) * t.x - (t.y - t.x) * 0.0 && abs(p.x) - t.x * 0.5 > abs(p.y) - t.y * 0.5;
		vec2 fil = montant ? p.yx : p;
		c = mix(vec3(0.075, 0.042, 0.024), vec3(0.265, 0.155, 0.085), veines(fil * 1.4));
		float face = montant ? sign(p.x) : -sign(p.y);
		c *= 0.92 + 0.20 * face;
		c *= 1.0 + 0.55 * exp(-pow((b - 5.0) / 2.5, 2.0)) - 0.45 * exp(-pow((b - 30.0) / 4.0, 2.0));
		if (b > 34.0) {
			c = vec3(0.90, 0.875, 0.81) * (1.0 + 0.02 * fibres(p));
			c *= 0.66 + 0.34 * smoothstep(34.0, 46.0, b);
		}
	} else if (genre == 2) {
		// Carte de membre : plastique satiné, bandeau du club.
		c = vec3(0.925, 0.915, 0.885) * (1.0 - 0.04 * q.y / t.y);
		c = mix(c, club * 0.9, 1.0 - smoothstep(91.0, 92.2, q.y));
		c += vec3(0.07) * exp(-pow((q.x - q.y * 0.55 - 250.0) / 60.0, 2.0));
		c *= 1.0 + 0.10 * (1.0 - smoothstep(0.0, 2.5, abs(d + 1.8)));
	} else {
		c = vec3(0.945, 0.935, 0.905) * (1.0 + 0.012 * fibres(p));
		c *= 1.0 - 0.05 * smoothstep(-6.0, 0.0, d);
	}
	return vec4(c, couvre(d));
}

void fragment() {
	float voile = COLOR.a;
	vec4 c;
	if (piece == 0) c = vec4(surface(), 1.0);
	else if (piece == 1) c = contrat();
	else if (piece == 2) c = stylo();
	else if (piece == 3) {
		float ecart = mix(1.0, 3.6, hauteur);
		vec2 porte = vec2(axe.x * -9.0 + axe.y * 12.0, axe.y * 9.0 + axe.x * 12.0) * ecart;
		float large = mix(20.0, 60.0, hauteur);
		float loin = boite(p - porte, t, 12.0);
		float pres = boite(p - porte * 0.22, t, 8.0);
		c = vec4(vec3(0.0), max(mix(0.50, 0.34, hauteur) * (1.0 - smoothstep(-large, large, loin)), mix(0.50, 0.0, hauteur) * (1.0 - smoothstep(-3.0, 7.0, pres))));
	} else c = tirage();
	vec2 ou = org + vec2(axe.x * p.x - axe.y * p.y, axe.y * p.x + axe.x * p.y);
	float k = smoothstep(300.0, 1250.0, distance(ou, lampe_ou));
	vec3 lumiere = mix(vec3(1.05, 1.0, 0.935), vec3(0.44, 0.45, 0.47), k);
	if (piece == 0) lumiere *= mix(1.0, 0.72, k);
	COLOR = vec4(c.rgb * lumiere, c.a * voile);
}
