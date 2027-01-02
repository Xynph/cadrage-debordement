shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Pelouse de la haie d'honneur : bandes de tonte, grain d'herbe, une ligne de touche ; s'éteint au loin.
varying vec3 monde;
float alea(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float bruit(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(alea(i), alea(i + vec2(1.0, 0.0)), f.x), mix(alea(i + vec2(0.0, 1.0)), alea(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float bande = smoothstep(-0.06, 0.06, sin(monde.z * 1.25));
	vec3 herbe = mix(vec3(0.030, 0.085, 0.030), vec3(0.048, 0.125, 0.042), bande);
	float pres = 1.0 - smoothstep(4.0, 16.0, length(monde - CAMERA_POSITION_WORLD));
	float grain = bruit(monde.xz * vec2(70.0, 34.0)) * 0.6 + bruit(monde.xz * vec2(190.0, 80.0)) * 0.4;
	herbe *= mix(1.0, 0.55 + grain * 0.95, pres);
	herbe *= 0.86 + 0.28 * bruit(monde.xz * 1.7);
	ALBEDO = herbe;
	ROUGHNESS = 1.0;
}
