shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Écume au pied des falaises : une frange blanche qui va et vient.
// UV.y = 0 contre la rive, 1 au large.

// Hasard sans sinus (stable sur toutes les cartes graphiques : le sinus de
// grands nombres est imprécis sur certaines et fait apparaître des carreaux).
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
// Bruit de valeur : interpolation quintique et grille tournée, pour ne pas
// laisser voir de carreaux alignés sur les axes.
float vnoise(vec2 p) {
	p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p + vec2(17.3, 5.1);
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge = UV.y;
	float n = vnoise(world_pos.xz * 1.4 + vec2(TIME * 0.3, -TIME * 0.22));
	float wave = 0.5 + 0.5 * sin(edge * 10.0 - TIME * 1.8 + n * 4.0);
	float a = (1.0 - edge) * smoothstep(0.55, 0.85, wave * 0.65 + n * 0.5);
	a += (1.0 - smoothstep(0.0, 0.18, edge + (n - 0.5) * 0.1)) * 0.85;
	ALBEDO = vec3(0.86, 0.93, 1.0);
	ALPHA = clamp(a, 0.0, 1.0) * 0.7;
}
