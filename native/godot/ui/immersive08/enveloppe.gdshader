shader_type canvas_item;
// Enveloppe de l'ancien coach (reception_enveloppe.gd), une pièce par calque. Cible : GL Compatibility. Chaque pièce se
// calcule en unités de son propre repère ; rabat et volets de la lettre tournent autour de leur pli avec une vraie perspective.
#include "res://ui/immersive08/lettre_commun.gdshaderinc"
uniform int piece = 0; // 0 dos, 1 rabat, 2 poche avant, 3 cachet, 4 lettre pliée, 5 ombre de l'enveloppe, 6 tiroir
uniform vec2 origine; // coin du calque dans le repère de la pièce
uniform float u = 1.0;
uniform vec2 org;
uniform vec2 axe = vec2(1.0, 0.0);
uniform vec2 t = vec2(880.0, 490.0); // enveloppe (ou lettre, pièce 4)
uniform float rabat = 215.0;
uniform float angle = 0.0; // rabat : 0 fermé, pi ouvert
uniform float brisure = 0.0;
uniform float hauteur = 0.0; // ombre : 0 posée, 1 levée
uniform vec2 plis = vec2(3.14159265); // lettre : angle du volet du haut, du bas
uniform vec3 papier : source_color = vec3(0.90, 0.855, 0.765);
uniform vec3 feuille : source_color = vec3(0.949, 0.925, 0.863);
uniform vec3 doublure : source_color = vec3(0.2, 0.3, 0.35);
uniform vec3 cire : source_color = vec3(0.45, 0.08, 0.10);
uniform sampler2D blason : hint_default_transparent, filter_linear;
uniform sampler2D page : hint_default_white, filter_linear;
varying vec2 p;

void vertex() { p = VERTEX / u + origine; }

float couvre(float d) { return 1.0 - smoothstep(-0.8, 0.8, d / max(fwidth(d), 0.0001)); }

float rectangle(vec2 q, vec2 dim, float r) {
	vec2 d = abs(q - dim * 0.5) - dim * 0.5 + r;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

float doux_max(float a, float b, float k) {
	float h = max(k - abs(a - b), 0.0) / k;
	return max(a, b) + h * h * k * 0.25;
}

// Triangle à pointe ronde pendu au bord haut (négatif dedans).
float pointe(vec2 q, float bas, float k) {
	float cx = t.x * 0.5;
	float l = length(vec2(cx, bas));
	vec2 n = vec2(-bas, cx) / l;
	return doux_max(dot(q, n), dot(vec2(t.x - q.x, q.y), n), k);
}

vec4 dessus(vec4 fond, vec3 c, float a) {
	float total = a + fond.a * (1.0 - a);
	return vec4((c * a + fond.rgb * fond.a * (1.0 - a)) / max(total, 0.0001), total);
}

// Doublure : rayures fines en biais, dans la couleur du club.
vec3 interieur(vec2 q) {
	float s = abs(fract((q.x + q.y) / 17.0) - 0.5) * 2.0;
	return doublure * mix(0.80, 1.22, smoothstep(0.42, 0.58, s)) * (1.0 + 0.10 * fibres(q));
}

float fente(float x) {
	return 5.0 * (abs(fract(x / 27.0 + 0.3) - 0.5) * 4.0 - 1.0) + 5.0 * (bruit(vec2(x * 0.16, 4.0)) - 0.5);
}

float relief(vec2 q) {
	float r = length(q);
	float h = 5.0 * exp(-pow((r - 47.0) / 7.0, 2.0)) + 1.5 * bruit(q * 0.10) ;
	vec2 b = q / 66.0 + 0.5;
	if (b.x > 0.0 && b.x < 1.0 && b.y > 0.0 && b.y < 1.0) {
		vec4 c = texture(blason, b);
		h += c.a * (1.3 + 2.6 * dot(c.rgb, vec3(0.3, 0.6, 0.1)));
	}
	return h;
}

float bord_cire(vec2 q) {
	float a = atan(q.y, q.x);
	return length(q) - 58.0 - 2.6 * sin(a * 3.0 + 0.7) - 1.7 * sin(a * 7.0 + 2.0) - 1.0 * sin(a * 11.0);
}

vec3 teinte_cire(vec2 q) {
	float e = 1.1;
	float h = relief(q);
	vec3 n = normalize(vec3(h - relief(q + vec2(e, 0.0)), h - relief(q + vec2(0.0, e)), 1.5));
	// Le bord s'arrondit vers le papier.
	n = normalize(n + vec3(normalize(q + 0.001) * smoothstep(-9.0, 0.0, bord_cire(q)) * 0.9, 0.0));
	vec3 l = normalize(vec3(0.62, -0.46, 0.62));
	float d = max(dot(n, l), 0.0);
	float s = pow(max(dot(reflect(-l, n), vec3(0.0, 0.0, 1.0)), 0.0), 18.0);
	return cire * (0.42 + 0.95 * d) + vec3(1.0, 0.92, 0.80) * s * 0.26;
}

const float FOCALE = 4.0;

// Point d'un volet de longueur `h` qui tourne de `a` autour de son pli : x = distance latérale vraie, y = distance au pli.
vec2 volet(float lateral, float y, float a, float h) {
	float f = FOCALE * h;
	float s = sin(a);
	float bas = f * cos(a) + y * s;
	float v = abs(bas) < 0.0001 ? 1.0e5 : y * f / bas;
	return vec2(lateral * (f - v * s) / f, v);
}

// Volet du haut (1) ou du bas (0). Pli en accordéon : le haut se lève vers nous, le bas s'éloigne derrière le milieu.
vec4 volet_lettre(vec4 fond, bool du_haut) {
	float h = t.y / 3.0;
	float cx = t.x * 0.5;
	float a = du_haut ? plis.x : plis.y;
	vec2 v = volet(p.x - cx, du_haut ? h - p.y : p.y - 2.0 * h, du_haut ? a : -a, h);
	vec2 s = vec2(v.x + cx, du_haut ? h - v.y : 2.0 * h + v.y);
	float d = max(max(-v.y - 0.6, v.y - h), max(-s.x, s.x - t.x));
	float a_couvre = (v.y < -2.0 || v.y > h + 2.0) ? 0.0 : couvre(d);
	vec3 c = a < 1.5708 ? texture(page, clamp(s / t, 0.0, 1.0)).rgb * (1.0 - (du_haut ? 0.34 : 0.30) * sin(a))
		: feuille * (0.955 - 0.26 * sin(a)) * (1.0 - 0.10 * smoothstep(20.0, 0.0, v.y)) * (1.0 - 0.06 * smoothstep(14.0, 0.0, h - v.y));
	return dessus(fond, c, a_couvre);
}

vec4 lettre() {
	float h = t.y / 3.0;
	float cx = t.x * 0.5;
	// Ombre : silhouette de ce qui est déplié, plus loin et plus pâle quand la lettre est haute.
	float kh = FOCALE / (FOCALE - sin(plis.x));
	float kb = FOCALE / (FOCALE + sin(plis.y));
	float haut = h - max(0.0, h * cos(plis.x) * kh);
	float bas = 2.0 * h + max(0.0, h * cos(plis.y) * kb);
	float dec = mix(1.0, 2.4, hauteur);
	// Un volet en biais est plus large (il vient vers nous) ou plus étroit : son ombre aussi.
	float biais = p.y < h ? mix(1.0, kh, clamp((h - p.y) / max(h - haut, 1.0), 0.0, 1.0)) : mix(1.0, kb, clamp((p.y - 2.0 * h) / max(bas - 2.0 * h, 1.0), 0.0, 1.0));
	vec2 q = vec2(cx + (p.x - cx) / biais, p.y);
	float do_ = rectangle(q - vec2(-9.0, 11.0) * dec - vec2(0.0, haut), vec2(t.x, bas - haut), 3.0);
	float de_ = rectangle(q - vec2(-2.0, 3.0) - vec2(0.0, haut), vec2(t.x, bas - haut), 3.0);
	float large = mix(18.0, 34.0, hauteur);
	vec4 c = vec4(vec3(0.0), max(mix(0.42, 0.30, hauteur) * (1.0 - smoothstep(-large, large, do_)), 0.4 * (1.0 - smoothstep(-4.0, 5.0, de_))));
	// Le bas encore replié reste caché sous le milieu, puis descend par-dessous.
	if (plis.y >= 1.5708) c = volet_lettre(c, false);
	// Milieu, à plat.
	float d = max(rectangle(p, t, 2.0), max(h - p.y, p.y - 2.0 * h));
	vec3 col = texture(page, p / t).rgb;
	col *= 1.0 - 0.30 * clamp(sin(plis.x), 0.0, 1.0) * smoothstep(h * 0.9, 0.0, p.y - h) - 0.22 * clamp(sin(plis.y), 0.0, 1.0) * smoothstep(h * 0.9, 0.0, 2.0 * h - p.y);
	c = dessus(c, col, couvre(d));
	if (plis.y < 1.5708) c = volet_lettre(c, false);
	c = volet_lettre(c, true);
	return c;
}

vec4 tiroir() {
	// Vu de dessus : chant du bureau en haut, parois de noyer, fond de feutre vert.
	vec2 dim = vec2(1180.0, 640.0);
	vec2 q = p - vec2((t.x - dim.x) * 0.5, 74.0);
	float veines = bruit(vec2(p.x * 0.012, p.y * 0.35 + 3.0 * bruit(p * 0.01))) * 0.6 + bruit(vec2(p.x * 0.05, p.y * 1.3)) * 0.4;
	vec3 bois = mix(vec3(0.085, 0.048, 0.027), vec3(0.235, 0.135, 0.072), veines);
	float df = rectangle(q, dim, 10.0);
	float dp = rectangle(q + 34.0, dim + vec2(68.0, 74.0), 8.0);
	vec3 col = bois * 0.55;
	col *= 1.0 - 0.75 * (1.0 - smoothstep(0.0, 26.0, dp)); // le tiroir creuse son ombre
	vec3 paroi = bois * 1.25 * (1.0 + 0.5 * (1.0 - smoothstep(0.0, 3.0, abs(dp + 2.0))) + 0.25 * (1.0 - smoothstep(0.0, 3.0, abs(df - 2.0))));
	col = mix(col, paroi, couvre(dp));
	vec3 feutre = vec3(0.050, 0.120, 0.092) * (1.0 + 0.55 * (bruit(p * 0.9) - 0.5) + 0.35 * (bruit(p * vec2(0.16, 0.5)) - 0.5));
	// Les parois jettent leur ombre, surtout à droite, côté lampe.
	feutre *= 0.30 + 0.70 * smoothstep(0.0, 70.0, -df);
	feutre *= 0.62 + 0.38 * smoothstep(0.0, 130.0, dim.x - q.x);
	col = mix(col, feutre, couvre(df));
	// Le chant du bureau couvre l'arrière du tiroir.
	float plateau = 40.0 - p.y;
	col *= mix(0.25, 1.0, smoothstep(0.0, 60.0, -plateau));
	col = mix(col, bois * 1.5 * (1.0 + 0.9 * (1.0 - smoothstep(0.0, 3.5, abs(plateau - 2.0)))), smoothstep(-0.6, 0.6, plateau));
	return vec4(col, 1.0);
}

void fragment() {
	float voile = COLOR.a;
	vec4 c = vec4(0.0);
	float cx = t.x * 0.5;
	if (piece == 0) {
		float d = rectangle(p, t, 5.0);
		vec3 col = mix(interieur(p), papier * 0.86, smoothstep(-13.5, -12.5, d));
		col *= mix(0.92, 0.35, smoothstep(0.0, 150.0, p.y));
		c = vec4(col * (1.0 + 0.05 * fibres(p)), couvre(d));
	} else if (piece == 1) {
		vec2 v = volet(p.x - cx, p.y, angle, rabat);
		vec2 q = vec2(v.x + cx, v.y);
		float d = max(pointe(q, rabat + 16.0, 64.0), -v.y - 0.6);
		vec3 col;
		if (angle < 1.5708) {
			col = papier * (1.0 + 0.055 * fibres(q)) * (1.02 - 0.35 * sin(angle));
			col *= 1.0 + 0.10 * (1.0 - smoothstep(0.0, 2.2, abs(d + 1.4))) - 0.07 * smoothstep(-16.0, -2.0, d);
			col *= 1.0 - 0.12 * smoothstep(7.0, 0.0, v.y);
		} else {
			col = mix(interieur(q), papier * (1.0 + 0.05 * fibres(q)), smoothstep(-15.5, -14.5, d));
			col *= (1.0 - 0.35 * sin(angle)) * (0.97 - 0.22 * smoothstep(26.0, 0.0, v.y));
		}
		float a = (v.y < -2.0 || v.y > rabat + 20.0) ? 0.0 : couvre(d);
		c = vec4(col, a);
		if (brisure > 0.0 && angle < 1.5708) {
			vec2 s = vec2(q.x - cx, v.y - rabat + 4.0);
			float dc = max(bord_cire(s), s.y - fente(s.x));
			if (abs(s.x) < 80.0 && abs(s.y) < 80.0) c = dessus(c, teinte_cire(s) * (1.0 - 0.3 * sin(angle)), couvre(dc));
		}
	} else if (piece == 2) {
		float d = max(rectangle(p, t, 5.0), -pointe(p, 132.0, 90.0));
		vec3 col = papier * (1.0 + 0.055 * fibres(p));
		// Pattes de côté, puis grande patte du bas qui les recouvre.
		vec2 r = vec2(p.x, t.y - p.y);
		float patte = pointe(r, 268.0, 90.0);
		col *= mix(0.955, 1.0, smoothstep(1.0, -1.0, patte));
		col *= 1.0 - 0.11 * smoothstep(13.0, 0.0, patte) * step(0.0, patte);
		col *= 1.0 + 0.07 * (1.0 - smoothstep(0.0, 1.8, abs(patte + 1.2)));
		col *= 1.0 + 0.10 * (1.0 - smoothstep(0.0, 2.0, abs(d + 1.4)));
		// Ombre du rabat fermé, qui s'éteint quand il se lève.
		float ferme = max(cos(angle), 0.0);
		float o = pointe(p - vec2(-7.0, 9.0 + 26.0 * (1.0 - ferme)), rabat + 16.0, 64.0);
		col *= 1.0 - 0.34 * ferme * (1.0 - smoothstep(-14.0, 15.0 + 20.0 * (1.0 - ferme), o));
		c = vec4(col, couvre(d));
	} else if (piece == 3) {
		float d = bord_cire(p);
		float moitie = brisure > 0.0 ? fente(p.x) - p.y : -100.0;
		float ombre = (1.0 - smoothstep(-6.0, 11.0, max(bord_cire(p - vec2(-4.0, 6.0)), moitie))) * 0.42;
		c = dessus(vec4(0.0, 0.0, 0.0, ombre), teinte_cire(p), couvre(max(d, moitie)));
	} else if (piece == 4) {
		c = lettre();
	} else if (piece == 5) {
		float loin = rectangle(p - vec2(-12.0, 15.0) * mix(1.0, 1.9, hauteur), t, 8.0);
		float pres = rectangle(p - vec2(-2.0, 3.0), t, 8.0);
		float large = mix(26.0, 44.0, hauteur);
		c = vec4(vec3(0.0), max(mix(0.52, 0.40, hauteur) * (1.0 - smoothstep(-large, large, loin)), mix(0.55, 0.2, hauteur) * (1.0 - smoothstep(-3.0, 6.0, pres))));
	} else {
		c = tiroir();
	}
	vec2 q = p;
	vec3 lumiere = lampe(org + vec2(axe.x * q.x - axe.y * q.y, axe.y * q.x + axe.x * q.y));
	if (piece == 4) lumiere *= 1.0 + 0.03 * fibres(p);
	COLOR = vec4(c.rgb * lumiere, c.a * voile);
}
