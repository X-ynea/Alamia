shader_type spatial;
// Mer libre autour du Rivage : sombre, froide, légèrement mouvante.

uniform vec4 deep_color : source_color = vec4(0.06, 0.14, 0.24, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.14, 0.3, 0.44, 1.0);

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
	vec2 p = world_pos.xz;
	float t = TIME * 0.25;
	float w1 = vnoise(p * 0.35 + vec2(t, t * 0.6));
	float w2 = vnoise(p * 0.9 - vec2(t * 0.8, t * 1.3));
	float waves = w1 * 0.6 + w2 * 0.4;
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, waves);
	// Reflets : petites crêtes claires qui scintillent.
	float crest = smoothstep(0.78, 0.9, waves);
	ALBEDO = col + vec3(0.25, 0.35, 0.45) * crest * 0.5;
	ROUGHNESS = 0.18;
	SPECULAR = 0.8;
	NORMAL = normalize(NORMAL + vec3(w1 - 0.5, 0.0, w2 - 0.5) * 0.25);
}
