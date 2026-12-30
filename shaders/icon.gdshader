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
		a = max(a, texture(src, UV + vec2(cos(t), sin(t)) * 1.65 * px).a);
	}
	vec3 rgb = c.a > 0.001 ? c.rgb / c.a : vec3(0.0);
	float value=dot(rgb,vec3(.299,.587,.114));
	rgb=mix(rgb,vec3(value)*vec3(1.05,1.,.91),.28);
	rgb=pow(max(rgb,vec3(0.)),vec3(.76)) * 1.04 + .025;
	COLOR = vec4(mix(edge.rgb * 0.63, rgb, c.a), max(c.a, a * 0.71));
}
