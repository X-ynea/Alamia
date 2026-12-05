shader_type spatial;
// Rocher : pierre veinée, neige posée sur les faces du dessus.

uniform vec4 stone : source_color = vec4(0.34, 0.35, 0.4, 1.0);
uniform float snow_amount = 1.0;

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

// Paillettes rondes : un petit disque par cellule, placé au hasard.
float sparkle_at(vec2 q) {
	vec2 c = floor(q);
	if (hash(c) < 0.985) return 0.0;
	vec2 o = vec2(hash(c + 7.1), hash(c + 3.3)) * 0.6 + 0.2;
	return 1.0 - smoothstep(0.08, 0.16, length(fract(q) - o));
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int k = 0; k < 4; k++) { v += a * vnoise(p); p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p * 1.035 + vec2(3.7, 1.3); a *= 0.5; }
	return v;
}

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 q = world_pos.xz + vec2(world_pos.y * 0.7);
	float n = fbm(q * 1.6);
	vec3 st = stone.rgb * (0.72 + 0.55 * n);
	st *= 0.9 + 0.1 * sin(world_pos.y * 16.0 + n * 5.0);
	st = mix(st, st * vec3(0.9, 0.95, 0.85), smoothstep(0.6, 0.8, fbm(q * 0.7 + 4.0)));  // un peu de lichen
	float cap = smoothstep(0.62, 0.85, world_normal.y + (fbm(world_pos.xz * 3.0) - 0.5) * 0.45) * snow_amount;
	ALBEDO = mix(st, vec3(0.82, 0.86, 0.94), cap);
	ROUGHNESS = mix(0.95, 0.85, cap);
	EMISSION = vec3(sparkle_at(world_pos.xz * 12.0) * cap * 0.3);
}
