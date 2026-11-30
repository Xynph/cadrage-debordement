shader_type canvas_item;
// Revue de presse (Compétitions). Cible : rendu GL Compatibility, un seul échantillon de texture, sans branche, quelques
// dizaines d'images à l'écran au plus.
// Photo de la banque d'images « passée à la presse » pour la Revue de presse : niveaux de gris relevés, puis trame
// d'imprimerie (points d'encre à 45°) sur le papier. `mode` 1 = trame, 0 = niveaux de gris seuls.
uniform vec4 papier : source_color = vec4(0.949, 0.925, 0.863, 1.0);
uniform vec4 encre : source_color = vec4(0.043, 0.082, 0.090, 1.0);
uniform float pas = 5.0;
uniform float contraste = 1.25;
uniform float eclaircie = 0.62; // exposant < 1 : relève les ombres des photos de nuit
uniform float mode = 1.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	l = pow(l, eclaircie);
	l = clamp((l - 0.42) * contraste + 0.55, 0.0, 1.0);
	vec2 p = FRAGCOORD.xy / pas;
	vec2 q = vec2(p.x + p.y, p.y - p.x) * 0.70710678;
	float d = length(fract(q) - 0.5);
	float rayon = sqrt(clamp(1.0 - l, 0.0, 1.0)) * 0.60;
	float point = smoothstep(rayon + 0.14, rayon - 0.14, d);
	vec3 gris = mix(encre.rgb, papier.rgb, l);
	vec3 fond = mix(papier.rgb, gris, 0.30);
	vec3 trame = mix(fond, encre.rgb, point);
	COLOR = vec4(mix(gris, trame, mode), c.a);
}
