shader_type spatial;
// Sol enneigé ou glacé, sans texture : variations douces, petites paillettes.
// `ice` > 0 : glace de mer (plus bleue, veinée de fines lignes blanches).

uniform vec4 base_color : source_color = vec4(0.62, 0.68, 0.78, 1.0);
uniform float ice : hint_range(0.0, 1.0) = 0.0;
uniform float variation = 0.12;
// `ripples` > 0 : rides creusées par le vent (congères), et bas plus sombre.
uniform float ripples : hint_range(0.0, 1.0) = 0.0;
// `cliff` > 0 : les faces verticales deviennent une falaise (roche en couches,
// ou glace si `ice`), avec un rebord de neige en haut et le bas mouillé.
uniform float cliff : hint_range(0.0, 1.0) = 0.0;
// `veins` > 0 : veines de givre au sol qui pulsent doucement vers le Nœud.
uniform float veins : hint_range(0.0, 1.0) = 0.0;
uniform vec2 node_pos = vec2(1.0, -52.0);
uniform float sea_y = -1.0;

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
varying float local_y;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	local_y = VERTEX.y;
}

void fragment() {
	vec2 p = world_pos.xz;
	float big = fbm(p * 0.08);
	float small = fbm(p * 0.6);
	vec3 col = base_color.rgb * (1.0 - variation + variation * 2.0 * mix(big, small, 0.35));
	// Glace : teinte plus bleue et fines veines claires.
	float vein = 1.0 - smoothstep(0.0, 0.018, abs(fbm(p * 0.22) - 0.5));
	col = mix(col, col * vec3(0.82, 0.92, 1.08) + vec3(0.0, 0.02, 0.05), ice);
	col = mix(col, vec3(0.85, 0.92, 1.0), vein * ice * 0.18);
	// Rides de vent : bandes ondulées, avec un léger relief.
	if (ripples > 0.0) {
		float wob = fbm(p * 0.9) * 5.0;
		float phase = dot(p, vec2(0.35, 0.94)) * 7.0 + wob;
		float rid = sin(phase);
		col *= 1.0 - ripples * (0.09 * rid + 0.05);
		NORMAL_MAP = normalize(vec3(0.5 + 0.22 * ripples * cos(phase), 0.5, 1.0));
		// Bas des congères plus sombre (contact avec le sol), sommet plus clair.
		col *= mix(1.0, 0.72 + 0.32 * smoothstep(-0.6, 0.9, local_y), ripples);
	}
	// Paillettes de neige.
	float sparkle = sparkle_at(p * 9.0);
	float rough = mix(0.92, 0.35, ice);
	vec3 emit = vec3(sparkle * 0.35);

	// Falaise : faces verticales.
	float side = cliff * (1.0 - smoothstep(0.35, 0.65, abs(world_normal.y)));
	if (side > 0.001) {
		float along = world_pos.x + world_pos.z;
		float y = world_pos.y;
		float n = fbm(vec2(along * 0.7, y * 2.5));
		float band = fract(y * 2.4 + n * 0.9);
		vec3 rock = mix(vec3(0.24, 0.26, 0.32), vec3(0.41, 0.42, 0.47), smoothstep(0.15, 0.85, band));
		rock *= 0.82 + 0.36 * fbm(vec2(along * 1.8, y * 1.2));
		// Fissures verticales sombres.
		rock *= 1.0 - 0.35 * (1.0 - smoothstep(0.0, 0.04, abs(fbm(vec2(along * 1.1, 0.0)) - 0.5)));
		vec3 ice_cliff = mix(vec3(0.3, 0.5, 0.7), vec3(0.62, 0.8, 0.94), smoothstep(0.1, 0.9, band));
		rock = mix(rock, ice_cliff, ice);
		// Bas mouillé et sombre, au ras de l'eau.
		rock *= 1.0 - 0.4 * (1.0 - smoothstep(sea_y - 0.05, sea_y + 0.3, y));
		// Rebord de neige irrégulier en haut.
		float lip = smoothstep(-0.28, -0.12, y + (fbm(vec2(along * 1.3, 4.0)) - 0.5) * 0.35);
		vec3 cliff_col = mix(rock, col, lip);
		col = mix(col, cliff_col, side);
		rough = mix(rough, mix(0.95, 0.4, ice), side * (1.0 - lip));
		emit *= 1.0 - side;
	}
	// Veines de givre (sur le dessus seulement) : elles pulsent vers le Nœud.
	if (veins > 0.0) {
		float top = smoothstep(0.7, 0.9, world_normal.y);
		float line = 1.0 - smoothstep(0.0, 0.012, abs(fbm(p * 0.16 + vec2(3.1, 7.7)) - 0.5));
		line *= smoothstep(0.55, 0.7, fbm(p * 0.05)) * (1.0 - 0.6 * ice);
		float d = length(p - node_pos);
		float pulse = pow(0.5 + 0.5 * sin(d * 0.35 + TIME * 1.6), 6.0);
		vec3 frost = vec3(0.35, 0.72, 1.0) * line * (0.12 + 0.8 * pulse);
		col = mix(col, col + vec3(0.06, 0.1, 0.14), line * 0.6 * veins * top);
		emit += frost * veins * top;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.2, 0.6, ice);
	EMISSION = emit;
}
