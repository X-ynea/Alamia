shader_type canvas_item;
// Assombrit doucement les bords de l'écran (bleu froid), pour un rendu plus « cinéma ».
uniform float strength = 0.45;
uniform vec4 tint : source_color = vec4(0.05, 0.08, 0.16, 1.0);
void fragment() {
	vec2 d = SCREEN_UV - 0.5;
	float v = smoothstep(0.35, 0.85, length(d * vec2(1.25, 1.0)));
	COLOR = vec4(tint.rgb, v * strength);
}
