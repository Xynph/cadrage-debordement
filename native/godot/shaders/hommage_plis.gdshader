shader_type canvas_item;
render_mode blend_mul;
// Plis du tissu par-dessus le nom et le numéro : la carte d'ombres du maillot, en produit.
uniform float gris_moyen = 0.62;
uniform float force = 0.75;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = clamp(dot(c.rgb, vec3(0.299, 0.587, 0.114)) / gris_moyen, 0.0, 1.0);
	COLOR = vec4(vec3(mix(1.0, l, force * c.a)), 1.0);
}
