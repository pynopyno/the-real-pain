shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0);
varying float glow;
// Insetti luminosi: ogni quadratino gira per conto suo attorno al centro. UV2 = numero dell'insetto.
void vertex() {
	float s = UV2.x * 7.31;
	float t = TIME * (0.5 + 0.25 * sin(s));
	vec3 c = vec3(sin(t + s) * 0.9 + sin(t * 2.7 + s * 2.0) * 0.35, 0.7 + sin(t * 1.3 + s * 3.0) * 0.4 + sin(t * 4.1 + s) * 0.12, cos(t * 0.8 + s * 1.7) * 0.9 + cos(t * 3.1 + s) * 0.3);
	float flap = 0.55 + 0.45 * abs(sin(TIME * 24.0 + s));
	vec3 v = (MODELVIEW_MATRIX * vec4(c, 1.0)).xyz + vec3((UV.x - 0.5) * 0.035 * flap, (UV.y - 0.5) * 0.028, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
	glow = 0.45 + 0.55 * sin(TIME * 1.7 + s * 5.0);
}
void fragment() {
	ALBEDO = mix(tint, vec3(1.0, 0.95, 0.7), 0.25) * (0.35 + max(glow, 0.0)) * 1.6;
}
