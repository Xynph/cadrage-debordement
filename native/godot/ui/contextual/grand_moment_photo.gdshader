shader_type canvas_item;
// Photo de la banque en plein cadre pour les grands moments : maillots à la couleur du club (même règle que
// shaders/recoloration_photo.gdshader), avance de caméra, premier plan qui bouge plus que le fond, lumière qui s'allume,
// flashs dans la tribune et bords lissés quand la photo est posée de travers.
uniform sampler2D masque : filter_linear;
uniform bool maillots = false;
uniform vec4 club : source_color = vec4(0.12, 0.36, 0.26, 1.0);
uniform float gris = 0.46;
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
		// Le masque est adouci : vu de près, son bord ferait des marches.
		vec2 px = 1.1 / t;
		float n = texture(masque, uv).r * 0.28 + (texture(masque, uv + px).r + texture(masque, uv - px).r + texture(masque, uv + vec2(px.x, -px.y)).r + texture(masque, uv + vec2(-px.x, px.y)).r) * 0.18;
		n *= 1.0 - smoothstep(0.06, 0.16, sat);
		// Un maillot clair garde ses plis : il n'atteint le blanc que sous les projecteurs.
		float clair = smoothstep(0.35, 0.85, dot(club.rgb, vec3(0.299, 0.587, 0.114)));
		float o = lum / (gris * (1.0 + 0.42 * clair));
		p = mix(p, club.rgb * min(o, 1.0) + clamp(o - 1.0, 0.0, 0.6) * vec3(0.25), n);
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
