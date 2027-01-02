// Lampe de la scène de la signature : même lumière pour la table, les papiers, le maillot et la photo.
#include "res://ui/immersive08/lettre_commun.gdshaderinc"
uniform vec2 org; // centre de la pièce sur la table
uniform vec2 axe = vec2(1.0, 0.0);
uniform vec2 lampe_ou = vec2(150.0, -110.0);

vec3 lampe_table(vec2 q) {
	vec2 ou = org + vec2(axe.x * q.x - axe.y * q.y, axe.y * q.x + axe.x * q.y);
	return mix(vec3(1.05, 1.0, 0.935), vec3(0.44, 0.45, 0.47), smoothstep(330.0, 1300.0, distance(ou, lampe_ou)));
}
