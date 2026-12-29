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
void vertex() {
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
