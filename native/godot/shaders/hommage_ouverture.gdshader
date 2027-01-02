shader_type canvas_item;
// Le stade vide, la saison finie : photo de la banque, lente avance, lumière qui se pose puis baisse, poussières dans le contre-jour.
uniform vec2 taille = vec2(1920.0, 1080.0);
uniform float t = 0.0;
uniform float clarte = 1.0;
uniform vec2 soleil = vec2(0.82, 0.24);
uniform vec2 centre = vec2(0.58, 0.45);
float alea(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 im = vec2(textureSize(TEXTURE, 0));
	float r = taille.x / taille.y, q = im.x / im.y;
	vec2 vue = r < q ? vec2(r / q, 1.0) : vec2(1.0, q / r);
	float zoom = 1.05 + 0.055 * t;
	vec2 marge = vec2(0.5) - 0.5 * vue / zoom;
	vec2 c = vec2(0.5) + clamp(centre - 0.5, -marge, marge);
	vec2 uv = c + (UV - 0.5) * vue / zoom;
	vec3 p = texture(TEXTURE, uv).rgb;
	vec2 d = (uv - soleil) * vec2(q, 1.0);
	float halo = exp(-dot(d, d) * 5.0) * (0.85 + 0.15 * sin(t * 2.0));
	p = p * (1.06 + halo * 0.7) + vec3(1.0, 0.72, 0.42) * halo * 0.10;
	// Poussières : quelques points lents, visibles seulement dans la lumière.
	for (int k = 0; k < 2; k++) {
		vec2 g = (UV * vec2(r, 1.0) + vec2(0.012, -0.020) * t * (1.0 + float(k))) * (9.0 + 6.0 * float(k));
		vec2 i = floor(g), f = fract(g) - 0.5, o = vec2(alea(i), alea(i + 7.3)) - 0.5;
		float x = smoothstep(0.045, 0.0, length(f - o * 0.7)) * step(0.72, alea(i + 3.1));
		p += vec3(1.0, 0.85, 0.62) * x * halo * 0.34;
	}
	p *= 1.0 - 0.62 * smoothstep(0.50, 1.0, UV.y);
	p += (alea(FRAGCOORD.xy) - 0.5) / 255.0;
	COLOR = vec4(p * clarte, 1.0);
}
