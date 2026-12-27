shader_type spatial;
render_mode cull_disabled;
// Toile des drapeaux de touche : ondulation au vent calculée par sommet, nulle le long de la hampe.
uniform vec3 couleur : source_color = vec3(0.88, 0.73, 0.4);
const float LONGUEUR = 0.42;

void vertex() {
	float loin = VERTEX.x / LONGUEUR;
	VERTEX.z += sin(TIME * 5.0 + float(INSTANCE_ID) * 1.7 - loin * 5.0) * 0.06 * loin;
	VERTEX.y -= 0.05 * loin * loin;
}

void fragment() {
	ALBEDO = couleur;
	ROUGHNESS = 0.95;
}
