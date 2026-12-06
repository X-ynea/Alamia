shader_type spatial;
// Colonne de lumière autour du Nœud : un cône ouvert, additif,
// plus fort au centre et qui s'efface vers le haut.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.35, 0.7, 1.0, 1.0);
uniform float strength = 0.9;

void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	float core = pow(facing, 2.0);
	float vertical = smoothstep(0.0, 0.7, UV.y) * (1.0 - smoothstep(0.85, 1.0, UV.y));
	float rays = 0.6 + 0.4 * sin(UV.x * 40.0 + TIME * 0.8) * sin(UV.x * 17.0 - TIME * 0.5);
	float pulse = 0.85 + 0.15 * sin(TIME * 1.3);
	ALBEDO = color.rgb * core * vertical * rays * pulse * strength;
}
