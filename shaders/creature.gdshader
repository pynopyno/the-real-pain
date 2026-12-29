shader_type spatial;
// Ragni e vermi in una sola mesh. COLOR.a > 0.5 = occhi. UV2.x = fase della zampa (0..7) o -1, UV2.y = quanto si muove.
instance uniform float walk = 0.0;     // avanzamento del passo (radianti)
instance uniform float worm = 0.0;     // 1 = si contorce lungo Y
instance uniform float rear = 0.0;     // 1 = zampe davanti alzate, sta per mordere
instance uniform vec4 eyes : source_color = vec4(1.0, 0.6, 0.05, 1.0);   // a = 0: spenti (morto)
instance uniform float hit = 0.0;      // appena colpito, da 1 a 0
instance uniform vec3 hit_dir = vec3(0.0, 0.0, -1.0);   // verso cui lo spinge il colpo, nello spazio del ragno
void vertex() {
	if (UV2.x >= 0.0) {
		float f = walk + UV2.x * 2.4;
		VERTEX.y += (max(sin(f), 0.0) * 0.22 + rear * 0.55 * step(UV2.x, 1.5)) * UV2.y;
		VERTEX.z += cos(f) * 0.20 * UV2.y;
	}
	if (hit > 0.0) {
		float h = hit * hit * (3.0 - 2.0 * hit);
		vec3 at = VERTEX;
		VERTEX.y -= dot(at.xz, hit_dir.xz) * 0.55 * h;      // si inclina dalla parte opposta al colpo
		VERTEX += hit_dir * 0.16 * h * (UV2.x >= 0.0 ? 1.0 - 0.8 * UV2.y : 1.0);      // il corpo cede, le punte restano piantate
		VERTEX.y -= 0.10 * h * (UV2.x >= 0.0 ? 1.0 - UV2.y : 1.0);
		if (UV2.x >= 0.0) {
			VERTEX.xz *= 1.0 - 0.20 * h * UV2.y;
			VERTEX.y += sin(TIME * 55.0 + UV2.x * 2.1) * 0.09 * h * UV2.y;
		}
	}
	if (worm > 0.5) {
		float a = VERTEX.y;
		VERTEX.x += sin(a * 2.2 - TIME * 7.0) * 0.13 * a;
		VERTEX.z += cos(a * 1.7 - TIME * 5.3) * 0.13 * a;
	}
	// da lontano gli occhi si allargano, cosi' restano due punti accesi nel buio
	if (COLOR.a > 0.5) VERTEX += NORMAL * max(length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) - 6.0, 0.0) * 0.0016;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.55;
	SPECULAR = 0.6 * smoothstep(0.005, 0.05, COLOR.r + COLOR.g);
	if (COLOR.a > 0.5) {
		ALBEDO = eyes.rgb * 0.05;
		EMISSION = eyes.rgb * 1.15 * eyes.a * (1.0 - 0.7 * hit);
	} else EMISSION = COLOR.rgb * COLOR.a * 1.3;
}
