shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2DArray rock : repeat_enable, filter_linear_mipmap;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	vec2 uv=(local.xz+local.y*vec2(.51,.32))*3.8;
	vec3 fleck=texture(rock,vec3(uv,7.)).rgb;
	vec3 grain=clamp(1.+(fleck-.5)*2.1,vec3(.23),vec3(1.37));
	ALBEDO=COLOR.rgb*grain;
	ROUGHNESS=.57+.28*fleck.g;
	SPECULAR=.26;
}
