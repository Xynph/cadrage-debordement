shader_type canvas_item;
// Photo officielle d'une signature (signature_joueur.gd) : le visage du joueur, détouré de son fond de studio, dans le
// maillot du club (carte d'ombres de la banque, ui/tenue_club.gd), devant un fond aux couleurs du club.
// TEXTURE : portrait carré tel que le jeu l'affiche. Repère de la photo : largeur 1, origine en haut à gauche.
#include "res://ui/immersive08/lettre_commun.gdshaderinc"
uniform int fond_gris = 1; // studio du portrait : 1 gris clair, 0 vert sombre ; 2 photo d'un pack, montrée telle quelle
uniform vec2 dim = vec2(400.0, 480.0); // place de la photo, en unités
uniform float u = 1.0;
uniform float cadrage = 0.86; // largeur du portrait dans la photo
uniform float cou = 0.48; // largeur du cou (ou des cheveux) dans le portrait : règle la taille du maillot
uniform sampler2D tunique : hint_default_transparent, filter_linear_mipmap;
uniform sampler2D masque : hint_default_white, filter_linear_mipmap;
uniform sampler2D dessin : hint_default_transparent, filter_linear_mipmap; // maillot dessiné d'un club créé
uniform bool dessine = false;
uniform vec3 couleur_base : source_color = vec3(0.12, 0.36, 0.26);
uniform vec3 couleur_motif : source_color = vec3(0.91, 0.90, 0.86);
uniform float gris_moyen = 0.62;
uniform vec3 teinte : source_color = vec3(0.10, 0.16, 0.14); // fond
uniform int decor = 0; // 0 mur aux blasons, 1 stade, 2 grand blason
uniform sampler2D blason : hint_default_transparent, filter_linear_mipmap;
uniform sampler2D stade : hint_default_black, filter_linear_mipmap;
uniform float stade_ratio = 1.78;
uniform vec4 stade_zone = vec4(0.0, 0.0, 1.0, 1.0); // la vue peut être une case d'une planche
uniform bool bandeau = false; // bas assombri pour y lire le nom
varying vec2 p;

void vertex() { p = VERTEX / u; }

vec3 mur(vec2 q, float h) {
	vec2 c = vec2(0.5, 0.40);
	float r = length(q - c);
	vec3 col = teinte * (1.75 - 1.35 * smoothstep(0.0, 0.95, r));
	if (decor == 1) {
		float large = h * stade_ratio;
		vec3 s = vec3(0.0);
		for (int i = 0; i < 12; i++) {
			float a = float(i) * 2.39996;
			vec2 v = vec2(0.5 + (q.x - 0.5) / large, q.y / h) + vec2(cos(a), sin(a)) * sqrt(float(i) / 12.0) * vec2(0.010, 0.016);
			s += textureLod(stade, stade_zone.xy + clamp(v, 0.01, 0.99) * stade_zone.zw, 0.0).rgb;
		}
		s /= 12.0;
		return mix(s, teinte * 1.6, 0.30) * (0.80 - 0.35 * smoothstep(0.2, 0.9, r));
	}
	vec2 b;
	float force;
	if (decor == 2) {
		b = (q - vec2(0.5, 0.36)) / 0.92 + 0.5;
		force = 0.16;
	} else {
		vec2 pas = vec2(0.25, 0.25);
		float rang = floor(q.y / pas.y);
		vec2 m = vec2(fract(q.x / pas.x + 0.5 * mod(rang, 2.0)), fract(q.y / pas.y));
		b = (m - 0.5) / 0.52 + 0.5;
		force = 0.34;
	}
	if (b.x > 0.0 && b.x < 1.0 && b.y > 0.0 && b.y < 1.0) {
		vec4 e = textureLod(blason, b, decor == 2 ? 1.0 : 2.0);
		float l = dot(e.rgb, vec3(0.3, 0.6, 0.1));
		col = mix(col, teinte * (1.1 + 3.4 * l) + vec3(0.02), e.a * force);
	}
	return col;
}

// Tissu du maillot : couleur du club ombrée par les plis de la banque.
vec4 tissu(vec2 j) {
	if (j.x < 0.0 || j.x > 1.0 || j.y < 0.0 || j.y > 1.0) return vec4(0.0);
	vec4 carte = texture(tunique, j);
	float lum = dot(carte.rgb, vec3(0.299, 0.587, 0.114));
	float ombre = lum / gris_moyen;
	float m = smoothstep(0.42, 0.58, texture(masque, j).r);
	vec3 c = mix(couleur_motif, couleur_base, m);
	if (dessine) {
		// Col et poignets : le blanc du masque les donne (resserré sur le col) ; le reste vient du dessin du manager.
		vec4 d = texture(dessin, j);
		vec3 corps = mix(couleur_base, d.rgb / max(d.a, 0.001), smoothstep(0.5, 0.9, d.a));
		float pres = max(1.0 - smoothstep(0.146, 0.150, abs(j.x - 0.5)), step(0.30, abs(j.x - 0.5)));
		c = mix(corps, couleur_motif, m * pres);
	}
	return vec4(clamp(c * min(ombre, 1.06) + max(ombre - 1.0, 0.0) * vec3(0.32), 0.0, 1.0), carte.a);
}

void fragment() {
	vec2 q = p / dim.x;
	float h = dim.y / dim.x;
	vec3 col = mur(q, h);
	float haut = -0.018;
	vec2 f = (q - vec2(0.5 - cadrage * 0.5, haut)) / cadrage;
	if (fond_gris == 2) {
		float k = max(1.0, h);
		vec4 brut = texture(TEXTURE, vec2(0.5 + (q.x - 0.5) / k, q.y / k));
		COLOR = vec4(mix(col, brut.rgb, brut.a), COLOR.a);
	} else {
		float taille = cadrage * cou / 0.250;
		vec2 j = (q - vec2(0.5 - taille * 0.5, haut + cadrage * 0.757 - taille * 0.095)) / taille;
		float cote = abs(j.x - 0.5);
		vec4 t = tissu(j);
		// Ombre du joueur sur le mur.
		col *= 1.0 - 0.35 * (1.0 - smoothstep(0.30, 0.62, length((q - vec2(0.47, 0.50)) * vec2(1.0, 0.72))));
		// Intérieur du col, derrière le cou.
		float interieur = t.a * (1.0 - smoothstep(0.21, 0.225, j.y)) * (1.0 - smoothstep(0.135, 0.145, cote));
		col = mix(col, t.rgb * 0.45, interieur);
		if (f.x > 0.018 && f.x < 0.982 && f.y > 0.018 && f.y < 0.985) {
			vec3 v = texture(TEXTURE, f).rgb;
			float a;
			float dedans = 1.0 - smoothstep(0.80, 1.0, length((f - vec2(0.5, 0.47)) / vec2(0.20, 0.31)));
			// Sous le menton, le cou rentre dans le col ; les cheveux longs et la barbe restent devant.
			float ouvert = mix(0.34, cou * 0.44, smoothstep(0.66, 0.765, f.y));
			float gorge = 1.0 - smoothstep(ouvert - 0.014, ouvert + 0.006, abs(f.x - 0.5));
			float peau = smoothstep(0.24, 0.34, dot(v, vec3(0.299, 0.587, 0.114)));
			if (fond_gris == 1) {
				vec3 studio = mix(texture(TEXTURE, vec2(0.045, 0.05)).rgb, texture(TEXTURE, vec2(0.955, 0.05)).rgb, f.x);
				float l = (v.r + v.g + v.b) / 3.0;
				float toile = smoothstep(0.0, 0.035, v.b - v.r + 0.004) * smoothstep(0.60, 0.68, f.y) * (1.0 - smoothstep(0.34, 0.50, l));
				a = max(max(clamp((distance(v, studio) - 0.085) / 0.27, 0.0, 1.0), smoothstep(0.05, 0.11, v.r - v.b)), dedans) * (1.0 - toile);
				a *= mix(1.0, gorge, max(peau * step(0.66, f.y), smoothstep(0.80, 0.84, f.y)));
				// Mèches : on retire la part de studio vue au travers.
				v = clamp((v - studio * (1.0 - a)) / max(a, 0.18), 0.0, 1.0);
			} else {
				a = max(1.0 - smoothstep(0.0, 0.025, v.g - v.r), dedans);
				a *= mix(1.0, gorge, step(0.66, f.y));
			}
			// Le menton et le col ombrent le cou.
			v *= 1.0 - 0.42 * smoothstep(0.72, 0.88, f.y);
			col = mix(col, v, a * (1.0 - smoothstep(0.97, 0.985, f.y)));
		}
		// Devant du maillot, ouvert en V sur le cou.
		float bord = j.y < 0.075 ? mix(0.128, 0.108, clamp((j.y - 0.055) / 0.020, 0.0, 1.0)) : 0.108 * (1.0 - clamp((j.y - 0.075) / 0.140, 0.0, 1.0));
		float devant = j.y > 0.215 ? 1.0 : smoothstep(-0.004, 0.004, cote - bord);
		devant *= smoothstep(0.060, 0.072, j.y + step(0.125, cote) * 0.1);
		float lumiere = 1.14 - 0.34 * smoothstep(0.25, 1.0, length(q - vec2(0.42, 0.45)));
		col = mix(col, t.rgb * lumiere, t.a * devant);
		COLOR = vec4(col, COLOR.a);
	}
	// Tirage : grain léger, coins un peu plus sombres.
	COLOR.rgb *= 1.0 + 0.035 * (bruit(p * 1.9) - 0.5);
	COLOR.rgb *= 1.0 - 0.18 * smoothstep(0.55, 1.0, length((q - vec2(0.5, h * 0.5)) / vec2(1.0, h)) * 1.4);
	if (bandeau) COLOR.rgb = mix(COLOR.rgb, teinte * 0.42, 0.95 * smoothstep(0.66, 0.84, q.y / h));
	// Bords lissés quand le tirage est de travers.
	vec2 b = min(p, dim - p) / max(fwidth(p), vec2(0.0001));
	COLOR.a *= clamp(min(b.x, b.y), 0.0, 1.0);
}
