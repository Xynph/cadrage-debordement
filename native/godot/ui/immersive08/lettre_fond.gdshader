shader_type canvas_item;
// Le bureau derrière la lettre : flou et assombri, il devient une ambiance et le regard reste sur les papiers.
uniform vec2 rayon = vec2(0.006, 0.010);
uniform float clarte = 0.72;

void fragment() {
	vec3 c = vec3(0.0);
	for (int i = 0; i < 24; i++) {
		float a = float(i) * 2.39996;
		c += texture(TEXTURE, UV + vec2(cos(a), sin(a)) * sqrt((float(i) + 0.5) / 24.0) * rayon).rgb;
	}
	COLOR.rgb = c / 24.0 * clarte;
}
