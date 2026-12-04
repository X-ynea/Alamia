shader_type spatial;
// Sol enneigé ou glacé, sans texture : variations douces, petites paillettes.
// `ice` > 0 : glace de mer (plus bleue, veinée de fines lignes blanches).

uniform vec4 base_color : source_color = vec4(0.62, 0.68, 0.78, 1.0);
uniform float ice : hint_range(0.0, 1.0) = 0.0;
uniform float variation = 0.12;
// `ripples` > 0 : rides creusées par le vent (congères), et bas plus sombre.
uniform float ripples : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int k = 0; k < 4; k++) { v += a * vnoise(p); p *= 2.07; a *= 0.5; }
	return v;
}

varying vec3 world_pos;
varying float local_y;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
	float sparkle = step(0.985, hash(floor(p * 9.0)));
	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.35, ice);
	SPECULAR = mix(0.2, 0.6, ice);
	EMISSION = vec3(sparkle * 0.35);
}
