// Da chiamare in coda a fragment() di rock, solo sui campi naturali.
uniform float bordi_umidi = 1.;
float b_salto(vec3 q){
	vec3 a=fract(q*vec3(.1031,.11369,.13787));
	a+=dot(a,a.yzx+19.19);
	return fract((a.x+a.y)*a.z);
}
float lichene(vec3 p){
	// Rumore di valore tridimensionale, continuo fra un blocco e il successivo.
	vec3 q=floor(p);
	vec3 t=fract(p);
	t=t*t*(3.-2.*t);
	vec3 x=vec3(1.,0.,0.), y=x.zxy,z=x.yzx;
	vec4 a=vec4(b_salto(q),b_salto(q+x),b_salto(q+z),b_salto(q+x+z));
	vec4 b=vec4(b_salto(q+y),b_salto(q+y+x),b_salto(q+y+z),b_salto(q+x+y+z));
	vec4 c=mix(a,b,t.y);
	return mix(mix(c.x,c.y,t.x),mix(c.z,c.w,t.x),t.z);
}
void patina(inout vec3 albedo, inout float roughness, vec3 wpos, vec3 axis, float umido, vec3 granulo, float lavorato){
	vec3 pp=mat3(vec3(.8,-.48,.36),vec3(.6,.64,-.48),vec3(0.,.6,.8))*(wpos*vec3(1.02,.75,1.02));
	float basso=smoothstep(-.38,.22,axis.y)*(1.-smoothstep(.76,.985,axis.y));
	float vena=lichene(pp*6.4);
	float zona=lichene(pp*.58)*.48+lichene(pp*1.73)*.29+vena*.16+lichene(pp*15.)*.07;
	float attivo=clamp(bordi_umidi,0.,1.)*(1.-smoothstep(.02,.42,lavorato));
	float macchia=zona+.14*(umido-.48)+.18*basso+.12*(granulo.g-1.)+.084*(bordi_umidi-1.);
	float m=smoothstep(.639,.728,macchia)*attivo*smoothstep(-.3,.14,axis.y)*(1.-.84*smoothstep(.89,.99,axis.y));
	float acqua=smoothstep(.50,.66,macchia)*attivo;
	vec3 puntini=pp.yzx*79.+vec3(.7,1.,.28)*(5.*vena+.8*granulo.g);
	float pelo=mix(lichene(puntini),.52,smoothstep(.16,1.05,length(fwidth(puntini))));
	vec3 lich=mix(vec3(.018,.050,.030),vec3(.062,.160,.092),smoothstep(.55,.93,macchia*.72+pelo*.33));
	albedo=mix(albedo*(1.-.33*acqua),lich*granulo*(.55+.76*pelo),m*.88);
	roughness=mix(mix(roughness,max(.34,roughness*.69),acqua),.90,m);
}
