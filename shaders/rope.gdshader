shader_type spatial;
void fragment() {
	float s = sin(UV.y * 90.0 + UV.x * 12.566);
	ALBEDO = mix(vec3(0.30, 0.13, 0.05), vec3(0.78, 0.46, 0.18), smoothstep(-0.4, 0.6, s));
	ALBEDO *= (.80 + .11*sin(UV.x*131. + UV.y*431.) + .085*cos(UV.x*245. + UV.y*772.));
	ALBEDO *= mix(0.05, 1.0, smoothstep(0.15, 2.2, length(VERTEX)));
	ROUGHNESS = 0.9;
	EMISSION = ALBEDO * 0.02;
}
