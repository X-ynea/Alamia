shader_type spatial;
// Glace des statues et du mur : cœur bleu profond, bords clairs (fresnel),
// veines internes et paillettes qui scintillent. Léger : aucune texture,
// aucun accès à l'écran, compatible avec le rendu Web (Compatibility).
render_mode blend_mix, depth_draw_always, cull_back;

uniform vec4 tint : source_color = vec4(0.5, 0.72, 0.95, 1.0);
uniform vec4 deep : source_color = vec4(0.14, 0.3, 0.6, 1.0);
uniform vec4 rim_color : source_color = vec4(0.82, 0.94, 1.0, 1.0);
uniform float alpha : hint_range(0.0, 1.0) = 0.9;
uniform float rim_power = 2.2;
uniform float rim_strength = 0.8;
uniform float sparkle = 1.0;
uniform float glow = 0.0;   // lueur ajoutée (mur de glace : veines du Nœud)

varying vec3 wpos;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power);
	// Veines internes : bandes ondulées selon la hauteur.
	float bands = 0.5 + 0.5 * sin(wpos.y * 6.0 + sin(wpos.x * 2.7 + wpos.z * 1.9) * 2.0);
	vec3 col = mix(deep.rgb, tint.rgb, 0.45 + 0.55 * facing);
	col = mix(col, rim_color.rgb, bands * 0.18);
	ALBEDO = col;
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
	// Paillettes : quelques points de la surface s'allument tour à tour.
	float h = hash3(floor(wpos * 22.0));
	float tw = step(0.975, h) * pow(max(sin(TIME * 2.3 + h * 70.0), 0.0), 4.0);
	EMISSION = rim_color.rgb * rim * rim_strength + vec3(1.0) * tw * sparkle * 1.6 + tint.rgb * glow;
	ALPHA = alpha * mix(0.72, 1.0, rim);
}
