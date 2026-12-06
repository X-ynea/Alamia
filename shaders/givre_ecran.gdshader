shader_type canvas_item;
// Givre qui gagne les bords de l'écran quand l'Âme gèle (0 : rien, 1 : gelée).
uniform float amount = 0.0;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 c = UV - 0.5;
	c.x *= 1.6;
	float r = length(c);
	float n = vnoise(UV * 12.0) * 0.6 + vnoise(UV * 40.0) * 0.4;
	float edge = smoothstep(0.85 - amount * 0.55, 0.95 - amount * 0.35, r + (n - 0.5) * 0.25);
	COLOR = vec4(mix(vec3(0.75, 0.88, 1.0), vec3(1.0), n), edge * clamp(amount * 1.3, 0.0, 0.85));
}
