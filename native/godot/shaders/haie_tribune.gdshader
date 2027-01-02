shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// Tribune floue derrière la haie d'honneur (photo de la banque), assombrie vers le bas et sur les bords.
uniform sampler2D photo : source_color, filter_linear;
uniform vec4 cadre = vec4(0.0, 0.05, 1.0, 0.72);
uniform float flou = 0.008;
uniform vec4 teinte : source_color = vec4(1.0, 0.82, 0.62, 1.0);
uniform float clarte = 1.0;
void fragment() {
	vec3 c = vec3(0.0); float n = 0.0;
	for (int i = -3; i <= 3; i++) for (int j = -3; j <= 3; j++) {
		vec2 d = vec2(float(i), float(j)) / 3.0;
		float w = max(0.0, 1.15 - dot(d, d));
		c += texture(photo, cadre.xy + UV * cadre.zw + d * flou * vec2(1.0, 2.0)).rgb * w; n += w;
	}
	c /= n;
	float bord = smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x);
	c *= teinte.rgb * clarte * mix(0.35, 1.0, bord) * mix(1.0, 0.45, smoothstep(0.55, 1.0, UV.y));
	ALBEDO = c;
}
