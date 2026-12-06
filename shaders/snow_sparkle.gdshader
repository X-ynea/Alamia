shader_type spatial;
// Paillettes de neige posées sur le sol du présent : de petits points
// qui s'allument et s'éteignent. Un seul plan, sans texture.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.85, 0.93, 1.0, 1.0);
uniform float scale = 7.0;        // cellules par mètre
uniform float density = 0.9;      // plus haut = moins de paillettes
uniform float strength = 2.0;

varying vec3 wpos;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 g = wpos.xz * scale;
	vec2 cell = floor(g);
	float h = hash2(cell);
	vec2 off = vec2(hash2(cell + 3.1), hash2(cell + 7.7)) - 0.5;
	float d = length(fract(g) - 0.5 - off * 0.6);
	float dot_ = 1.0 - smoothstep(0.02, 0.09, d);
	float tw = pow(max(sin(TIME * 1.6 + h * 90.0), 0.0), 8.0);
	ALBEDO = color.rgb * step(density, h) * tw * dot_ * strength;
}
