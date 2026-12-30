shader_type spatial;
// Corpo di chi non e' umano: cambia solo la pelle, gli abiti restano i loro. Colori nei vertici, come zombie.gdshader.
uniform vec3 hide = vec3(1.0);
uniform float rough = 0.85;
void fragment() {
	vec3 c = COLOR.rgb;
	float rg = c.r / max(c.g, 0.001);
	float skin = step(1.3, rg) * step(rg, 2.05) * step(0.36, c.b / max(c.r, 0.001)) * step(0.1, c.r);
	float l = dot(c, vec3(0.35, 0.5, 0.15));
	ALBEDO = mix(c, hide * (l * 1.9), skin);
	ROUGHNESS = rough;
}
