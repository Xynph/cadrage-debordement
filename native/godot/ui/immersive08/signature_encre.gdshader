shader_type canvas_item;
// Encre de la signature (signature_joueur.gd). Une lettre : planche signature_lettres.png (R : forme, V : moment du geste) ;
// elle n'apparaît que jusqu'où la plume est passée. Le paraphe : un trait le long de `points`, affiné aux deux bouts.
#include "res://ui/immersive08/lettre_commun.gdshaderinc"
uniform bool paraphe = false;
uniform sampler2D planche : filter_linear, hint_default_black;
uniform vec4 zone; // case de la lettre dans la planche
uniform float largeur = 1.0; // côté de la case, en unités
uniform float avance = 1.0; // 0 à 1 : part du geste déjà tracée
uniform float u = 1.0;
uniform float graine = 0.0;
uniform vec2 points[32];
uniform float epais = 2.4;
varying vec2 p;

void vertex() { p = VERTEX / u; }

void fragment() {
	float a = 0.0;
	if (paraphe) {
		float fin = avance * 31.0;
		float d = 1.0e5;
		for (int i = 0; i < 31; i++) {
			float n = float(i);
			if (n >= fin) break;
			vec2 v = points[i + 1] - points[i];
			float k = clamp(dot(p - points[i], v) / max(dot(v, v), 0.0001), 0.0, min(1.0, fin - n));
			float s = (n + k) / 31.0;
			float w = epais * (0.30 + 0.70 * smoothstep(0.0, 0.10, s) * smoothstep(1.0, 0.62, s)) * (0.86 + 0.28 * sin(s * 15.0 + graine));
			d = min(d, distance(p, points[i] + v * k) - w);
		}
		a = 1.0 - smoothstep(-0.7, 0.7, d / max(fwidth(p.x) + fwidth(p.y), 0.0001) * 2.0);
	} else if (avance > 0.0) {
		vec2 q = zone.xy + UV * zone.zw;
		float r = (texture(planche, q).r * 255.0 - 128.0) / 127.0 * 7.0 * largeur / 80.0;
		a = clamp(r / max(length(vec2(dFdx(p.x), dFdy(p.x))), 0.0001) + 0.5, 0.0, 1.0);
		if (avance < 1.0) {
			ivec2 taille = textureSize(planche, 0);
			float moment = texelFetch(planche, ivec2(q * vec2(taille)), 0).g * 255.0 / 252.0;
			a *= step(moment, avance);
		}
	}
	// L'encre pâlit un peu par endroits, le grain du papier la mange à peine.
	COLOR.a *= a * (0.97 - 0.10 * bruit(p * 0.35 + graine) - 0.06 * bruit(p * 1.4));
}
