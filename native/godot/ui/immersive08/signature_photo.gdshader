shader_type canvas_item;
// Tirage de la photo du joueur (signature_joueur.gd) : son portrait tel que le jeu le montre, sous la lampe de la table.
#include "res://ui/immersive08/signature_lampe.gdshaderinc"
uniform vec2 place; // centre de la photo dans le repère du tirage
uniform vec2 dim = vec2(400.0);
uniform float u = 1.0;
varying vec2 p;

void vertex() { p = VERTEX / u; }

void fragment() {
	vec3 c = texture(TEXTURE, p / dim).rgb;
	// Papier photo : grain léger, reflet en biais, coins un peu plus sombres.
	c *= 1.0 + 0.030 * (bruit(p * 1.9) - 0.5);
	c += vec3(0.030) * exp(-pow((p.x - p.y * 0.5 - dim.x * 0.42) / 46.0, 2.0));
	c *= 1.0 - 0.14 * smoothstep(0.52, 0.78, length(p / dim - 0.5));
	vec2 b = min(p, dim - p) / max(fwidth(p), vec2(0.0001));
	COLOR = vec4(c * lampe_table(place + p - dim * 0.5), COLOR.a * clamp(min(b.x, b.y), 0.0, 1.0));
}
