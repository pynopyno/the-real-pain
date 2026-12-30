shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Strati 0..3 scisto, calcare, ardesia e basalto. 4..7 conci, conchiglie, tufo e detrito.
// Il colore e' un fattore relativo al bioma, centrato su 0.5 in spazio lineare.
uniform sampler2DArray strata : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray relief : repeat_enable, filter_linear_mipmap_anisotropic;
global uniform float rock_detail;
uniform float ground = 1.0; // 1 caverna, 0 statua, -1 architettura
uniform float dark = 0.70;
uniform float cut = 0.0;
uniform bool temple = false;
uniform vec3 seal_axis = vec3(0.,0.,1.);
uniform vec3 seal = vec3(9000.0);
varying vec3 wp;
varying vec3 lp;
void vertex(){
	wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	lp = VERTEX;
}
struct SampleRock { vec3 color; vec3 slope; float rough; };
SampleRock stone(vec3 p, vec3 w, float layer, float detail){
	vec3 u = vec3(p.x,-p.y,p.z);
	SampleRock s;
	s.color = texture(strata,vec3(u.zy,layer)).rgb*w.x
			+ texture(strata,vec3(u.xz,layer)).rgb*w.y
			+ texture(strata,vec3(u.xy,layer)).rgb*w.z;
	s.slope=vec3(0.0);
	s.rough=0.6;
	if(detail>0.0){
		vec4 a=texture(relief,vec3(u.zy,layer));
		vec4 b=texture(relief,vec3(u.xz,layer));
		vec4 c=texture(relief,vec3(u.xy,layer));
		s.rough=dot(vec3(a.a,b.a,c.a),w);
		a.xy=a.xy*2.0-1.0; b.xy=b.xy*2.0-1.0; c.xy=c.xy*2.0-1.0;
		s.slope=vec3(0.,a.y,a.x)*w.x+vec3(b.x,0.,-b.y)*w.y+vec3(c.xy,0.)*w.z;
	}
	return s;
}
SampleRock combine(SampleRock a, SampleRock b, float t){
	return SampleRock(mix(a.color,b.color,t),mix(a.slope,b.slope,t),mix(a.rough,b.rough,t));
}
void fragment(){
	vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
	vec3 normal_local=ground<0. ? transpose(mat3(MODEL_MATRIX))*n : n;
	vec3 wt=pow(abs(normal_local),vec3(5.0));
	wt/=max(dot(wt,vec3(1.)),0.00001);
	float dist=length(VERTEX);
	float detail=rock_detail*(1.-smoothstep(14.,30.,dist));
	float wet=COLOR.a;
	vec3 base=COLOR.rgb;
	float gray=dot(base,vec3(.30,.58,.12));
	float veins=0.5+0.20*sin(wp.x*.37+wp.z*.17+wp.y*.65)+0.13*sin(wp.z*.79-wp.x*.58)+0.12*cos(wp.x*1.41+wp.y*1.64);
	SampleRock s;
	if(ground>0.5){
		// Grande composizione geologica continua, variata a scala di diversi metri.
		float bed=0.5+0.25*sin(wp.x*.104+wp.z*.075+wp.y*.134)+0.22*sin(wp.z*.163-wp.y*.113)+0.09*veins;
		float g=clamp(bed*3.85-.44+0.83*(wet-.5),0.,3.);
		float k=min(floor(g),2.);
		vec3 p=wp;
		p.y+=.21*sin(wp.z*.73+wp.x*.59)+.14*sin(wp.x*1.14-wp.z*.28);
		p.xz+=.18*vec2(sin(wp.z*.52+wp.y*.6),cos(wp.x*.74));
		float scale=mix(.25,.51,UV.y);
		s=stone(p*scale,wt,k,detail);
		SampleRock other=stone(p*scale*1.27+vec3(.17,.37,.11),wt,k+1.,detail);
		s=combine(s,other,smoothstep(.15,.85,(g-k)+.15*(veins-.5)));
		float floor_mix=smoothstep(.68,.94,n.y+.16*(veins-.5))*(1.-UV.y);
		if(floor_mix>0.) s=combine(s,stone(wp*.49,wt,7.,detail),floor_mix*.85);
		float worked=smoothstep(.05,.96,UV.x+.10*(veins-.5));
		if(worked>0.) s=combine(s,stone(wp*.32,wt,4.,detail),worked*(.43+.32*abs(n.y))*(1.-smoothstep(.3,.73,-n.y)));
		base=mix(vec3(gray),base,.46);
		float moss=smoothstep(.50,.80,veins+.42*(wet-.50)+.13*n.y-.22*floor_mix)*(1.-worked*.65);
		base*=mix(vec3(1.),vec3(.59,.83,.43),moss*.84);
		base*=mix(.85,1.10,veins);
	}else if(ground<0.){
		s=combine(stone(lp*.72,wt,6.,detail),stone(lp*.32,wt,4.,detail),cut);
		vec3 d=lp-seal;
		float pattern=(1.-smoothstep(1.82,2.1,length(d-vec3(0.,1.22,0.))))*(1.-smoothstep(2.42,2.56,d.y));
		pattern*=1.-smoothstep(.17,.30,abs(dot(d,seal_axis)));
		if(temple) pattern=max(pattern,smoothstep(1.5,1.62,-lp.z)*(1.-smoothstep(1.82,1.97,-lp.z))*smoothstep(.48,.65,lp.y));
		pattern*=1.-smoothstep(.25,.68,abs(n.y));
		if(pattern>.0){
			vec3 origin=temple ? vec3(0.,2.05,0.) : seal+vec3(0.,1.18,0.);
			s=combine(s,stone((lp-origin)*.69+.5,wt,5.,detail),pattern);
			s.color*=1.+pattern*.23;
		}
		s.slope=mat3(MODEL_MATRIX)*s.slope;
		base=pow(base,vec3(.66))*.74;
	}else{
		s=stone(wp*.76,wt,6.,detail);
		base=pow(base,vec3(.62))*.75;
	}
	vec3 grain=clamp((s.color-.5)*2.12+1.,vec3(.12),vec3(1.80));
	ALBEDO=base*dark*grain;
	float film=smoothstep(.47,.95,wet+.18*(veins-.5));
	ROUGHNESS=clamp(.25+s.rough*.94-film*.36,.26,.98);
	SPECULAR=.21+.15*film;
	vec3 slope=s.slope-n*dot(n,s.slope);
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*slope*detail*.91);
}

