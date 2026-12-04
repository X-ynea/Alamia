shader_type spatial;
// Sol enneigé ou glacé, sans texture : variations douces, petites paillettes.
// `ice` > 0 : glace de mer (plus bleue, veinée de fines lignes blanches).

uniform vec4 base_color : source_color = vec4(0.62, 0.68, 0.78, 1.0);
uniform float ice : hint_range(0.0, 1.0) = 0.0;
uniform float variation = 0.12;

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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float big = fbm(p * 0.08);
	float small = fbm(p * 0.6);
	vec3 col = base_color.rgb * (1.0 - variation + variation * 2.0 * mix(big, small, 0.35));
	// Glace : teinte plus bleue et fines veines claires.
	float vein = 1.0 - smoothstep(0.0, 0.035, abs(fbm(p * 0.35) - 0.5));
	col = mix(col, col * vec3(0.82, 0.92, 1.08) + vec3(0.0, 0.02, 0.05), ice);
	col = mix(col, vec3(0.92, 0.96, 1.0), vein * ice * 0.55);
	// Paillettes de neige.
	float sparkle = step(0.985, hash(floor(p * 9.0)));
	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.35, ice);
	SPECULAR = mix(0.2, 0.6, ice);
	EMISSION = vec3(sparkle * 0.35);
}
