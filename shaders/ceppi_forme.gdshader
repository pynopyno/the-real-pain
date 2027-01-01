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
varying vec3 origine;
#define REST_SURFACE
varying vec3 rest_normal;
#include "res://shaders/patina.gdshaderinc"
#include "res://shaders/lesioni.gdshaderinc"
void vertex(){
	rest=VERTEX;
	origine=rest;
	if(species==1 || species==2 || species==4 || species==5 || species==6){
		origine=vec3(UV2.xy,2.*(COLOR.b+COLOR.a/255.)-1.);
	}
	rest_normal=NORMAL;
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
		float arms=UV.x>100.5 ? 0. : clamp(UV.y,0.,1.);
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
	if(!FRONT_FACING)NORMAL=-NORMAL;
	vec3 base=texture(skin,UV,species==5?1.8:0.).rgb;
	float lit=eye;
	if(species==6){
		vec2 delta=abs(UV-vec2(.0667,.668));
		float mask=length(vec2(delta.x,delta.y-.032));
		lit=(1.-smoothstep(.013,.020,mask))*smoothstep(.23,.72,base.r);
	}
	float lum=dot(base,vec3(.28,.6,.12));
	vec3 ombra=vec3(.012,.009,.007);
	vec3 pelle=vec3(.131,.122,.094);
	vec3 bordo=vec3(.168,.146,.094);
	vec3 resina=vec3(.067,.038,.020);
	float sangue=.33;
	float lucido=.27;
	if(species==2){pelle=vec3(.104,.113,.104);bordo=vec3(.244,.218,.173);resina=vec3(.062,.064,.054);sangue=.61;}
	if(species==3){pelle=vec3(.184,.109,.081);bordo=vec3(.162,.057,.032);resina=vec3(.052,.012,.008);sangue=.92;}
	if(species==4){pelle=vec3(.089,.078,.050);bordo=vec3(.178,.117,.059);resina=vec3(.128,.061,.027);lucido=.78;}
	if(species==5){pelle=vec3(.127,.131,.102);bordo=vec3(.124,.087,.063);resina=vec3(.064,.037,.026);sangue=.71; }
	if(species==6){pelle=vec3(.208,.185,.151);bordo=vec3(.207,.182,.153);resina=vec3(.134,.049,.036);sangue=.82;lucido=.72;}
	if(species==7){pelle=vec3(.112,.114,.098);bordo=vec3(.198,.170,.128);resina=vec3(.043,.047,.044);lucido=.58;}
	if(species==8){pelle=vec3(.117,.109,.087);bordo=vec3(.126,.079,.061);resina=vec3(.112,.038,.024);sangue=.67;lucido=.55;}
	vec4 fibre=surface_grain(origine*4.25,species==4 || species==7 ?6.:5.,VERTEX,NORMAL);
	vec3 maps=cicatrici(origine*(species==8?1.39:2.35));
	vec3 carapace=pelle*(.14+lum*2.32);
	carapace=mix(carapace,vec3(lum)*pigment,.085);
	if(species==1)carapace*=.76;
	if(species==2)carapace+=vec3(.023,.024,.021);
	if(species==5)carapace=pelle*(.42+.59*maps.r+.28*lum);
	if(species==6)carapace=pelle*(.034+2.25*lum);
	if(species==8)carapace=pelle*(.68+.54*maps.r+.37*maps.b);
	if(UV.x>100.5) {
		float mat=UV.x-100.;
		float rank=UV.y;
		// Dark lamina, dentine, gland, blade, scute, membrane.
		if(mat<1.5)carapace=(ombra+resina*.28)*(.65+.57*rank);
		else if(mat<2.5)carapace=mix(vec3(.061,.036,.022),vec3(.32,.259,.175),smoothstep(.18,.95,rank));
		else if(mat<3.5){carapace=mix(resina,bordo,.45+.37*maps.b);lucido=.86;}
		else if(mat<4.5)carapace=mix(mix(ombra,resina,.67),bordo,rank*rank*.74);
		else if(mat<5.5)carapace=mix(resina,bordo,rank*.38+.15*maps.b);
		else carapace=mix(vec3(.061,.018,.015),vec3(.177,.133,.105),rank*.58+.35*maps.b);
		carapace*=.68+.36*smoothstep(.04,.40,rank);
	}
	if(species==7 && rest.y>-.08)carapace=mix(carapace*vec3(.81,.29,.22),carapace,shell);
	carapace=dermide(carapace,maps,fibre,sangue);
	ALBEDO=mix(carapace,vec3(.188,.033,.019),hit*.61);
	ROUGHNESS=clamp(.44+.28*fibre.a-.16*lucido-.14*maps.r-.05*shell,.245,.79);
	SPECULAR=.32+.14*maps.r;
	METALLIC=.09*shell;
	// Un debolissimo riflesso nel buio limitato alle orbite.
	ALBEDO=mix(ALBEDO,iris*.16,lit);
	EMISSION=iris*lit*(.73+pose.w*.64)*(1.-dead)+vec3(.039,.003,.001)*hit;
}
