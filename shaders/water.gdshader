shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
uniform bool disc = false;
uniform vec4 waves[4];
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (!disc) {
		float w = sin(UV.x*23.0+UV.y*12.0-TIME*12.0)+0.4*sin(UV.x*52.0+UV.y*19.0-TIME*19.0);
		VERTEX += NORMAL*w*mix(0.009,0.036,COLOR.b)*COLOR.g*(1.0-UV2.y);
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
void fragment() {
	float falling = COLOR.b;
	float flow = disc ? 0.0 : COLOR.r;
	float travel = UV.y - TIME;
	vec2 uv = disc ? wp.xz * 0.19 + vec2(0.036,0.013)*TIME : vec2(UV.x*0.84,travel*0.68);
	vec2 uv2 = disc ? wp.zx*0.39 - vec2(0.03,0.056)*TIME : vec2(UV.x*2.7+0.07*sin(3.1*travel+UV.x*7.0),travel*1.35);
	vec3 a = texture(tex,uv).rgb;
	vec3 b = texture(tex,uv2).rgb;
	float grain = dot(a+b,vec3(0.20,0.24,0.06));
	vec2 current = vec2(UV.x*10.0, travel*5.7);
	float broad = noise2(current + a.rg*2.7);
	float lace = noise2(current*vec2(3.2,2.4)+b.gr*2.5);
	float streak = clamp(0.48*broad+0.32*lace+0.20*grain,0.0,1.0);
	vec2 perturb = (a.rg+b.gr-1.0) * (0.18 + flow*0.46);
	float foam = flow*smoothstep(0.54,0.74,grain)*0.46 + falling*(0.14+streak*0.54) + UV2.y*0.62*float(!disc);
	foam += falling*(0.68*streak-0.21) + flow*0.42*smoothstep(0.56,0.81,streak);
	float fade = COLOR.g;
	if (disc) {
		perturb += 0.13*vec2(noise2(wp.xz*4.5+vec2(TIME*0.48,0.0))-0.5,noise2(wp.zx*7.0+vec2(0.0,-TIME*0.62))-0.5);
		fade = 1.0-smoothstep(0.965,1.0,UV2.y);
		for(int j=0;j<4;j++) {
			vec4 wave = waves[j];
			vec2 rad = wp.xz-wave.xz;
			float d = length(rad);
			float front = d-wave.w*1.75;
			float strength = (1.0-smoothstep(0.12,0.72,abs(front)))*(1.0-smoothstep(0.2,1.7,wave.w))*step(0.001,wave.w)*(1.0-smoothstep(0.18,0.75,abs(wave.y-wp.y)));
			perturb += rad/max(d,0.01)*sin(front*18.0)*strength*0.36;
			foam += strength*0.12;
		}
	} else {
		float edge = 1.0-abs(UV2.x*2.0-1.0);
		fade *= smoothstep(0.0,0.28,edge+(streak-0.5)*0.52);
		fade *= mix(1.0,0.14+0.88*smoothstep(0.21,0.56,streak),falling);
	}
	if (dot(NORMAL,VIEW)<0.0) NORMAL = -NORMAL;
	NORMAL = normalize(NORMAL+(VIEW_MATRIX*vec4(perturb.x,falling*perturb.y*0.25,perturb.y,0.0)).xyz);
	float fres = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
	foam = clamp(foam,0.0,1.0);
	ALBEDO = mix(vec3(0.022,0.078,0.086)+vec3(0.035,0.062,0.065)*fres,vec3(0.53,0.66,0.67),foam);
	EMISSION = foam*vec3(0.022,0.042,0.048);
	ROUGHNESS = mix(0.12,0.48,foam);
	SPECULAR = 0.68;
	ALPHA = clamp((disc?0.71:0.47)+fres*0.32+0.42*foam,0.0,0.97)*fade;
}

