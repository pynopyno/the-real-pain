shader_type spatial;
// Corpo di uno zombie: le tinte da pelle diventano verdi, gli abiti si scuriscono verso il marcio. Colori nei vertici.
uniform vec3 coat = vec3(1.0);
void fragment() {
	vec3 c = COLOR.rgb;
	float rg = c.r / max(c.g, 0.001);
	float skin = step(1.3, rg) * step(rg, 2.05) * step(0.36, c.b / max(c.r, 0.001)) * step(0.1, c.r);
	float l = dot(c, vec3(0.35, 0.5, 0.15));
	vec3 rags = mix(c, vec3(l), 0.45) * vec3(0.62, 0.78, 0.55) * coat;
	ALBEDO = mix(rags, vec3(0.24, 1.0, 0.12) * (l * 1.7), skin);
	ROUGHNESS = mix(0.9, 0.6, skin);
}
