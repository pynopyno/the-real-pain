shader_type spatial;
// Corpo di uno zombie: gli stessi quattro corpi, piu' scuri e verdognoli. I toni chiari (pelle, bende, ossa) prendono piu' verde. Colori nei vertici.
uniform vec3 coat = vec3(1.0);
void fragment() {
	vec3 c = COLOR.rgb;
	float l = dot(c, vec3(0.35, 0.5, 0.15));
	float light = smoothstep(0.03, 0.16, l);
	vec3 rot = vec3(0.50, 0.92, 0.46) * min(l, 0.20 + (l - 0.20) * 0.12) * 0.72;
	ALBEDO = mix(c * vec3(0.42, 0.56, 0.42) * coat, rot, mix(0.45, 0.80, light));
	ROUGHNESS = mix(0.9, 0.6, light);
}
