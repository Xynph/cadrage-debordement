shader_type canvas_item;
// Tribune d'un essai fêté (match_essai_fete.gd) : les écharpes claires de la photo prennent la couleur du club, chaque
// rang de spectateurs saute à son rythme. `elan` 0 : la tribune reste assise (essai adverse chez nous, animations réduites).
uniform vec4 couleur : source_color = vec4(0.7, 0.6, 0.3, 1.0);
uniform float elan = 1.0;
uniform float temps = 0.0;
uniform float clarte = 1.5;
uniform vec2 cases = vec2(118.0, 40.0);

float hasard(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 c = floor(UV * cases);
	float saut = abs(sin(temps * (7.0 + 3.0 * hasard(c + 3.1)) + hasard(c) * 6.283)) * elan;
	vec2 uv = UV + vec2(0.0, saut * 0.42 / cases.y);
	vec3 p = texture(TEXTURE, uv).rgb;
	float lum = dot(p, vec3(0.299, 0.587, 0.114));
	float echarpe = smoothstep(0.34, 0.6, lum);
	vec3 vive = mix(couleur.rgb, vec3(1.0), 0.18) * (0.55 + lum * 0.7);
	vec3 foule = p * clarte + couleur.rgb * lum * 0.35;
	COLOR = vec4(mix(foule, vive, echarpe * 0.9), COLOR.a);
}
