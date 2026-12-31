shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
varying float life;
void vertex(){
	life = 1.0;
	if(COLOR.r>0.5){
		float duration = sqrt(8.0*UV2.x/9.81);
		float t = fract(TIME/duration + COLOR.b);
		VERTEX += NORMAL*UV2.y*(0.06+t) + vec3(0,4.0*UV2.x*t*(1.0-t),0);
		life = 1.0-t*t;
		NORMAL = vec3(0,1,0);
	}
}
float hash2(vec2 p) {
	vec3 v=fract(p.xyx*vec3(0.1031,0.1030,0.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float noise2(vec2 p){
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),mix(hash2(i+vec2(0,1)),hash2(i+1.0),f.x),f.y);
}
void fragment(){
	vec2 q = UV*2.0-1.0;
	float r = length(q);
	float f = 1.0-smoothstep(0.2,1.0,r);
	if(COLOR.r<0.5) {
		vec2 outwards = q/max(r,0.006);
		float grain = texture(tex,q*2.6-outwards*TIME*0.85).g;
		float dist = r*(1.0+COLOR.b*1.25);
		float churn = noise2(q*9.0-outwards*TIME*1.25);
		float fizz = noise2(q*26.0-outwards*TIME*3.0);
		float ring = cos(dist*19.0-TIME*7.5+grain*3.0+noise2(q*6.0+TIME*0.35)*3.1);
		f *= ((1.0-smoothstep(0.05,0.95,dist))*smoothstep(0.24,0.76,grain*0.22+churn*0.45+fizz*0.33) + smoothstep(0.57,0.99,ring)*0.24*churn);
	}
	if(dot(NORMAL,VIEW)<0.0) NORMAL = -NORMAL;
	ALBEDO = vec3(0.56,0.74,0.75);
	EMISSION = vec3(0.05,0.085,0.09);
	ROUGHNESS = 0.32;
	ALPHA = f*life*(0.63+COLOR.g*0.35);
}

