// Sottopelle, ferite e placche. Posizione sempre locale al modello.
float n3d(vec3 p){
	vec3 i=floor(p);
	vec3 u=fract(p);
	u=u*u*(3.-2.*u);
	vec4 d=vec4(0.,1.,47.,48.)+dot(i,vec3(1.,47.,143.));
	vec4 k=mix(fract(sin(d)*17349.533),fract(sin(d+143.)*17349.533),u.z);
	vec2 r=mix(k.xy,k.zw,u.y);
	return mix(r.x,r.y,u.x);
}
vec3 cicatrici(vec3 p){
	float profondo=n3d(p*7.7);
	float reticolo=n3d(p*24.6+profondo*2.);
	float v=n3d(p*76.5+reticolo*1.7);
	float sfaldato=reticolo*.28+v*.45+profondo*.27;
	float crepa=abs(reticolo-.47+v*.082);
	float bordi=1.-smoothstep(.017,.041+clamp(fwidth(crepa),0.,.04),crepa);
	return vec3(smoothstep(.35,.78,sfaldato),bordi*smoothstep(.31,.60,profondo),profondo);
}
vec3 dermide(vec3 pelle,vec3 maps,vec4 fibre,float sangue){
	float tessuto=clamp(dot(fibre.rgb,vec3(.31,.47,.22)),.15,.85);
	vec3 umido=vec3(.071,.018,.012);
	float crosta=smoothstep(.48,.79,maps.r*.68+.32*tessuto);
	float vena=clamp(maps.g*1.1+crosta,0.,1.);
	pelle=mix(pelle,umido*.67,vena*sangue);
	pelle*=.51+.51*tessuto+.36*maps.b+.21*maps.r;
	pelle*=clamp(.05+1.93*tessuto,.61,1.34);
	return pelle;
}
