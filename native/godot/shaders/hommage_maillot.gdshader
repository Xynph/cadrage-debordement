shader_type canvas_item;
// Maillot du joueur, plié puis déplié : le bas et les manches passent derrière le torse. `bas` et `manches` : 0 plié, 1 à plat ;
// `couche` : 0 posé sur le banc (vu d'en haut), 1 debout. Une seule texture, rendue à part (nom et numéro compris).
uniform float bas = 1.0;
uniform float manches = 1.0;
uniform float couche = 1.0;
uniform float lumiere = 1.0;
uniform float flou = 0.0;
uniform vec4 uni : source_color = vec4(0.0, 0.0, 0.0, 0.0);
const float PLI = 0.56;
const float COTE = 0.255;
const float HAUT = 0.085;

vec4 lire(sampler2D t, vec2 uv) {
	float ombre = 1.0;
	// Couché sur le banc : vraie perspective, le col au fond, le pli devant.
	if (couche < 1.0 && uv.y <= PLI) {
		float r = mix(0.80, 1.0, couche), h = clamp((uv.y - HAUT) / (PLI - HAUT), 0.0, 1.0), w = mix(r, 1.0, h);
		uv.x = (uv.x - 0.5) / w + 0.5;
		if (uv.y > HAUT) uv.y = HAUT + h / w * (PLI - HAUT);
		// Le pli de devant s'arrondit et prend la lumière, le fond s'éteint un peu.
		float plat = 1.0 - couche;
		ombre *= 1.0 + plat * (0.16 * smoothstep(0.80, 0.94, h) - 0.34 * smoothstep(0.95, 1.0, h) - 0.14 * (1.0 - h));
	}
	if (uv.y > PLI) {
		float s = max(0.0001, bas);
		float v = (uv.y - PLI) / s;
		if (PLI + v > 1.0) return vec4(0.0);
		uv.y = PLI + v;
		ombre *= mix(0.45, 1.0, bas * bas) * mix(mix(0.72, 1.0, smoothstep(0.0, 0.1, v)), 1.0, clamp(bas, 0.0, 1.0));
	}
	float g = COTE - uv.x, d = uv.x - (1.0 - COTE), e = max(g, d);
	if (e > 0.0) {
		float s = max(0.0001, manches);
		e /= s;
		if (e > COTE) return vec4(0.0);
		uv.x = g > 0.0 ? COTE - e : 1.0 - COTE + e;
		ombre *= mix(0.4, 1.0, manches * manches);
	} else {
		// Arrondi du pli tant que les manches sont rabattues.
		ombre *= mix(smoothstep(0.0, 0.03, -e) * 0.45 + 0.55, 1.0, manches);
	}
	vec4 c = textureLod(t, uv, 0.0);
	return vec4(c.rgb * ombre, c.a);
}
void fragment() {
	vec4 c;
	if (flou > 0.0) {
		c = vec4(0.0); float n = 0.0;
		for (int i = -3; i <= 3; i++) for (int j = -3; j <= 3; j++) {
			vec2 o = vec2(float(i), float(j)) / 3.0;
			float w = max(0.0, 1.2 - dot(o, o));
			c += lire(TEXTURE, UV + o * flou) * w; n += w;
		}
		c /= n;
	} else c = lire(TEXTURE, UV);
	vec3 rgb = c.rgb / max(c.a, 0.001);
	if (flou <= 0.0) rgb = c.rgb;
	rgb = mix(rgb * lumiere, uni.rgb, uni.a);
	COLOR = vec4(rgb, c.a * COLOR.a);
}
