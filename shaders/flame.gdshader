shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D tex_h : repeat_enable, filter_linear_mipmap;
uniform vec3 hot = vec3(1.0, 0.78, 0.35);
uniform vec3 cold = vec3(1.0, 0.22, 0.03);
uniform bool held = false;
uniform float energy = 2.2;
void vertex() {
	// sempre rivolta alla camera, ma in piedi
	vec3 c = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 f = CAMERA_POSITION_WORLD - c; f.y = 0.0; f = normalize(f + vec3(0.0001));
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), f));
	float sx = length(MODEL_MATRIX[0].xyz), sy = length(MODEL_MATRIX[1].xyz);
	vec3 up = vec3(0.0, 1.0, 0.0);
	if (held) { r = INV_VIEW_MATRIX[0].xyz; up = normalize(INV_VIEW_MATRIX[1].xyz + vec3(0.0, 0.35, 0.0)); }
	vec3 w = c + r * VERTEX.x * sx + up * VERTEX.y * sy;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float n = texture(tex_h, vec2(UV.x * 0.22, p.y * 0.18 - TIME * 0.42)).b - 0.5;
	float n2 = texture(tex_h, vec2(UV.x * 0.4 + 0.3, p.y * 0.3 - TIME * 0.7)).b - 0.5;
	p.x += (n * 0.5 + n2 * 0.25) * p.y;
	float wid = 0.27 * pow(max(1.0 - p.y, 0.0), 0.65) * smoothstep(-0.08, 0.18, p.y);
	float d = wid - abs(p.x) + n2 * 0.09 * p.y;
	float a = smoothstep(0.0, 0.10, d);
	float core = smoothstep(0.06, 0.22, d) * (1.0 - p.y * 0.6);
	ALBEDO = mix(cold, hot, core) * energy * (0.5 + core);
	ALPHA = a * smoothstep(1.0, 0.55, p.y);
}
