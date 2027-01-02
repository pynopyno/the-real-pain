#include "res://shaders/colata.gdshaderinc"
// Le colature sotto le fessure si allungano lungo la gravita'. Le zone lavorate restano scoperte.
void crosta(inout vec3 alb,inout float r,inout vec3 nv,vec3 pos,vec3 axis,vec2 zone,float tasca,float vis,float wet,mat3 view_mat){
	float cover=vis*min(carico,1.)*(1.-smoothstep(.0,.32,zone.x));
	if(cover<.01)return;
	vec3 v=pos*vec3(.84,1.1,.84)+11.3;
	float a=lichene(v*.48);
	float b=lichene(v*1.46);
	float c=lichene(v*5.31);
	float gunk=a*.47+b*.29+c*.24+.085*(wet-.48);
	float drips=lichene(v*vec3(11.,.74,11.)+b*.51);
	float wall=(1.-smoothstep(.43,.88,abs(axis.y)));
	float slime=smoothstep(.44,.69,a*.38+b*.25+drips*.37+.056*wet)*wall*cover;
	alb=mix(alb,alb*vec3(.66,.60,.47),slime);
	r=mix(r,.31,slime);
	float base=.49+.169*smoothstep(.75,.99,axis.y)+.11*smoothstep(.0,.68,-axis.y)-.032*wall;
	float threshold=mix(base,.435+.11*max(0.,-axis.y),zone.y)-.13*(carico-1.)-.18*tasca;
	float m=smoothstep(threshold-.05,threshold+.134,gunk+.105*smoothstep(.08,.74,axis.y));
	lacera(alb,r,nv,pos,axis,m*cover,vis,view_mat);
}
