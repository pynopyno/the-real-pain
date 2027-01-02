// Murales di Codex sulla roccia (0.63), fino a POSTI per blocco. Solo colore e ruvidezza: rilievo e luce restano della parete.
// Lo sfrangiamento e' in metri, non in proporzione all'altezza: anche quelli da 10 m devono restare netti da vicino.
#define POSTI 4
uniform sampler2D mur_tex[POSTI] : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec4 mur_base[POSTI];      // centro del bordo basso, altezza (0 = posto vuoto)
uniform vec4 mur_fronte[POSTI];    // verso il passaggio (x, z), spessore, pendenza
uniform vec4 mur_modo[POSTI];      // larghezza/altezza, erosione, forza
float mur_seme(vec2 c){
	vec3 v=fract(c.xyx*vec3(.1031,.103,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float mur_grana(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(mur_seme(i),mur_seme(i+vec2(1.,0.)),f.x),mix(mur_seme(i+vec2(0.,1.)),mur_seme(i+vec2(1.)),f.x),f.y);
}
// Quanto il disegno copre qui (0..1): serve alla crosta di rifiuti per scansarsi.
float mur_uno(sampler2D opera,vec4 b,vec4 o,vec4 modo,vec3 pos,vec3 n,float dist,float umido,vec3 grain,inout vec3 colore,inout float ruv){
	if(b.w<=0.) return 0.;
	vec3 fronte=vec3(o.x,0.,o.y);
	vec3 d=pos-b.xyz;
	float x=dot(d,vec3(o.y,0.,-o.x));
	float z=abs(dot(d,fronte));
	float faccia=dot(n,fronte);
	vec2 m=vec2(x,d.y-x*o.w);      // metri sulla parete
	if(z>=o.z || faccia<=.26 || m.y<0. || m.y>b.w || abs(x)>modo.x*b.w*.5) return 0.;
	vec2 dx=dFdx(m),dy=dFdy(m);
	float vicino=1.-smoothstep(5.,16.,dist);
	vec2 r=vec2(x,pos.y)+b.xz;
	float a=mur_grana(r*1.1),c=mur_grana(r*4.6),f=mur_grana(r*24.),col=mur_grana(r*vec2(17.,1.4));
	m+=(vec2(f,mur_grana(r*26.+7.))-.5)*.012*vicino;
	vec2 k=vec2(1./(modo.x*b.w),-1./b.w);
	vec4 t=textureGrad(opera,vec2(.5,1.)+m*k,dx*k,dy*k);
	float e=modo.y;
	float consumo=.34*a+.24*c+.20*col+.22*f-.10*e*umido;
	float resto=smoothstep(.10+.26*e,.24+.30*e,consumo);
	float vis=smoothstep(.26,.48,faccia)*(1.-smoothstep(.8,1.,z/o.z))*smoothstep(0.,.35,m.y);
	float peso=vis*resto*t.a*modo.z;
	float luma=dot(t.rgb,vec3(.27,.64,.09));
	vec3 tinta=mix(vec3(luma),t.rgb,.92-.45*e)*mix(vec3(1.),grain,.45)*(.86+.28*c);
	colore=mix(colore,tinta,peso);
	ruv=mix(ruv,.82,peso*.6);
	return vis*t.a;
}
float murales(vec3 pos,vec3 n,float dist,float umido,vec3 grain,inout vec3 colore,inout float ruv){
	float s=mur_uno(mur_tex[0],mur_base[0],mur_fronte[0],mur_modo[0],pos,n,dist,umido,grain,colore,ruv);
	s=max(s,mur_uno(mur_tex[1],mur_base[1],mur_fronte[1],mur_modo[1],pos,n,dist,umido,grain,colore,ruv));
	s=max(s,mur_uno(mur_tex[2],mur_base[2],mur_fronte[2],mur_modo[2],pos,n,dist,umido,grain,colore,ruv));
	return max(s,mur_uno(mur_tex[3],mur_base[3],mur_fronte[3],mur_modo[3],pos,n,dist,umido,grain,colore,ruv));
}
