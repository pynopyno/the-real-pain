shader_type spatial;
#include "res://shaders/patina.gdshaderinc"
uniform sampler2DArray rock : repeat_enable, filter_linear_mipmap;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	vec3 c=COLOR.rgb;
	bool stone=UV.x>.5;
	float layer=c.r>.47 && c.g>.4 ? 7. : (c.r>c.g*1.27 ? 0. : (c.g>c.r*1.15 ? 2. : 1.));
	if(COLOR.a>.55) layer=4.;
	if(UV.y>.5) layer=UV.y-1.;
	vec4 f=surface_grain(local*(stone?1.92:2.70),layer,VERTEX,NORMAL);
	if(stone){
		vec3 n=abs(normalize(cross(dFdx(local),dFdy(local))));
		vec3 w=pow(n,vec3(4.0));
		w/=max(w.x+w.y+w.z,1e-6);
		vec3 q=local*1.71;
		f.rgb=texture(rock,vec3(q.zy,3.)).rgb*w.x+texture(rock,vec3(q.xz,3.)).rgb*w.y+texture(rock,vec3(q.xy,3.)).rgb*w.z;
	}
	ALBEDO=c*clamp(1.+(f.rgb-.5)*1.95,vec3(.17),vec3(1.7));
	ROUGHNESS=clamp(f.a*.76+(layer==1.?.10:.28),.28,.97);
	EMISSION=ALBEDO*COLOR.a;
}
