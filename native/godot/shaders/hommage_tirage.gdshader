shader_type canvas_item;
// Tirage d'époque : couleurs passées, noirs relevés, blancs chauds, bords un peu plus sombres. Les tenues grises de la banque y
// restent neutres : aucune fausse couleur de maillot.
uniform float saturation = 0.34;
uniform vec4 cadre = vec4(0.0, 0.0, 1.0, 1.0);
float alea(vec2 p) { return fract(sin(dot(p, vec2(91.7, 217.3))) * 43758.5453); }
void fragment() {
	vec3 p = texture(TEXTURE, UV).rgb;
	float l = dot(p, vec3(0.299, 0.587, 0.114));
	p = mix(vec3(l), p, saturation);
	p = pow(p, vec3(0.88));
	p = mix(vec3(0.085, 0.070, 0.058), vec3(0.97, 0.925, 0.845), p);
	vec2 v = (UV - cadre.xy) / cadre.zw * 2.0 - 1.0;
	p *= 1.0 - 0.20 * dot(v, v) * 0.5;
	p += (alea(floor(FRAGCOORD.xy)) - 0.5) * 0.022;
	COLOR = vec4(p, COLOR.a);
}
