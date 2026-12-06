shader_type spatial;
// Glace sur la fresque du Gardien : épaisse et laiteuse sur la moitié droite
// (on devine les images sans en lire l'ordre), plus fine à gauche, avec des
// fissures claires.
render_mode blend_mix, depth_draw_never, cull_back;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int k = 0; k < 4; k++) { v += a * vnoise(p); p = p * 2.03 + 1.7; a *= 0.5; }
	return v;
}

void fragment() {
	vec2 uv = UV;
	float n = fbm(uv * vec2(6.0, 3.0));
	// Plus de glace vers la droite et vers le bas.
	float thick = smoothstep(0.25, 0.75, uv.x + (n - 0.5) * 0.5) * 0.85 + smoothstep(0.55, 1.0, uv.y) * 0.3;
	thick = clamp(thick + (n - 0.5) * 0.25, 0.08, 0.95);
	float crack = 1.0 - smoothstep(0.0, 0.015, abs(fbm(uv * vec2(9.0, 4.0) + 3.0) - 0.5));
	ALBEDO = mix(vec3(0.62, 0.76, 0.9), vec3(0.88, 0.94, 1.0), crack * 0.8 + n * 0.2);
	ROUGHNESS = 0.25;
	SPECULAR = 0.7;
	ALPHA = clamp(thick + crack * 0.3, 0.0, 0.97);
}
