shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/colata.gdshaderinc"
uniform float deposito = 0.;
uniform float ferro = 0.;
uniform float plastica = 0.;
varying vec3 world_p;
varying float ao;
void vertex(){
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	ao=.71+.29*smoothstep(-.02,.16,abs(VERTEX.y));
}
void fragment(){
	vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	float fine=1.-smoothstep(8.,23.,length(VERTEX));
	vec3 geo=normalize(cross(dFdx(world_p),dFdy(world_p)));
	if(dot(geo,n)<.0) geo=-geo;
	vec3 pick=normalize(mix(geo,n,.42));
	Deposito d=rifiuti(world_p,pick,fine);
	vec3 c=COLOR.rgb;
	float g=dot(c,vec3(.3,.57,.13));
	c=mix(c,vec3(g)*vec3(1.,.963,.835),.31);
	float plaster=texture(colata_nr,(world_p.xz+world_p.y*vec2(.5,.91))*.133).z;
	float spore=smoothstep(.555,.74,.57*plaster+.43*d.film+.048*n.y);
	float mud=smoothstep(.24,.57,.91*plaster+.28*d.film);
	float wear=clamp(.17+.85*mud+.38*spore,0.,1.);
	vec3 earth=mix(d.tinta*vec3(.83,.69,.53),vec3(.096,.109,.066)*(.3+d.film),spore);
	vec3 wet=c*(.35+.85*d.film+.52*d.tinta);
	wet=mix(wet,earth,.38*wear);
	float oxide=smoothstep(.34,.66,d.film*.77+plaster*.38);
	wet=mix(wet,vec3(.199,.069,.021)*(.18+1.23*d.film),ferro*oxide*.78);
	vec3 bulk=d.tinta*clamp(.88+g*2.7,.78,1.48)*1.45;
	ALBEDO=mix(wet,bulk,deposito)*ao;
	ROUGHNESS=clamp(.85+.12*mud-.62*d.film-.16*plastica+.18*spore+.23*ferro*(oxide-.55),.26,.98);
	SPECULAR=.28+.16*plastica;
	METALLIC=ferro*(.67-.56*oxide);
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*d.piega*mix(.56,1.08,deposito));
}
