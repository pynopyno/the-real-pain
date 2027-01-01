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
	bool fur=furry && !cloth && l<.083 && ((p.y>1.55 && abs(p.x)<.127 && p.z>-.10) || (p.y>1.365 && p.y<1.50 && abs(p.x)>.47));
	if(fur) layer=8.;
	if(infected && !metal && !cloth) layer=5.;
	vec4 f=surface_grain(p*(layer==3.?4.1:(skin?3.68:2.33)),layer,VERTEX,NORMAL);
	vec3 grain=clamp(1.+(f.rgb-.5)*(infected?2.45:1.75),vec3(.18),vec3(1.7));
	if(infected){
		float light=smoothstep(.03,.16,l);
		vec3 rot=vec3(.71,.61,.52)*min(l,.20+(l-.20)*.12)*.82;
		c=mix(c*vec3(.54,.44,.40)*coat,rot,mix(.41,.70,light));
		float bruising=smoothstep(.35,.68,1.-f.g)*smoothstep(.06,.17,l);
		c=mix(c,c*vec3(1.03,.47,.44),.76*bruising);
		grain=mix(vec3(dot(grain,vec3(.31,.53,.16))),grain,.39);
	}else c*=pigment.rgb;
	if(fur && !infected) {
		float flow=p.x*450.+p.y*44.+6.*sin(p.z*31.+p.y*15.);
		float hair=sin(flow*2.7)*.09+sin(flow*3.9)*.055;
		grain=clamp(grain*.80+vec3(.16+hair),vec3(.3),vec3(1.48));
	}
	ALBEDO=c*grain;
	ROUGHNESS=clamp(f.a*.57+(metal?.09:(cloth?.5:.27)),.29,.94);
	METALLIC=metal?.43:0.;
}
