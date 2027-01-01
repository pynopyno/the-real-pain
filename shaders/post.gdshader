shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear, repeat_disable;
uniform float fear = 0.0;
uniform float hurt = 0.0;
uniform float toxic = 0.0;
uniform float low = 0.0;
uniform float flash = 0.0;
uniform float black = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
// Tavolozza del committente: restano solo i caldi spenti (vinaccia, sangue, ocra) e i verdi fino al petrolio.
// Le altre tinte scivolano sulla piu' vicina, a pari luminosita'; dove si salta da una famiglia all'altra passano dal grigio.
const int N = 16;      // da 300 a 335 resta un viola spento: lo usano solo i segni degli orchi (richiesta del committente)
const vec3 HUE[16] = {vec3(0.0, 6.0, 1.0), vec3(20.0, 20.0, 1.0), vec3(34.0, 31.0, 1.0), vec3(52.0, 33.0, 0.85), vec3(76.0, 36.0, 0.0), vec3(77.0, 138.0, 0.0), vec3(104.0, 139.0, 0.85),
	vec3(145.0, 145.0, 1.0), vec3(172.0, 171.0, 1.0), vec3(196.0, 189.0, 1.0), vec3(232.0, 193.0, 0.85), vec3(272.0, 194.0, 0.0), vec3(273.0, 312.0, 0.0), vec3(300.0, 316.0, 0.75), vec3(328.0, 326.0, 0.75), vec3(342.0, 354.0, 0.9)};
vec3 palette(vec3 c) {
	c = max(c, vec3(0.0));
	float hi = max(c.r, max(c.g, c.b)), lo = min(c.r, min(c.g, c.b)), d = hi - lo;
	if (d < 0.0005) return c;
	float h = hi == c.r ? mod((c.g - c.b) / d, 6.0) : (hi == c.g ? (c.b - c.r) / d + 2.0 : (c.r - c.g) / d + 4.0);
	h *= 60.0;
	vec3 a = HUE[N - 1], b = vec3(360.0, 366.0, 1.0);
	for (int i = 0; i < N - 1; i++) if (h >= HUE[i].x && h < HUE[i + 1].x) { a = HUE[i]; b = HUE[i + 1]; }
	float k = clamp((h - a.x) / (b.x - a.x), 0.0, 1.0);
	float nh = mod(mix(a.y, b.y, k), 360.0) / 60.0;
	float s = d / hi * mix(a.z, b.z, k);
	float top = nh > 1.5 && nh < 4.0 ? 0.84 : 0.72;      // i caldi restano piu' spenti dei verdi
	float kn = top * 0.72;      // sotto il ginocchio non si tocca, sopra si comprime
	if (s > kn) s = kn + (top - kn) * (1.0 - exp(-(s - kn) / (top - kn)));
	vec3 o = 1.0 - s + s * clamp(abs(mod(nh + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	vec3 w = vec3(0.3, 0.59, 0.11);
	float red = (1.0 - smoothstep(0.25, 0.48, min(nh, 6.0 - nh))) * smoothstep(0.25, 0.55, s);      // i rossi scendono verso il sangue, mai corallo
	return min(o * dot(c, w) * (1.0 - 0.42 * red) / max(dot(o, w), 0.001), vec3(1.0));
}
void fragment() {
	vec2 u = SCREEN_UV - 0.5;
	float r2 = dot(u, u);
	float w = fear * 0.006 + toxic * 0.008;
	vec2 o = vec2(sin(TIME * 1.7 + u.y * 9.0), cos(TIME * 1.3 + u.x * 8.0)) * w;
	float ca = 0.00042 + fear * 0.005 + low * 0.004;
	vec3 c;
	c.r = texture(scr, SCREEN_UV + o + u * ca * r2 * 8.0).r;
	c.g = texture(scr, SCREEN_UV + o).g;
	c.b = texture(scr, SCREEN_UV + o - u * ca * r2 * 8.0).b;
	c = palette(c);
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(l), 0.05 + fear * 0.45);
	c *= 1.0 - smoothstep(0.12, 0.62 - fear * 0.22, r2) * (0.75 + fear * 0.25);
	c += (hash(UV * 900.0 + fract(TIME) * 61.0) - 0.5) * (0.012 + fear * 0.06);
	c = mix(c, vec3(0.33, 0.09, 0.07) * (0.4 + l), hurt * smoothstep(0.02, 0.4, r2));
	c = mix(c, vec3(0.16, 0.46, 0.28) * (0.25 + l), toxic * 0.6);
	c = mix(c, vec3(0.72, 0.92, 0.80), flash);
	COLOR = vec4(mix(c, vec3(0.0), black), 1.0);
}
