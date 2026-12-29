shader_type canvas_item;
uniform sampler2D tex_h : repeat_enable, filter_linear_mipmap;
void fragment() {
	vec2 p = UV * vec2(1.6, 0.9);
	vec2 c = vec2(1.22, 0.40);
	vec2 q = p - c;
	float a = atan(q.y, q.x), r = length(q);
	// pozzo visto dall'alto, che respira
	float z = 0.22 / max(r, 0.02) + TIME * 0.012;
	float h = texture(tex_h, vec2(a / 6.2832 * 3.0, z)).b;
	float h2 = texture(tex_h, p * 0.9).b;
	float rim = smoothstep(0.05, 0.42, r + (h - 0.5) * 0.10);
	float torch = 0.8 + 0.2 * sin(TIME * 7.0 + sin(TIME * 4.3) * 2.0);
	float light = exp(-pow(max(r - 0.36, 0.0) * 2.6, 2.0)) * rim * torch;
	vec3 col = mix(vec3(0.16, 0.05, 0.03), vec3(0.62, 0.33, 0.17), h) * light * mix(0.4, 1.0, h2) * 0.75;
	col += vec3(0.012, 0.010, 0.012);
	col *= smoothstep(-0.1, 1.0, UV.x) * 0.9 + 0.1;
	COLOR = vec4(col, 1.0);
}
