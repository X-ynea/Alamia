shader_type spatial;
// Empreinte de givre laissée par le Gardien corrompu : une tache blanche et
// bleutée aux bords dentelés, avec de fines aiguilles de glace ; elle s'efface.
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

instance uniform float amount = 1.0;
uniform float seed = 0.0;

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
	float r = length(c * vec2(1.0, 0.75));
	float a = atan(c.y, c.x);
	float n = vnoise(vec2(a * 2.5, seed)) * 0.5 + vnoise(UV * 9.0 + seed) * 0.5;
	float shape = 1.0 - smoothstep(0.22, 0.42, r + (n - 0.5) * 0.22);
	// Aiguilles de givre qui partent du centre.
	float needles = smoothstep(0.75, 1.0, vnoise(vec2(a * 14.0, r * 3.0 + seed)));
	vec3 col = mix(vec3(0.72, 0.85, 1.0), vec3(0.97, 0.99, 1.0), needles * 0.8 + (1.0 - r * 2.0) * 0.3);
	ALBEDO = col;
	ALPHA = clamp(shape * (0.55 + needles * 0.35), 0.0, 1.0) * amount;
}
