shader_type canvas_item;
// Effet « maquette » : le haut et le bas de l'écran sont légèrement flous,
// le centre (où se trouve l'Âme) reste net. Le passage est progressif
// (pas de seuil, sinon une ligne apparaît à l'écran).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float center = 0.55;
uniform float sharp_band = 0.2;
uniform float strength = 1.7;

void fragment() {
	float d = abs(SCREEN_UV.y - center);
	float b = smoothstep(sharp_band, 0.6, d);
	vec4 sharp = texture(screen_tex, SCREEN_UV);
	vec2 px = SCREEN_PIXEL_SIZE * strength * b;
	vec4 c = vec4(0.0);
	float w = 0.0;
	for (int i = -3; i <= 3; i++) {
		for (int j = -3; j <= 3; j++) {
			float k = exp(-float(i * i + j * j) / 5.0);
			c += texture(screen_tex, SCREEN_UV + vec2(float(i), float(j)) * px) * k;
			w += k;
		}
	}
	COLOR = mix(sharp, c / w, smoothstep(0.0, 0.25, b));
}
