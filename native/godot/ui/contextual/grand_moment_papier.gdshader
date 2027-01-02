shader_type canvas_item;
// Papier des grands moments (journal, billet, tirage photo) : grain, pli, lumière venue du haut à droite, bords lissés.
// `ombre` > 0 : la pièce est l'ombre portée du papier, floue et sans matière.
uniform vec2 taille = vec2(100.0);
uniform vec3 papier : source_color = vec3(0.949, 0.925, 0.863);
uniform float grain = 0.03;
uniform float pli = 0.0;
uniform float ombre = 0.0;
uniform float perfore = 0.0;     // abscisse de la ligne perforée (0 : aucune)
uniform vec3 souche : source_color = vec3(0.3);
uniform float dechire = 0.0;     // bord droit déchiré (talon)
varying vec2 pos;

float alea(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float bruit(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(alea(i), alea(i + vec2(1.0, 0.0)), f.x), mix(alea(i + vec2(0.0, 1.0)), alea(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() { pos = UV * taille; }

void fragment() {
	if (ombre > 0.0) {
		vec2 d = min(pos, taille - pos) / ombre;
		vec2 a = smoothstep(vec2(0.0), vec2(1.0), d);
		COLOR = vec4(0.0, 0.0, 0.0, COLOR.a * a.x * a.y);
	} else {
		vec2 uv = pos / taille;
		vec3 c = papier;
		if (perfore > 0.0 && pos.x < perfore) c = souche;
		c *= 1.0 - grain * (bruit(pos * 0.9) * 0.6 + bruit(pos * 0.17) * 0.8);
		c *= mix(0.80, 1.03, clamp(uv.x * 0.45 + (1.0 - uv.y) * 0.6, 0.0, 1.0));
		if (pli > 0.0) {
			float y = pos.y - taille.y * pli;
			c *= 1.0 - 0.10 * exp(-abs(y) / 22.0) * step(y, 0.0) - 0.22 * exp(-abs(y) / 1.2);
			c *= 1.0 + 0.05 * exp(-abs(y - 3.0) / 4.0) * step(0.0, y);
		}
		vec2 d = min(pos, taille - pos);
		if (dechire > 0.0) d.x = min(pos.x, taille.x - 9.0 + 9.0 * bruit(vec2(pos.y * 0.14, dechire)) + 2.0 * bruit(vec2(pos.y * 0.7, dechire)) - pos.x);
		float a = clamp(min(d.x, d.y) / max(fwidth(pos.x), 0.0001) + 0.5, 0.0, 1.0);
		if (perfore > 0.0) {
			vec2 t = vec2(pos.x - perfore, mod(pos.y, 22.0) - 11.0);
			a *= smoothstep(3.0, 4.2, length(t));
			a *= smoothstep(19.0, 20.5, length(vec2(pos.x - perfore, pos.y))) * smoothstep(19.0, 20.5, length(vec2(pos.x - perfore, pos.y - taille.y)));
		}
		COLOR = vec4(c, COLOR.a * a);
	}
}
