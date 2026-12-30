shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 7;
// L'oggetto gonfiato di pochi pixel, uguali a ogni distanza.
instance uniform vec3 tint : source_color = vec3(0.74, 0.75, 0.77);
instance uniform float glow = 0.0;
void vertex() {
	vec3 c = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += NORMAL * length(c) * 0.0042;
}
void fragment() {
	ALBEDO = tint;
	ALPHA = glow;
}
