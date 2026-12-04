shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
// Glace qui se brise en éclats sous les pas. `amount` : 0 (intacte) → 1 (sur le
// point de céder). `broken` : 1 = la glace a cédé, le centre laisse voir l'eau.

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float broken : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p + seed) * 43758.5453);
}

// Distance au bord de la cellule de Voronoï la plus proche (éclats de glace).
float cell_edge(vec2 p, out float cell_id) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 best = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = hash2(i + g);
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; best = i + g; }
			else if (d < d2) { d2 = d; }
		}
	}
	cell_id = fract(sin(dot(best, vec2(12.9898, 78.233)) + seed) * 43758.5453);
	return d2 - d1;
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	// Les éclats sont plus petits au centre, plus grands vers le bord.
	float id;
	float edge = cell_edge(d * (5.0 + 3.0 * (1.0 - r)), id);
	float radius = 0.25 + 0.75 * amount;
	float inside = 1.0 - smoothstep(radius * 0.85, radius, r + (id - 0.5) * 0.12);
	float line = 1.0 - smoothstep(0.02, 0.06 + 0.04 * amount, edge);
	// Fissure claire (glace fendue) avec un cœur sombre.
	vec3 col = mix(vec3(0.92, 0.97, 1.0), vec3(0.18, 0.3, 0.45), smoothstep(0.0, 0.03, 0.05 - edge));
	float alpha = line * inside * (0.55 + 0.45 * amount);
	// Les éclats du centre s'assombrissent : l'eau affleure.
	float seep = (1.0 - smoothstep(0.0, radius * 0.6, r)) * smoothstep(0.5, 1.0, amount) * 0.45;
	// Trou : le centre a cédé, on voit l'eau noire.
	float hole = broken * (1.0 - smoothstep(0.32, 0.4, r + (id - 0.5) * 0.08));
	col = mix(col, vec3(0.04, 0.1, 0.18), max(seep * (1.0 - line), hole));
	ALBEDO = col;
	ALPHA = clamp(max(max(alpha, seep * inside), hole), 0.0, 1.0);
}
