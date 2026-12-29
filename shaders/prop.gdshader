shader_type spatial;
// Rifiuti, funghi, ossa: colore nei vertici, alfa = luce propria.
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.78;
	EMISSION = COLOR.rgb * COLOR.a;
}
