shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled;
// Lueur d'un projecteur de stade.
uniform vec4 couleur : source_color = vec4(1.0, 0.9, 0.72, 1.0);
uniform float force = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p);
	float coeur = exp(-r * r * 60.0), halo = exp(-r * 4.2) * (1.0 - smoothstep(0.6, 1.0, r));
	float trait_ = exp(-abs(p.y) * 46.0) * exp(-abs(p.x) * 3.4) * 0.35 * (1.0 - smoothstep(0.7, 1.0, r));
	ALBEDO = couleur.rgb * force * (coeur * 1.6 + halo * 0.42 + trait_);
}
