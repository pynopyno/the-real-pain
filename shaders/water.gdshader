shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Acqua di laghi (flow = 0), fiumi e cascate: UV.y in metri lungo la corrente, COLOR.r = velocita'.
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
uniform bool disc = false;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (disc && length(UV - 0.5) > 0.5) discard;
	float v = disc ? 0.0 : COLOR.r;
	vec2 uv = disc ? wp.xz * 0.16 : mix(vec2(UV.x * 0.5, UV.y * 0.16), vec2(UV.x * 0.9, UV.y * 0.035), COLOR.b);   // cascate: filamenti
	vec3 a = texture(tex, uv + vec2(0.010, -v * 0.55) * TIME).rgb;
	vec3 b = texture(tex, uv * 1.9 + vec2(-0.016, -v * 0.95) * TIME).rgb;
	vec2 n = (a.rg + b.rg - 1.0) * ((disc ? 0.32 : 0.10) + v * 0.55);
	float foam = clamp(smoothstep(0.42, 0.80, a.b * 0.55 + b.b * 0.55) * v + COLOR.b * 0.45 * float(!disc), 0.0, 1.0);
	if (dot(NORMAL, VIEW) < 0.0) NORMAL = -NORMAL;   // i nastri si vedono da entrambi i lati
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(n.x, 0.0, n.y, 0.0)).xyz);
	ALBEDO = mix(vec3(0.030, 0.075, 0.078), vec3(0.42, 0.50, 0.50), foam);
	ROUGHNESS = mix(0.06, 0.45, foam);
	SPECULAR = 0.7;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALPHA = clamp((disc ? 0.80 : 0.55) + 0.35 * fres + foam * 0.35, 0.0, 0.96);
	if (!disc) {
		// bordi sfrangiati e dissolvenza agli estremi (COLOR.g)
		float edge = 1.0 - abs(UV2.x * 2.0 - 1.0);
		ALPHA *= smoothstep(0.0, 0.45, edge + (a.b - 0.5) * 0.5) * COLOR.g;
	}
}
