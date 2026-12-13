shader_type canvas_item;
// Photo trop sombre : relève les ombres (clarte < 1) sans brûler les lumières.
uniform float clarte = 1.0;

void fragment() {
	COLOR.rgb = pow(COLOR.rgb, vec3(clarte));
}
