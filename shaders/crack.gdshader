shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
// Fissures dans la glace autour des pas de l'Âme. `amount` : de 0 (rien) à 1 (sur le point de céder).

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;

float hash(float n) { return fract(sin(n) * 43758.5453); }
float vnoise1(float x) { float i = floor(x); float f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(hash(i), hash(i + 1.0), f); }

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	float a = atan(d.y, d.x);
	float lines = 0.0;
	for (int k = 0; k < 7; k++) {
		float ang = hash(float(k) * 12.9 + seed) * 6.2831;
		float wob = (vnoise1(r * 6.0 + float(k) * 3.1 + seed) - 0.5) * 0.5;
		float da = abs(mod(a - ang - wob + 3.14159, 6.28318) - 3.14159);
		float len = 0.35 + 0.65 * hash(float(k) * 7.7 + seed);
		lines = max(lines, (1.0 - smoothstep(0.015, 0.05, da * r)) * step(r, len * amount));
	}
	float ring = smoothstep(0.02, 0.0, abs(r - amount * 0.55)) * step(0.5, amount) * 0.6;
	// Une ombre sombre qui s'élargit (la glace qui s'enfonce), puis les fissures.
	float shade = (1.0 - smoothstep(amount * 0.35, amount * 0.6, r)) * 0.35 * amount;
	float alpha = clamp(max(max(lines, ring), shade), 0.0, 1.0) * smoothstep(0.0, 0.1, amount);
	ALBEDO = mix(vec3(0.08, 0.16, 0.3), vec3(0.02, 0.05, 0.12), amount);
	ALPHA = alpha;
}
