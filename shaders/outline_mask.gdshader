shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
stencil_mode write, compare_always, 7;
// Non si vede: segna dove sta l'oggetto, cosi' il contorno resta solo fuori dalla sagoma.
void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
