shader_type spatial;
render_mode cull_disabled;
uniform sampler2D skin : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform int species;
uniform vec3 iris : source_color;
uniform vec3 pigment : source_color;
instance uniform vec4 pose; // passo, intensità, attacco, allerta
instance uniform float hit;
instance uniform float shell;
instance uniform float dead;
instance uniform float turn;
varying float eye;
varying vec3 rest;
void vertex(){
	rest=VERTEX;
	eye=UV.x < -90.0 ? 1.0:0.0;
	float phase=pose.x;
	float walk=pose.y;
	float bite=pose.z;
	float side=sign(rest.x);
	float limb=1.0-smoothstep(-.30,-.04,rest.y);
	float front=smoothstep(.02,.32,rest.z);
	float alive=1.0-dead;
	if(species==3){
		float beat=sin(phase+step(.0,rest.z)*2.65)*side;
		VERTEX.z+=.115*beat*walk*limb;
		VERTEX.y+=.063*max(0.,cos(phase)*side)*limb*walk;
		VERTEX.x+=.048*sin(phase)*smoothstep(.15,.5,-rest.z);
		VERTEX.y+=.068*front*bite;
	}else if(species==4){
		VERTEX.y+=sin(phase)*.012+turn*rest.x*.78;
		VERTEX.z+=.022*limb*sin(phase+side);
	}else if(species==6){
		VERTEX.x+=.023*sin(phase*1.4+rest.z*6.);
		// Il muso guarda +Z come le braccia in affondo.
		float head=smoothstep(.05,.14,rest.z)*smoothstep(.06,.16,rest.y);
		VERTEX.z+=bite*(.16*smoothstep(.11,.30,abs(rest.x))+.095*head);
		VERTEX.y-=.034*bite*head;
	}else if(species==7){
		float feet=smoothstep(.16,.27,abs(rest.x));
		VERTEX.z+=feet*(sin(phase+rest.z*15.)*.069*side*walk+.115*bite);
		VERTEX.y+=feet*(.075*abs(sin(phase+rest.z*15.))*walk+.08*bite);
		VERTEX.x+=side*shell*.022*(1.0-feet);
	}else if(species==8){
		if(eye>.5){      // nel modello sono dischetti di taglio, invisibili da davanti: si girano verso chi guarda
			vec3 c=rest.x<-.005 ? vec3(-.035,.382,.2506):vec3(.025,.382,.243);
			vec3 o=VERTEX-c;
			VERTEX=c+vec3(o.x,o.z*1.25,o.y+.003);
		}
		float arms=smoothstep(.103,.178,abs(rest.x))*(1.0-smoothstep(.22,.40,rest.y));
		float hands=arms*(1.0-smoothstep(-.33,.26,rest.y));
		VERTEX.z+=walk*side*sin(phase)*(.075*limb-.12*hands)*(1.-bite);
		VERTEX.z+=hands*bite*.47;
		VERTEX.y+=hands*bite*.28+walk*limb*.041*max(0.,side*cos(phase));
		VERTEX.x-=side*bite*hands*.094;
		VERTEX.x+=.016*sin(phase*.5)*smoothstep(.03,.45,rest.y);
	}else{
		VERTEX.y+=front*(pose.w*.10+bite*.055);
		VERTEX.z+=front*(.07*bite-.033*pose.w);
	}
	if(species==5)VERTEX.y+=.104;
	VERTEX.y+=alive*(.006*sin(phase+rest.z*3.)+.018*abs(sin(phase))*walk)-hit*.048;
	VERTEX.z+=bite*.103-hit*.089;
	VERTEX.y*=1.-dead*.6;
}
void fragment(){
	vec3 base=texture(skin,UV).rgb;
	if(species==8){
		vec3 v=rest*vec3(57.,33.,66.);
		float veins=abs(sin(v.y+2.*sin(v.x+sin(v.z*1.3))+sin(v.x*2.7+v.z)));
		base=vec3(.26,.205,.17)*(.78+.36*veins)*(.8+.24*sin(v.z*.42+v.y*.29));
	}
	if(species==7){
		base=mix(base,vec3(dot(base,vec3(.33)))*vec3(.64,.86,.92),.55);
		if(rest.y>-.08)base=mix(base*vec3(.68,.24,.21),base*1.35,shell);
	}
	if(species==1 || species==5)base=mix(base,vec3(dot(base,vec3(.33))),.58);
	// Reviook ha già le orbite dipinte. Isolare i bianchi, evitando denti e macchie dorsali.
	float lit=eye;
	if(species==6){
		vec2 center=vec2(.0667,.668);
		vec2 delta=abs(UV-center);
		float mask=length(vec2(delta.x,delta.y-.032));
		lit=(1.-smoothstep(.013,.020,mask))*smoothstep(.23,.72,base.r);
		base=mix(base,vec3(dot(base,vec3(.333))),.52);
	}
	ALBEDO=mix(base*pigment,vec3(.48,.085,.043),hit*.66);
	ROUGHNESS=.57-.23*shell;
	METALLIC=.28*shell;
	EMISSION=iris*lit*(1.75+pose.w*3.4)*(1.-dead)+vec3(.28,.025,.009)*hit;
	if(species==5)EMISSION+=iris*pose.w*.8*smoothstep(.28,.39,rest.z);
	if(!FRONT_FACING)NORMAL=-NORMAL;
}
