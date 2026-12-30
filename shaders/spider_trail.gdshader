shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color;
uniform float glow = 0.15;
void fragment() {
	float r = abs(UV.y*2.0-1.0);
	float veil = 1.0-smoothstep(0.0,1.0,r);
	float core = 1.0-smoothstep(0.0,0.28,r);
	ALBEDO = tint.rgb * 2.4 + vec3(0.30)*core;
	ALPHA = clamp(glow * (veil+core*1.6) * smoothstep(0.0,0.92,UV.x),0.0,1.0);
}
