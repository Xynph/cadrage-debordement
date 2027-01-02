shader_type canvas_item;
// Encre de la lettre : chaque ligne un peu décalée et plus ou moins chargée, grain du papier au travers ; la signature
// se découvre de gauche à droite, en biais.
#include "res://ui/immersive08/lettre_commun.gdshaderinc"
uniform float pas = 1000.0; // hauteur d'une ligne, en pixels
uniform float graine = 0.0;
uniform float u = 1.0;
uniform float devoile = 100000.0; // jusqu'où la plume est passée, en unités
varying vec2 p;

void vertex() {
	float ligne = floor(VERTEX.y / pas) + graine;
	VERTEX += (vec2(hasard(vec2(ligne, 3.1)), hasard(vec2(ligne, 7.7))) - 0.5) * vec2(3.0, 1.2) * u;
	p = VERTEX;
}

void fragment() {
	vec2 q = p / u;
	float ligne = floor(p.y / pas) + graine;
	COLOR.a *= 0.94 - 0.10 * hasard(vec2(ligne, 1.3)) - 0.10 * bruit(q * 1.1);
	COLOR.a *= 1.0 - smoothstep(devoile - 18.0, devoile, q.x + q.y * 0.27);
}
