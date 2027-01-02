shader_type canvas_item;
// Tribune d'un essai fêté (match_essai_fete.gd) : les écharpes claires de la photo prennent la couleur du club, chaque
// rang de spectateurs saute à son rythme. `elan` 0 : la tribune reste assise (essai adverse chez nous, animations réduites).
uniform vec4 couleur : source_color = vec4(0.7, 0.6, 0.3, 1.0);
uniform float elan = 1.0;
uniform float temps = 0.0;
uniform float clarte = 1.5;
uniform vec2 cases = vec2(118.0, 40.0);

float hasard(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// Bruit continu : les voisins sautent presque ensemble, aucune couture entre les rangs.
float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hasard(i), hasard(i + vec2(1.0, 0.0)), f.x), mix(hasard(i + vec2(0.0, 1.0)), hasard(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float phase = bruit(UV * cases * vec2(0.6, 0.5));
	float saut = abs(sin(temps * 7.5 + phase * 9.0)) * elan;
	vec3 p = texture(TEXTURE, UV + vec2(0.0, saut * 0.26 / cases.y)).rgb;
	float lum = dot(p, vec3(0.299, 0.587, 0.114));
	float echarpe = smoothstep(0.3, 0.5, lum);
	vec3 vive = mix(couleur.rgb, vec3(1.0), 0.12) * (0.5 + lum * 0.75);
	vec3 foule = p * clarte + couleur.rgb * lum * 0.5;
	COLOR = vec4(mix(foule, vive, echarpe), COLOR.a);
}
