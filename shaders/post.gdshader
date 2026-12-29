shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear, repeat_disable;
uniform float fear = 0.0;
uniform float hurt = 0.0;
uniform float toxic = 0.0;
uniform float low = 0.0;
uniform float flash = 0.0;
uniform float black = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 u = SCREEN_UV - 0.5;
	float r2 = dot(u, u);
	float w = fear * 0.006 + toxic * 0.008;
	vec2 o = vec2(sin(TIME * 1.7 + u.y * 9.0), cos(TIME * 1.3 + u.x * 8.0)) * w;
	float ca = 0.0012 + fear * 0.005 + low * 0.004;
	vec3 c;
	c.r = texture(scr, SCREEN_UV + o + u * ca * r2 * 8.0).r;
	c.g = texture(scr, SCREEN_UV + o).g;
	c.b = texture(scr, SCREEN_UV + o - u * ca * r2 * 8.0).b;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(l), 0.12 + fear * 0.45);
	c *= 1.0 - smoothstep(0.12, 0.62 - fear * 0.22, r2) * (0.75 + fear * 0.25);
	c += (hash(UV * 900.0 + fract(TIME) * 61.0) - 0.5) * (0.028 + fear * 0.06);
	c = mix(c, vec3(0.35, 0.01, 0.0) * (0.4 + l), hurt * smoothstep(0.02, 0.4, r2));
	c = mix(c, vec3(0.42, 0.46, 0.10) * (0.25 + l), toxic * 0.6);
	c = mix(c, vec3(0.8, 0.95, 1.0), flash);
	COLOR = vec4(mix(c, vec3(0.0), black), 1.0);
}
