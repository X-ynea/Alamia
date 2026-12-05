shader_type spatial;
// Rocher : pierre veinée, neige posée sur les faces du dessus.

uniform vec4 stone : source_color = vec4(0.34, 0.35, 0.4, 1.0);
uniform float snow_amount = 1.0;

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
	EMISSION = vec3(step(0.99, hash(floor(world_pos.xz * 12.0))) * cap * 0.3);
}
