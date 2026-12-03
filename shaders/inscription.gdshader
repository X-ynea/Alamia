shader_type canvas_item;
// Inscription gravée dans la pierre.
// TEXTURE : le texte en glyphes (blanc sur transparent), rendu dans un SubViewport.
// Présent : creux givrés sur pierre gris-bleu, bords érodés, quelques éclats.
// Passé : gravure nette, lettres sombres sur pierre beige.

uniform float past : hint_range(0.0, 1.0) = 0.0;
uniform float wear : hint_range(0.0, 1.0) = 0.5;
uniform float seed = 0.0;
uniform vec4 stone_present : source_color = vec4(0.40, 0.46, 0.55, 1.0);
uniform vec4 stone_past : source_color = vec4(0.78, 0.68, 0.53, 1.0);
uniform vec4 frost : source_color = vec4(0.882, 0.933, 0.980, 1.0);
uniform vec4 ink : source_color = vec4(0.20, 0.14, 0.10, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	// Coordonnées en « centaines de pixels » pour un bruit indépendant de la taille.
	vec2 p = UV / TEXTURE_PIXEL_SIZE / 100.0 + vec2(seed);
	float age = wear * (1.0 - past);

	float m = texture(TEXTURE, UV).a;

	// Érosion des bords : le seuil du masque varie avec le bruit.
	float n = fbm(p * 1.6);
	float thr = 0.5 + age * (n - 0.5) * 0.9;
	float letter = smoothstep(thr - 0.08, thr + 0.08, m);

	// Éclats : quelques morceaux de lettres manquants, sans les rendre illisibles.
	float chip = smoothstep(0.80, 0.84, vnoise(p * 0.9 + 17.0));
	letter *= 1.0 - chip * age * 0.85;

	// Profondeur : ombre portée à l'intérieur du creux (bord haut-gauche).
	float above = texture(TEXTURE, UV - TEXTURE_PIXEL_SIZE * vec2(5.0, 5.0)).a;
	float inner = clamp(letter * (1.0 - above), 0.0, 1.0);
	// Arête éclairée sous la lettre (bas-droite).
	float below = texture(TEXTURE, UV - TEXTURE_PIXEL_SIZE * vec2(-3.0, -3.0)).a;
	float rim = clamp(below - m, 0.0, 1.0);

	// Pierre : taches et grain.
	float blot = fbm(p * 0.55);
	float grain = hash(floor(UV / TEXTURE_PIXEL_SIZE) + vec2(seed));
	vec3 stone = mix(stone_present.rgb, stone_past.rgb, past);
	stone *= 0.80 + 0.32 * blot + 0.07 * (grain - 0.5);
	stone = mix(stone, stone * 1.18, rim * 0.6);

	// Fond du creux : givre (présent) ou encre sombre (passé).
	vec3 groove = mix(frost.rgb, ink.rgb, past);
	groove = mix(groove, groove * 0.55, inner * 0.85);

	COLOR = vec4(mix(stone, groove, letter), 1.0);
}
