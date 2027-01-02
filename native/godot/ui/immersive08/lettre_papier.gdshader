shader_type canvas_item;
// Papiers posés sur le bureau (lettre, photos, billet) : même lampe pour tous, grain, bords d'image lissés sous rotation.
#include "res://ui/immersive08/lettre_commun.gdshaderinc"
uniform vec2 org; // coin du contrôle, en unités du bureau
uniform vec2 axe = vec2(1.0, 0.0); // cosinus et sinus de son angle
uniform float u = 1.0; // pixels par unité
uniform float force = 1.0; // 0 : aplat (la lettre photographiée pour son dépliage reçoit la lumière plus tard)
uniform float grain = 0.03;
uniform vec2 taille = vec2(0.0); // > 0 : image, bords lissés
uniform vec4 bande : source_color = vec4(0.0);
uniform float bande_l = 0.0;
varying vec2 p;

void vertex() { p = VERTEX; }

void fragment() {
	vec4 c = COLOR;
	vec2 q = p / u;
	if (bande_l > 0.0) {
		c.rgb = mix(c.rgb, bande.rgb, 1.0 - smoothstep(bande_l - 0.7, bande_l + 0.7, q.x));
		// Souche : une encoche ronde en haut et en bas du pointillé.
		float h = taille.y / u;
		float e = min(distance(q, vec2(bande_l, 0.0)), distance(q, vec2(bande_l, h))) - 10.0;
		c.a *= smoothstep(-0.7, 0.7, e);
	}
	vec3 lumiere = lampe(org + vec2(axe.x * q.x - axe.y * q.y, axe.y * q.x + axe.x * q.y));
	c.rgb *= mix(vec3(1.0), lumiere * (1.0 + grain * fibres(q)), force);
	if (taille.x > 0.0 && bande_l <= 0.0) {
		vec2 d = min(p, taille - p) / max(fwidth(p), vec2(0.0001));
		c.a *= clamp(min(d.x, d.y), 0.0, 1.0);
	}
	COLOR = c;
}
