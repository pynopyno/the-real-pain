shader_type canvas_item;
// Le icone degli oggetti: un filo piu' chiare del modello e con un bordo sottile, perche' si leggano sul fondo scuro.
uniform sampler2D src : source_color, filter_linear;
uniform vec4 edge : source_color = vec4(0.76, 0.71, 0.64, 1.0);
void fragment() {
	vec2 px = 1.0 / vec2(textureSize(src, 0));
	vec4 c = texture(src, UV);
	float a = 0.0;
	for (int i = 0; i < 16; i++) {
		float t = float(i) * 0.3927;
		a = max(a, texture(src, UV + vec2(cos(t), sin(t)) * 3.0 * px).a);
	}
	vec3 rgb = c.a > 0.001 ? c.rgb / c.a : vec3(0.0);
	rgb = pow(rgb, vec3(0.70)) * 1.06 + 0.02;
	COLOR = vec4(mix(edge.rgb * 0.75, rgb, c.a), max(c.a, a * 0.85));
}
