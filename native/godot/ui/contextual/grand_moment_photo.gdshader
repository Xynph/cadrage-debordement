shader_type canvas_item;
// Photo de la banque en plein cadre pour les grands moments : vrai maillot du club (motif, manches, short et chaussettes posés par
// grand_moment_tenue.gd), avance de caméra, premier plan qui bouge plus que le fond, lumière qui s'allume, flashs dans la tribune
// et bords lissés quand la photo est posée de travers.
const int PIECES = 48;
uniform bool maillots = false;
uniform sampler2D masque : filter_linear;         // V : bord adouci du tissu ; B : bord élargi, pour les tissus foncés
uniform sampler2D numeros : filter_nearest;       // R : numéro de la pièce x 4
uniform vec4 piece_a[PIECES];                     // origine x, y ; genre ; cambrure
uniform vec4 piece_b[PIECES];                     // repère inverse
uniform sampler2D tissu_corps : filter_linear;
uniform sampler2D tissu_short : filter_linear;
uniform sampler2D tissu_bas : filter_linear;
uniform bool dessine = false;                     // club créé : le tissu porte ses couleurs ; sinon masque blanc (base) et noir (motif)
uniform bool face_miroir = false;
uniform vec4 base_corps : source_color = vec4(1.0);
uniform vec4 motif_corps : source_color = vec4(1.0);
uniform vec4 base_short : source_color = vec4(1.0);
uniform vec4 motif_short : source_color = vec4(1.0);
uniform vec4 base_bas : source_color = vec4(1.0);
uniform vec4 motif_bas : source_color = vec4(1.0);
uniform vec4 place_corps = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 place_short = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 place_bas = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 manche_haut = vec4(0.2);              // épaule : bord du dehors, bord du corps
uniform vec4 manche_bas = vec4(0.2);               // poignet : bord du dehors, bord du corps
uniform float gris = 0.46;
uniform float gris_short = 0.46;                  // shorts plus éclairés que les maillots sur certaines photos
uniform vec2 taille = vec2(1920.0, 1080.0);
uniform vec2 centre = vec2(0.5);
uniform float zoom = 1.1;
uniform vec2 pan = vec2(0.0);
uniform float horizon = 0.5;
uniform float clarte = 1.0;
uniform float couleur = 1.0;
uniform vec3 teinte = vec3(1.0);
uniform vec4 lampe = vec4(0.7, 0.2, 0.5, 0.0);   // x, y (photo), rayon, force
uniform vec3 lampe_teinte : source_color = vec3(1.0, 0.86, 0.62);
uniform vec4 tribune = vec4(0.0);                // zone des flashs : x0, y0, x1, y1 (photo)
uniform float flashs = 0.0;
uniform float temps = 0.0;
uniform float voile = 0.0;                       // ombre à gauche, pour le texte
uniform float bas = 0.0;                         // ombre en bas
uniform float flou = 0.0;                        // fond hors de la mise au point, en pixels de la photo

float alea(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// Couleur du tissu en un point de la photo (pixels) : la pièce, sa place dans le maillot du jeu, son motif.
vec3 tissu(vec2 p, int k, float pli) {
	vec4 a = piece_a[k], b = piece_b[k];
	vec2 d = p - a.xy;
	vec2 q = vec2(dot(b.xy, d), dot(b.zw, d));
	q.y -= a.w * 4.0 * (0.25 - (q.x - 0.5) * (q.x - 0.5));
	// Le motif suit un peu les plis.
	q += vec2(0.010, 0.014) * pli;
	q = clamp(q, vec2(0.02), vec2(0.98));
	int genre = int(a.z + 0.5);
	if (genre == 4) {
		float m = textureLod(tissu_short, mix(place_short.xy, place_short.zw, q), 0.0).r;
		return mix(motif_short.rgb, base_short.rgb, smoothstep(0.35, 0.65, m));
	}
	if (genre == 5) {
		vec4 c = textureLod(tissu_bas, mix(place_bas.xy, place_bas.zw, q), 0.0);
		return dessine ? c.rgb : mix(motif_bas.rgb, base_bas.rgb, smoothstep(0.35, 0.65, c.r));
	}
	vec2 uv;
	if (genre == 2 || genre == 3) {
		uv = mix(mix(manche_haut.xy, manche_haut.zw, q.x), mix(manche_bas.xy, manche_bas.zw, q.x), q.y);
		if (genre == 3) uv.x = 1.0 - uv.x;
	} else {
		// Le col ne déborde pas sur les épaules.
		if (abs(q.x - 0.5) > 0.17) q.y = max(q.y, 0.11);
		uv = mix(place_corps.xy, place_corps.zw, q);
		if (genre == 6 && face_miroir) uv.x = 1.0 - uv.x;
	}
	vec4 c = textureLod(tissu_corps, uv, 0.0);
	return dessine ? c.rgb : mix(motif_corps.rgb, base_corps.rgb, smoothstep(0.35, 0.65, c.r));
}

void fragment() {
	vec2 t = vec2(textureSize(TEXTURE, 0));
	float r = taille.x / taille.y, q = t.x / t.y;
	vec2 vue = r < q ? vec2(r / q, 1.0) : vec2(1.0, q / r);
	vec2 marge = vec2(0.5) - 0.5 * vue / zoom;
	vec2 c = vec2(0.5) + clamp(centre - 0.5, -marge, marge);
	vec2 uv = c + (UV - 0.5) * vue / zoom;
	float devant = smoothstep(horizon, 1.0, uv.y);
	uv += pan * (0.25 + 0.75 * devant);
	uv = clamp(uv, vec2(0.001), vec2(0.999));
	vec3 p = texture(TEXTURE, uv).rgb;
	if (flou > 0.0) {
		// Spirale de 24 points : un flou rond, sans barres.
		for (int i = 1; i <= 24; i++) {
			float a = float(i) * 2.39996;
			p += texture(TEXTURE, clamp(uv + vec2(cos(a), sin(a)) * sqrt(float(i) / 24.0) * flou / t, vec2(0.001), vec2(0.999))).rgb;
		}
		p /= 25.0;
	}
	float lum = dot(p, vec3(0.299, 0.587, 0.114));
	if (maillots) {
		float sat = max(p.r, max(p.g, p.b)) - min(p.r, min(p.g, p.b));
		float tissu_ici = texture(masque, uv).g;
		float n = tissu_ici * (1.0 - smoothstep(0.07, 0.18, sat));
		// La silhouette des tenues grises a des marches d'un pixel : adoucies juste sur le bord.
		float lisiere = clamp(4.0 * tissu_ici * (1.0 - tissu_ici), 0.0, 1.0) * 0.85;
		if (lisiere > 0.02) {
			vec2 px = 1.3 / t;
			p = mix(p, (texture(TEXTURE, uv + px).rgb + texture(TEXTURE, uv - px).rgb + texture(TEXTURE, uv + vec2(px.x, -px.y)).rgb + texture(TEXTURE, uv + vec2(-px.x, px.y)).rgb) * 0.25, lisiere);
			lum = dot(p, vec3(0.299, 0.587, 0.114));
			n = tissu_ici;
		}
		int k = int(texture(numeros, uv).r * 255.0 / 4.0 + 0.5) - 1;
		float large = texture(masque, uv).b * (1.0 - smoothstep(0.5, 0.9, tissu_ici));
		if (max(n, large) > 0.004 && k >= 0) {
			vec2 ici = uv * t;
			vec2 e = fwidth(ici) * 0.3;
			float pli = clamp(lum / gris - 1.0, -0.6, 0.6);
			vec3 c = (tissu(ici + e, k, pli) + tissu(ici - e, k, pli) + tissu(ici + vec2(e.x, -e.y), k, pli) + tissu(ici + vec2(-e.x, e.y), k, pli)) * 0.25;
			float l = dot(c, vec3(0.299, 0.587, 0.114));
			// Tissu foncé : il couvre tout le bord, sinon le gris de la photo l'entoure d'un liseré clair.
			n = mix(n, max(smoothstep(0.0, 0.22, n), large), 1.0 - smoothstep(0.05, 0.30, l));
			float clair = int(piece_a[k].z + 0.5) == 4 ? gris_short : gris;
			// Un noir garde un peu de matière ; un maillot clair n'atteint le blanc que sous les projecteurs.
			c = mix(c, c + vec3(0.055), 1.0 - smoothstep(0.0, 0.16, l));
			float o = lum / (clair * (1.0 + 0.42 * smoothstep(0.35, 0.85, l)));
			o = pow(max(o, 0.0), 1.45);
			p = mix(p, c * mix(0.76, 0.98, smoothstep(0.45, 0.9, l)) * min(o, 1.25) + clamp(o - 1.0, 0.0, 0.8) * vec3(0.10), n);
		}
	}
	lum = dot(p, vec3(0.299, 0.587, 0.114));
	p = mix(vec3(lum), p, couleur) * clarte * teinte;
	// Projecteur : il relève ce qui est déjà éclairé, puis un halo léger dans l'air.
	vec2 ecart = (uv - lampe.xy) * vec2(q, 1.0);
	float halo = exp(-dot(ecart, ecart) / max(lampe.z * lampe.z, 0.0001)) * lampe.w;
	p += p * lampe_teinte * halo * 1.1 + lampe_teinte * halo * 0.07;
	if (flashs > 0.0) {
		vec2 cases = floor(uv * vec2(150.0, 75.0));
		float h = alea(cases), pas = floor(temps * 7.0 + h * 9.0);
		float allume = step(0.9955, alea(cases + pas)) * (1.0 - fract(temps * 7.0 + h * 9.0));
		vec2 f = fract(uv * vec2(150.0, 75.0)) - 0.5;
		float dedans = step(tribune.x, uv.x) * step(uv.x, tribune.z) * step(tribune.y, uv.y) * step(uv.y, tribune.w);
		p += vec3(1.0, 0.97, 0.9) * allume * dedans * flashs * smoothstep(0.5, 0.0, length(f)) * 1.6;
	}
	// Épaule douce : les hautes lumières ne brûlent pas.
	p = mix(p, vec3(0.72) + 0.28 * (1.0 - exp(-(p - 0.72) / 0.28)), step(vec3(0.72), p));
	p *= 1.0 - voile * smoothstep(0.62, 0.0, UV.x);
	p *= 1.0 - bas * smoothstep(0.45, 1.0, UV.y);
	vec2 bord = min(UV, 1.0 - UV) / max(fwidth(UV), vec2(0.00001));
	COLOR = vec4(p, COLOR.a * clamp(min(bord.x, bord.y) + 0.5, 0.0, 1.0));
}
