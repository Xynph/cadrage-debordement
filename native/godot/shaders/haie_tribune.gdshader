shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// Tribune floue derrière la haie d'honneur (photo de la banque), assombrie vers le bas et sur les bords.
uniform sampler2D photo : source_color, filter_linear;
uniform float tours = 4.0;
uniform float flou = 0.011;
uniform vec4 teinte : source_color = vec4(1.0, 0.84, 0.66, 1.0);
uniform float clarte = 0.72;
void fragment() {
	// Côté du cylindre : sa moitié haute de texture.
	float v = clamp(UV.y * 2.0, 0.0, 1.0);
	// Une photo sur deux à l'envers : aucun raccord visible autour du stade.
	float u = UV.x * tours * 2.0; float k = floor(u); u = fract(u); u = mod(k, 2.0) < 0.5 ? u : 1.0 - u;
	vec2 uv = vec2(mix(0.03, 0.97, u), mix(0.10, 0.98, v));
	vec3 c = vec3(0.0); float n = 0.0;
	for (int i = -3; i <= 3; i++) for (int j = -3; j <= 3; j++) {
		vec2 d = vec2(float(i), float(j)) / 3.0;
		float w = max(0.0, 1.15 - dot(d, d));
		c += textureLod(photo, uv + d * flou * vec2(1.0, 1.6), 0.0).rgb * w; n += w;
	}
	ALBEDO = c / n * teinte.rgb * clarte * mix(1.0, 0.35, smoothstep(0.45, 1.0, v));
}
