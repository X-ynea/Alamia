shader_type canvas_item;
// Flash d'Ilo : couleurs chaudes du soir (« warm »), couleurs qui se vident
// (« desat »), et givre à l'écran : il gagne depuis les bords jusqu'à « edge »
// (1.3 : rien, 0 : tout), et il reste au centre jusqu'à « core » (0 : rien).
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float warm = 0.0;
uniform float desat = 0.0;
uniform float edge = 1.3;
uniform float core = 0.0;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;
	// Le soir : tout se réchauffe, les ombres tirent vers le brun.
	vec3 evening = col * vec3(1.12, 0.88, 0.68) + vec3(0.05, 0.015, -0.01);
	col = mix(col, evening, warm);
	float g = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(col, vec3(g) * vec3(0.92, 0.96, 1.04), desat);
	vec2 c = UV - 0.5;
	c.x *= 1.6;
	float r = length(c) * 1.4;
	float n = vnoise(UV * 12.0) * 0.6 + vnoise(UV * 40.0) * 0.4;
	float rr = r + (n - 0.5) * 0.22;
	float frost = max(smoothstep(edge - 0.06, edge + 0.06, rr), 1.0 - smoothstep(core - 0.06, core + 0.06, rr));
	vec3 ice = mix(vec3(0.76, 0.88, 1.0), vec3(1.0), n);
	COLOR = vec4(mix(col, ice, frost * 0.97), 1.0);
}
