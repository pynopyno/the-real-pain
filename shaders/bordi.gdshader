shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2DArray rock : repeat_enable, filter_linear_mipmap;
uniform sampler2DArray relief : repeat_enable, filter_linear_mipmap;
uniform int family = 0; // 0 scisto, 1 metallo, 2 foglie, 3 muschio
varying vec3 wp;
void vertex(){
	wp = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec3 n=normalize((INV_VIEW_MATRIX * vec4(NORMAL,0.)).xyz);
	vec3 w=pow(abs(n),vec3(3.));
	w/=max(dot(w,vec3(1.)),.001);
	vec3 p=wp*(family==0 ? 1.24 : (family==1 ? 2.45 : 3.17));
	p.y=-p.y;
	float k= family==1 ? 2. : (family==0 ? 3. : 7.);
	vec3 grit=texture(rock,vec3(p.zy,k)).rgb*w.x+texture(rock,vec3(p.xz,k)).rgb*w.y+texture(rock,vec3(p.xy,k)).rgb*w.z;
	vec3 grain=clamp(1.+(grit-.5)*(family==1 ? 2.8 : 2.3),vec3(.18),vec3(1.65));
	vec3 c=COLOR.rgb;
	if(family>=2){      // il verde freddo della grotta, non oliva (palette del committente)
		float lume=dot(c,vec3(.3,.55,.15));
		c=mix(c,lume*vec3(.42,1.5,.86),.62);
	}
	if(family==2){
		c*=vec3(.85,1.08,.96);
		BACKLIGHT=c*.22;
	}
	if(family==1){
		float rust=smoothstep(.57,.74,grit.x+.1*sin(p.x*11.+p.z*8.));
		c=mix(c,c*vec3(1.1,.65,.41),rust);
		c=mix(c,vec3(dot(c,vec3(.32,.54,.14))),.23);
		METALLIC= .3*(1.-rust);
	}
	ALBEDO=c*grain;
	ROUGHNESS=clamp((family==1 ? .57 : .76)+(grit.y-.5)*.8,.34,.98);
	SPECULAR=family==2 ? .18 : .28;
	if(family!=2){
		vec2 a=texture(relief,vec3(p.zy,k)).xy*2.-1.;
		vec2 b=texture(relief,vec3(p.xz,k)).xy*2.-1.;
		vec2 d=texture(relief,vec3(p.xy,k)).xy*2.-1.;
		vec3 slope=vec3(0.,a.y,a.x)*w.x+vec3(b.x,0.,-b.y)*w.y+vec3(d.xy,0.)*w.z;
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*(slope-n*dot(n,slope))*(family==1 ? .47 : .99));
	}
}
