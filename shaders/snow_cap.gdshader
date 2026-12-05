shader_type spatial;
// Neige posée sur le dessus d'un objet (barques, épaves, caisses…) : on la
// dessine par-dessus le modèle, seulement sur les faces tournées vers le ciel,
// avec un bord irrégulier.
render_mode blend_mix, depth_draw_never, cull_back;

uniform float amount = 1.0;

varying vec3 wpos;
varying vec3 wnorm;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n = vnoise(wpos.xz * 3.0) * 0.6 + vnoise(wpos.xz * 9.0) * 0.4;
	float cap = smoothstep(0.35, 0.65, wnorm.y + (n - 0.5) * 0.5);
	ALBEDO = vec3(0.86, 0.9, 0.97);
	ROUGHNESS = 0.92;
	ALPHA = cap * amount;
}
