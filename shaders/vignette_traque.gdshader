shader_type canvas_item;
// Les bords de l'écran s'assombrissent quand le Gardien traque l'Âme
// (0 : rien ; plus sombre quand il court).
uniform float amount = 0.0;

void fragment() {
	vec2 c = UV - 0.5;
	c.x *= 1.5;
	float r = length(c);
	float edge = smoothstep(0.78 - amount * 0.38, 1.02 - amount * 0.25, r);
	COLOR = vec4(0.0, 0.01, 0.03, edge * clamp(amount, 0.0, 1.0) * 0.9);
}
