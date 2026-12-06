shader_type spatial;
// Nappe de brume basse qui dérive lentement (bruit calculé dans le shader).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 color : source_color = vec4(0.85, 0.9, 1.0, 1.0);
uniform float opacity = 0.35;
uniform vec2 drift = vec2(0.12, 0.04);
uniform float scale = 0.18;

varying vec3 wpos;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
			mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz * scale + TIME * drift;
	float n = vnoise(p) * 0.6 + vnoise(p * 2.3 - TIME * drift * 1.7) * 0.4;
	// Bords du plan adoucis pour ne pas voir de ligne droite.
	vec2 e = min(UV, 1.0 - UV);
	float edge = smoothstep(0.0, 0.25, min(e.x, e.y));
	ALBEDO = color.rgb;
	ALPHA = smoothstep(0.35, 0.85, n) * opacity * edge;
}
