shader_type canvas_item;
// Le coin du vestiaire où l'on accroche le maillot : lambris de bois sombre, banc, lumières qui s'allument une à une.
// Coordonnées en unités du gabarit (2560 × 1440) ; `lampes` : x, y, rayon, intensité.
uniform vec2 taille = vec2(2560.0, 1440.0);
uniform vec2 origine = vec2(0.0);
uniform float unite = 1.0;
uniform vec4 lampes[5];
uniform float ambiance = 1.0;
uniform vec4 club : source_color = vec4(0.1, 0.3, 0.2, 1.0);
const float BANC = 1012.0;
const float TRANCHE = 1214.0;
const float SOUS = 1284.0;

float alea(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float bruit(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(alea(i), alea(i + vec2(1.0, 0.0)), f.x), mix(alea(i + vec2(0.0, 1.0)), alea(i + vec2(1.0, 1.0)), f.x), f.y);
}
float nappe(vec2 p) { return bruit(p) * 0.5 + bruit(p * 2.1) * 0.3 + bruit(p * 4.3) * 0.2; }
// Bois veiné dans le sens `p.y`.
vec3 bois(vec2 p, float graine, vec3 clair, vec3 sombre) {
	float onde = nappe(vec2(p.x * 0.012 + graine * 7.0, p.y * 0.0016 + graine * 3.0));
	float veine = 0.5 + 0.5 * sin((p.x * 0.055 + onde * 22.0 + graine * 9.0));
	float fibre = bruit(vec2(p.x * 0.55, p.y * 0.012 + graine * 50.0));
	float t = clamp(veine * 0.45 + fibre * 0.4 + onde * 0.25, 0.0, 1.0);
	return mix(sombre, clair, t);
}
void fragment() {
	vec2 p = (UV * taille - origine) / unite;
	vec3 clair = vec3(0.262, 0.172, 0.104), sombre = vec3(0.112, 0.070, 0.043);
	vec3 c; float relief = 1.0; float brillance = 0.0;
	if (p.y < BANC) {
		float large = 186.0;
		float k = floor(p.x / large), x = fract(p.x / large) * large;
		c = bois(vec2(x, p.y), alea(vec2(k, 3.0)), clair, sombre) * (0.84 + 0.3 * alea(vec2(k, 9.0)));
		// Rainure et chanfrein entre deux lames.
		float bord = min(x, large - x);
		relief = smoothstep(0.0, 7.0, bord) * 0.8 + 0.2;
		brillance = (1.0 - smoothstep(1.5, 5.0, abs(x - 9.0))) * 0.06;
		// Ombre du mur au ras du banc.
		relief *= mix(0.42, 1.0, smoothstep(0.0, 90.0, BANC - p.y));
	} else if (p.y < TRANCHE) {
		// Plateau vu de trois quarts : deux lames, les veines serrées au loin.
		float h = (p.y - BANC) / (TRANCHE - BANC);
		float fond_ = h / mix(1.5, 1.0, h);
		c = bois(vec2(fond_ * 300.0, p.x), h < 0.44 ? 2.7 : 6.2, clair * 1.7, sombre * 1.65);
		relief = mix(0.38, 1.10, smoothstep(0.0, 0.5, h)) * (0.35 + 0.65 * smoothstep(0.0, 0.014, abs(h - 0.44)));
	} else if (p.y < SOUS) {
		c = bois(vec2(p.y, p.x), 5.1, clair * 1.25, sombre * 1.2);
		relief = mix(0.95, 0.5, smoothstep(TRANCHE, SOUS, p.y));
		brillance = (1.0 - smoothstep(0.0, 4.0, p.y - TRANCHE)) * 0.16;
	} else {
		c = bois(vec2(mod(p.x, 186.0), p.y), alea(vec2(floor(p.x / 186.0), 4.0)), clair * 0.6, sombre * 0.6);
		relief = mix(0.12, 0.5, smoothstep(SOUS, SOUS + 200.0, p.y));
	}
	vec3 lumiere = vec3(0.27, 0.27, 0.28) * ambiance;
	for (int i = 0; i < 5; i++) {
		vec2 d = (p - lampes[i].xy) / max(1.0, lampes[i].z);
		// Cône qui tombe d'un spot placé au-dessus : plus large vers le bas.
		d.x /= 0.62 + clamp(d.y + 0.8, 0.0, 2.0) * 0.42;
		d.y *= d.y > 0.0 ? 0.72 : 1.15;
		float a = exp(-dot(d, d) * 1.9);
		lumiere += vec3(1.0, 0.84, 0.64) * a * lampes[i].w;
	}
	c = (c * relief + brillance) * lumiere * 2.1;
	vec2 v = UV * 2.0 - 1.0;
	c *= 1.0 - 0.34 * smoothstep(0.55, 1.5, length(v));
	// Tramage contre les paliers du sombre.
	c += (alea(FRAGCOORD.xy) - 0.5) / 255.0;
	COLOR = vec4(c, 1.0);
}
