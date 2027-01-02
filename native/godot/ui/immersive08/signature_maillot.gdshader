shader_type canvas_item;
// Maillot du club posé sur la table de la signature, à plat ou plié : carte d'ombres de la banque (ui/tenue_club.gd) aux
// couleurs et au motif du club, ou dessin du manager sur le même tissu.
#include "res://ui/immersive08/signature_lampe.gdshaderinc"
uniform sampler2D carte_ombres : hint_default_transparent, filter_linear;
uniform sampler2D masque : hint_default_white, filter_linear;
uniform sampler2D dessin : hint_default_transparent, filter_linear;
uniform bool dessine = false;
uniform bool plie = false;
uniform vec3 couleur_base : source_color = vec3(0.12, 0.36, 0.26);
uniform vec3 couleur_motif : source_color = vec3(0.91, 0.90, 0.86);
uniform float gris_moyen = 0.62;
uniform float cote = 640.0; // côté de l'image du maillot, en unités
uniform float marge = 60.0;
uniform float hauteur = 0.0;
uniform float u = 1.0;
varying vec2 p;

void vertex() { p = VERTEX / u - vec2(cote * 0.5 + marge); }

const vec2 PLI_C = vec2(0.5, 0.330); // pièce pliée : ce qu'on voit du maillot
const vec2 PLI_T = vec2(0.500, 0.540);

float boite(vec2 q, vec2 dim, float r) {
	vec2 d = abs(q) - dim * 0.5 + r;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

float forme(vec2 j) {
	if (j.x < 0.0 || j.x > 1.0 || j.y < 0.0 || j.y > 1.0) return 0.0;
	float a = textureLod(carte_ombres, j, 0.0).a;
	if (plie) a *= 1.0 - smoothstep(-0.0016, 0.0016, boite(j - PLI_C, PLI_T, 0.022));
	return a;
}

void fragment() {
	vec2 j = p / cote + 0.5;
	vec2 porte = vec2(axe.x * -8.0 + axe.y * 10.0, axe.y * 8.0 + axe.x * 10.0) * mix(1.0, 3.4, hauteur) * (plie ? 1.5 : 0.8);
	float flou = mix(plie ? 15.0 : 9.0, 40.0, hauteur);
	float o = 0.0;
	for (int i = 0; i < 20; i++) {
		float a = float(i) * 2.39996;
		o += forme((p - porte + vec2(cos(a), sin(a)) * sqrt((float(i) + 0.5) / 20.0) * flou) / cote + 0.5);
	}
	vec4 c = vec4(vec3(0.0), o / 20.0 * mix(0.52, 0.34, hauteur));
	if (plie) {
		// L'épaisseur du reste du maillot, replié dessous.
		float dos = forme(j - vec2(0.006, 0.011));
		c = mix(c, vec4(couleur_base * 0.34, 1.0), dos);
	}
	if (j.x > 0.0 && j.x < 1.0 && j.y > 0.0 && j.y < 1.0) {
		vec4 carte = texture(carte_ombres, j);
		float ombre = dot(carte.rgb, vec3(0.299, 0.587, 0.114)) / gris_moyen;
		float m = smoothstep(0.42, 0.58, texture(masque, j).r);
		vec3 t = mix(couleur_motif, couleur_base, m);
		if (dessine) {
			vec4 d = texture(dessin, j);
			vec3 corps = mix(couleur_base, d.rgb / max(d.a, 0.001), smoothstep(0.5, 0.9, d.a));
			float pres = max(1.0 - smoothstep(0.146, 0.150, abs(j.x - 0.5)), step(0.30, abs(j.x - 0.5)));
			t = mix(corps, couleur_motif, m * pres);
		}
		// Tissu clair : des plis d'un tiers moins marqués, sinon on dirait du plâtre froissé.
		ombre = mix(ombre, 1.0, 0.34 * smoothstep(0.55, 0.80, dot(t, vec3(0.299, 0.587, 0.114))));
		vec3 tissu = t * pow(min(ombre, 1.12), 1.25) + max(ombre - 1.0, 0.0) * vec3(0.30);
		tissu *= 1.0 + 0.05 * (bruit(p * vec2(1.6, 0.8)) - 0.5);
		if (plie) {
			float d = boite(j - PLI_C, PLI_T, 0.022);
			tissu *= 1.0 - 0.34 * smoothstep(-0.030, 0.0, d); // le bord s'arrondit
			tissu *= 1.0 + 0.10 * exp(-pow((d + 0.034) / 0.012, 2.0));
		}
		c = mix(c, vec4(tissu, 1.0), forme(j));
	}
	COLOR = vec4(c.rgb * lampe_table(p), c.a * COLOR.a);
}
