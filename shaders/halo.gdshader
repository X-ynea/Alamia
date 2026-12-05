shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Halo de lumière au sol : dégradé doux, plus fort au centre, sans bord net.

uniform vec4 color : source_color = vec4(0.7, 0.85, 1.0, 1.0);
uniform float intensity = 0.0;

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float a = pow(clamp(1.0 - r, 0.0, 1.0), 1.8);
	ALBEDO = color.rgb * 1.6;
	ALPHA = a * intensity;
}
