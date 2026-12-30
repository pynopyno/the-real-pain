shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D tex_h : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float b0 = texture(tex_h, wp.xz * 0.006 + TIME * 0.004).b;
	float a = texture(tex_h, wp.xz * 0.012 + vec2(b0, -b0) * 0.12 + TIME * 0.008).b;
	float b = texture(tex_h, wp.xz * 0.045 - TIME * 0.013).b;
	float d = smoothstep(0.35, 0.95, a * 0.6 + b * 0.6);
	float fade = 1.0 - smoothstep(30.0, 60.0, length(wp.xz - CAMERA_POSITION_WORLD.xz));
	ALBEDO = mix(vec3(0.012, 0.036, 0.022), vec3(0.045, 0.125, 0.075), d);
	ALPHA = (0.30 + 0.5 * d) * fade;
}
