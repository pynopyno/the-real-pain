shader_type spatial;
#define REST_SURFACE
varying vec3 rest_normal;
#include "res://shaders/patina.gdshaderinc"
uniform vec3 coat=vec3(1.);
uniform vec4 pigment : source_color=vec4(1.);
uniform bool infected=false;
uniform bool furry=false;
uniform bool cloth=false;
void vertex(){
	vec2 xy=vec2(mod(UV2.y,256.),floor(UV2.y/256.))*(2./255.)-1.;
	vec3 n=vec3(xy,1.-abs(xy.x)-abs(xy.y));
	n.xy-=sign(n.xy)*max(-n.z,0.);
	rest_normal=normalize(n);
}
void fragment(){
	vec3 p=vec3(UV,UV2.x);
	vec3 c=COLOR.rgb;
	float l=dot(c,vec3(.35,.5,.15));
	bool metal=c.b>c.r*.92 && l>.071;
	bool skin=!cloth && !metal && (l>.14 || (p.y>1.49 && c.r>.084));
	float layer=cloth?3.:(skin?4.:(metal?1.:(c.r>c.g*1.21?2.:3.)));
	if(furry && p.y>1.45 && l<.09 && !cloth) layer=8.;
	if(infected && !metal && !cloth) layer=5.;
	vec4 f=surface_grain(p*(layer==3.?4.1:(skin?3.68:2.33)),layer,VERTEX,NORMAL);
	vec3 grain=clamp(1.+(f.rgb-.5)*(infected?2.45:1.75),vec3(.18),vec3(1.7));
	if(infected){
		float light=smoothstep(.03,.16,l);
		vec3 rot=vec3(.59,.83,.5)*min(l,.20+(l-.20)*.12)*.81;
		c=mix(c*vec3(.44,.55,.44)*coat,rot,mix(.37,.73,light));
	}else c*=pigment.rgb;
	ALBEDO=c*grain;
	ROUGHNESS=clamp(f.a*.57+(metal?.09:(cloth?.5:.27)),.29,.94);
	METALLIC=metal?.43:0.;
}
