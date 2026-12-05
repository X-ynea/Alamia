shader_type spatial;
// Sol du Rivage, d'un seul tenant : la couleur et la glace passent d'une
// sous-zone à l'autre en douceur (bords irréguliers, pas de ligne droite).
// Détails : plaques de glace, taches de terre gelée et de galets, traînées
// de vent, petit relief, paillettes ; falaises sur les côtés ; veines de
// givre qui pulsent vers le Nœud.

#define MAX_ZONES 24
uniform vec4 zone_rects[MAX_ZONES];   // x_min, z_min, x_max, z_max
uniform vec4 zone_cols[MAX_ZONES];    // r, g, b, glace (0 ou 1)
uniform int zone_count = 0;
uniform float blend = 3.0;
uniform float cliff = 1.0;
uniform float veins = 1.0;
uniform vec2 node_pos = vec2(1.0, -52.0);
uniform float sea_y = -1.0;

// Hasard sans sinus (stable sur toutes les cartes graphiques : le sinus de
// grands nombres est imprécis sur certaines et fait apparaître des carreaux).
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
vec2 hash2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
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
// Distance aux bords des cellules (plaques de glace).
float cells(vec2 x, out float id) {
	vec2 n = floor(x); vec2 f = fract(x);
	float d1 = 8.0; float d2 = 8.0; id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 r = g + hash2(n + g) - f;
			float d = dot(r, r);
			if (d < d1) { d2 = d1; d1 = d; id = hash(n + g); }
			else if (d < d2) { d2 = d; }
		}
	}
	return sqrt(d2) - sqrt(d1);
}
float sd_rect(vec2 p, vec4 r) {
	vec2 c = (r.xy + r.zw) * 0.5; vec2 h = (r.zw - r.xy) * 0.5;
	vec2 d = abs(p - c) - h;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
}

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = world_pos.xz;
	// Mélange des sous-zones, avec une frontière irrégulière.
	// Bord très irrégulier : grandes avancées + petites dentelures.
	float wob = (fbm(p * 0.13) - 0.5) * 6.0 + (fbm(p * 0.55 + vec2(7.0, 2.0)) - 0.5) * 1.8;
	vec3 base = vec3(0.0); float ice = 0.0; float wsum = 0.0;
	for (int i = 0; i < MAX_ZONES; i++) {
		if (i >= zone_count) { break; }
		float d = sd_rect(p, zone_rects[i]) + wob;
		float w = 1.0 - smoothstep(-blend, blend, d);
		w *= w;
		base += zone_cols[i].rgb * w; ice += zone_cols[i].a * w; wsum += w;
	}
	if (wsum < 0.0001) { base = vec3(0.52, 0.56, 0.64); ice = 0.0; wsum = 1.0; }
	base /= wsum; ice /= wsum;

	float big = fbm(p * 0.08);
	float small = fbm(p * 0.6);
	vec3 col = base * (0.86 + 0.28 * mix(big, small, 0.35));
	float snow_part = 1.0 - ice;
	// Traînées de vent dans la neige (vers le nord).
	float streak = fbm(vec2(p.x * 1.4, p.y * 0.18) + 5.0);
	col *= 1.0 - 0.07 * snow_part * smoothstep(0.45, 0.75, streak);
	// Taches de terre gelée et de galets, là où le vent a soufflé la neige.
	float patch_n = fbm(p * 0.11 + vec2(11.0, 3.0)) + (small - 0.5) * 0.25;
	float patch = smoothstep(0.6, 0.68, patch_n) * snow_part;
	float grit = vnoise(p * 7.0);
	vec3 earth = mix(vec3(0.3, 0.29, 0.31), vec3(0.45, 0.43, 0.44), grit) * (0.85 + 0.3 * fbm(p * 2.5));
	earth = mix(earth, vec3(0.22, 0.22, 0.26), step(0.8, grit) * 0.6);
	col = mix(col, earth, patch * 0.8);
	// Plaques de glace : cellules un peu différentes, joints plus clairs.
	float cell_id;
	float edge = cells(p * 0.2 + (fbm(p * 0.5) - 0.5) * 0.5, cell_id);
	vec3 ice_col = col * vec3(0.84, 0.94, 1.1) + vec3(0.0, 0.02, 0.05);
	ice_col *= 0.93 + 0.12 * cell_id;
	ice_col = mix(ice_col, vec3(0.84, 0.92, 1.0), (1.0 - smoothstep(0.008, 0.035, edge)) * 0.22 * smoothstep(0.35, 0.6, fbm(p * 0.3)));
	col = mix(col, ice_col, ice);
	// Petit relief (bosses de neige, plaques un peu inclinées).
	float h0 = fbm(p * 1.1);
	float hx = fbm((p + vec2(0.06, 0.0)) * 1.1);
	float hz = fbm((p + vec2(0.0, 0.06)) * 1.1);
	NORMAL_MAP = normalize(vec3(0.5 + (h0 - hx) * 3.0 * snow_part + (cell_id - 0.5) * 0.08 * ice,
			0.5 + (h0 - hz) * 3.0 * snow_part, 1.0));

	float sparkle = sparkle_at(p * 9.0) * (1.0 - patch);
	float rough = mix(0.92, 0.32, ice);
	vec3 emit = vec3(sparkle * 0.3);

	// Falaises sur les côtés.
	float side = cliff * (1.0 - smoothstep(0.35, 0.65, abs(world_normal.y)));
	if (side > 0.001) {
		float along = world_pos.x + world_pos.z;
		float y = world_pos.y;
		float n = fbm(vec2(along * 0.7, y * 2.5));
		float band = fract(y * 2.4 + n * 0.9);
		vec3 rock = mix(vec3(0.24, 0.26, 0.32), vec3(0.41, 0.42, 0.47), smoothstep(0.15, 0.85, band));
		rock *= 0.82 + 0.36 * fbm(vec2(along * 1.8, y * 1.2));
		rock *= 1.0 - 0.35 * (1.0 - smoothstep(0.0, 0.04, abs(fbm(vec2(along * 1.1, 0.0)) - 0.5)));
		vec3 ice_cliff = mix(vec3(0.3, 0.5, 0.7), vec3(0.62, 0.8, 0.94), smoothstep(0.1, 0.9, band));
		rock = mix(rock, ice_cliff, ice);
		rock *= 1.0 - 0.4 * (1.0 - smoothstep(sea_y - 0.05, sea_y + 0.3, y));
		float lip = smoothstep(-0.28, -0.12, y + (fbm(vec2(along * 1.3, 4.0)) - 0.5) * 0.35);
		col = mix(col, mix(rock, col, lip), side);
		rough = mix(rough, mix(0.95, 0.4, ice), side * (1.0 - lip));
		emit *= 1.0 - side;
	}
	// Veines de givre (dessus seulement) qui pulsent vers le Nœud.
	if (veins > 0.0) {
		float top = smoothstep(0.7, 0.9, world_normal.y);
		float line = 1.0 - smoothstep(0.0, 0.012, abs(fbm(p * 0.16 + vec2(3.1, 7.7)) - 0.5));
		line *= smoothstep(0.55, 0.7, fbm(p * 0.05)) * (1.0 - 0.6 * ice) * (1.0 - patch);
		float d = length(p - node_pos);
		float pulse = pow(0.5 + 0.5 * sin(d * 0.35 + TIME * 1.6), 6.0);
		col = mix(col, col + vec3(0.06, 0.1, 0.14), line * 0.6 * veins * top);
		emit += vec3(0.35, 0.72, 1.0) * line * (0.12 + 0.8 * pulse) * veins * top;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.2, 0.6, ice);
	EMISSION = emit;
}
