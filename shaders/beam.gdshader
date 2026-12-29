shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Pulviscolo nel fascio di una torcia altrui: fa vedere da dove punta. Cono lungo LEN metri lungo Y.
const float LEN = 8.0;
uniform vec4 tint : source_color = vec4(1.0);
instance uniform float power = 1.0;
varying float v;
void vertex() { v = 0.5 - VERTEX.y / LEN; }
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.4);
	ALBEDO = tint.rgb * pow(clamp(1.0 - v, 0.0, 1.0), 2.2) * edge * 0.10 * power * smoothstep(0.3, 1.5, -VERTEX.z);
}
