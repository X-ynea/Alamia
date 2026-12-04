shader_type spatial;
render_mode cull_disabled;
// Filet de pêche : mailles en losange, givrées vers le haut. Les trous sont transparents.

uniform vec4 rope_color : source_color = vec4(0.3, 0.27, 0.24, 1.0);
uniform vec4 frost_color : source_color = vec4(0.82, 0.88, 0.96, 1.0);
uniform float cells = 5.0;
uniform float thickness = 0.09;

varying vec3 world_pos;
varying float local_y;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_y = VERTEX.y;
}

void fragment() {
	float along = world_pos.x + world_pos.z;
	vec2 uv = vec2(along, world_pos.y + 0.05 * sin(along * 3.0)) * cells;
	vec2 g = vec2(uv.x + uv.y, uv.x - uv.y) * 0.5;
	vec2 d = abs(fract(g) - 0.5);
	float line = 1.0 - smoothstep(thickness * 0.6, thickness, min(d.x, d.y) * 2.0 - 0.0);
	if (line < 0.5) {
		discard;
	}
	float frost = smoothstep(0.1, 0.6, local_y);
	ALBEDO = mix(rope_color.rgb, frost_color.rgb, frost * 0.8);
	ROUGHNESS = 0.95;
}
