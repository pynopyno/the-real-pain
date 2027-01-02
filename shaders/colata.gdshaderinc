// Materiale continuo in metri. Campione sRGB, derivate e cavita' precalcolate.
uniform sampler2D colata_rgb : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D colata_nr : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float carico = 1.0;
struct Deposito {
	vec3 tinta;
	vec3 piega;
	float film;
};
Deposito rifiuti(vec3 wp0,vec3 no,float fine){
	// Tutti i volumi pescano nello stesso campo. Niente UV locali sulle giunte.
	vec3 p=wp0*vec3(.385,-.385,.385);
	p+=.092*sin(p.zxy*2.83+p.yzx*1.12)+.024*sin(p.yzx*7.9);
	vec3 w=pow(abs(no),vec3(6.));
	w/=max(.001,w.x+w.y+w.z);
	vec2 a=p.zy+vec2(.1,.45), b=p.xz+vec2(.31,.28), c=p.xy;
	vec3 color=texture(colata_rgb,a).rgb*w.x+texture(colata_rgb,b).rgb*w.y+texture(colata_rgb,c).rgb*w.z;
	vec4 nx=texture(colata_nr,a),ny=texture(colata_nr,b),nz=texture(colata_nr,c);
	vec4 nm=nx*w.x+ny*w.y+nz*w.z;
	vec3 slope=vec3(0.,.5-nx.y,nx.x-.5)*w.x+vec3(ny.x-.5,0.,ny.y-.5)*w.y+vec3(nz.x-.5,.5-nz.y,0.)*w.z;
	Deposito s;
	s.tinta=color*(.56+.52*nm.a);
	s.piega=(slope-no*dot(slope,no))*(fine*2.7);
	s.film=nm.z;
	return s;
}
void lacera(inout vec3 alb,inout float r,inout vec3 nv,vec3 pos,vec3 normal_w,float mask,float vis,mat3 view_mat){
	if(mask>.006){
		Deposito d=rifiuti(pos,normal_w,vis);
		float m=clamp(mask+mask*(1.-mask)*2.1*(d.film-.43),0.,1.);
		alb=mix(alb,d.tinta*1.55,m);	// con la sola torcia a .93 la grotta diventava nera
		r=mix(r,clamp(.89-.74*d.film,.3,.92),m);
		nv=normalize(mix(nv,view_mat*(normal_w+d.piega),m));
	}
}
