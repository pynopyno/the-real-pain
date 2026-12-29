shader_type spatial;
// Roccia a facce piane, scura e quasi senza grana.
// La luce si calcola al centro del triangolo (CUSTOM0) e a gradini: niente sfumature morbide.
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
global uniform float rock_detail;
uniform float dark = 0.7;        // quanto resta del colore della roccia
uniform float flatness = 0.88;    // 1 = un solo tono per triangolo, 0 = luce sfumata
varying vec3 wp;
varying vec3 mid;
varying float gloss;
varying vec3 wc;                  // centro del triangolo nel mondo: colore unico per faccia
uniform float ground = 1.0;       // 1 = caverna (terra in piano, strati in parete), 0 = statue
// Terra in piano e roccia in parete divise di netto dalla pendenza, con rumore a gradini:
// idea presa da terrain_and_cliff.gdshader di Low Poly Terrain Builder, (c) 2026 Fabian S (78sForge), licenza MIT.
float tone(vec3 p) {
	vec3 i = floor(p * 23.0);
	return fract(sin(dot(i, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}
void vertex() {
	wc = (MODEL_MATRIX * vec4(CUSTOM0.xyz, 1.0)).xyz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mid = (MODELVIEW_MATRIX * vec4(CUSTOM0.xyz, 1.0)).xyz;
}
void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 an = abs(n);
	// macchie larghe, un solo piano: niente grana fitta
	vec2 uv = an.y > max(an.x, an.z) ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
	vec2 dx = an.y > max(an.x, an.z) ? dFdx(wp).xz : (an.x > an.z ? dFdx(wp).zy : dFdx(wp).xy);
	vec2 dy = an.y > max(an.x, an.z) ? dFdy(wp).xz : (an.x > an.z ? dFdy(wp).zy : dFdy(wp).xy);
	float h = textureGrad(tex, uv * 0.035, dx * 0.035, dy * 0.035).b;
	float wet = clamp(COLOR.a + (0.5 - h) * 0.4, 0.0, 1.0);
	float film = smoothstep(0.45, 0.95, wet);
	vec3 c = COLOR.rgb * dark * mix(0.75, 1.15, h);
	float any = tone(wc) - 0.5;
	if (ground > 0.5) {
		if (n.y > 0.72) {
			// pavimento: terra battuta a chiazze, tre toni
			float patch_ = textureLod(tex, wc.xz * 0.021, 2.0).b * 0.65 + textureLod(tex, wc.zx * 0.09, 2.0).b * 0.35;
			float s3 = floor(clamp((patch_ - 0.5) * 3.0 + 0.5, 0.0, 0.99) * 3.0) / 2.0;
			float grey = dot(c, vec3(0.3, 0.59, 0.11));
			vec3 earth = mix(c, grey * vec3(1.22, 0.98, 0.70), 0.55);
			c = earth * mix(0.62, 1.15, s3);
			c *= 1.0 + any * 0.14;
		} else {
			// parete: strati orizzontali un po' storti, a gradini
			float h0 = textureLod(tex, wc.xz * 0.013, 3.0).b;
			float band = tone(vec3(floor(wc.y * 0.42 + h0 * 5.0) * 0.37, 1.0, 2.0));
			c *= mix(0.74, 1.22, floor(band * 4.0) / 3.0);
			c *= 1.0 + any * 0.20;
			if (n.y < -0.5) c *= 0.82;
		}
	} else c = pow(c, vec3(0.62)) * 0.75 * (1.0 + any * 0.10);      // pietra delle statue: la tavolozza e' cupa
	gloss = film;
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.5, film);
	SPECULAR = 0.2;
	LIGHT_VERTEX = mix(VERTEX, mid, flatness);
}
void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	d = mix(d, ceil(d * 4.0 - 0.15) / 4.0, 0.8);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * d / PI;
	// bagnato: la faccia intera luccica o no
	float s = pow(clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0), 40.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * smoothstep(0.35, 0.6, s) * gloss * 0.12 * SPECULAR_AMOUNT;
}
