shader_type spatial;
// COLOR.a identifica gli occhi. UV2.x indica la zampa e UV2.y il segmento.
instance uniform float worm = 0.0;     // 1 = si contorce lungo Y
instance uniform float rear = 0.0;     // 1 = zampe davanti alzate, sta per mordere
instance uniform vec4 eyes : source_color = vec4(1.0, 0.6, 0.05, 1.0);   // a = 0: spenti (morto)
instance uniform float hit = 0.0;      // appena colpito, da 1 a 0
instance uniform vec3 hit_dir = vec3(0.0, 0.0, -1.0);   // verso cui lo spinge il colpo, nello spazio del ragno
// Le punte sono bersagli in coordinate locali. Lo zero mantiene la posa originale
// sui modelli senza un controller, ad esempio le anteprime statiche.
instance uniform vec3 toe0 = vec3(0.0);
instance uniform vec3 toe1 = vec3(0.0);
instance uniform vec3 toe2 = vec3(0.0);
instance uniform vec3 toe3 = vec3(0.0);
instance uniform vec3 toe4 = vec3(0.0);
instance uniform vec3 toe5 = vec3(0.0);
instance uniform vec3 toe6 = vec3(0.0);
instance uniform vec3 toe7 = vec3(0.0);
instance uniform vec4 posture = vec4(0.0);
instance uniform vec4 impulse = vec4(0.0);
vec3 pitch(vec3 p) {
	float c=cos(posture.z);
	float s=sin(posture.z);
	vec3 q=vec3(p.x,p.y*c+p.z*s,p.z*c-p.y*s);
	float cr=cos(impulse.y), sr=sin(impulse.y);
	q.xy=vec2(q.x*cr-q.y*sr,q.y*cr+q.x*sr);
	float cy=cos(impulse.z), sy=sin(impulse.z);
	q.xz=vec2(q.x*cy+q.z*sy,q.z*cy-q.x*sy);
	return q;
}

vec3 target_for(int i) {
	if (i < 4) {
		if (i < 2) { return i == 0 ? toe0 : toe1; }
		return i == 2 ? toe2 : toe3;
	}
	if (i < 6) { return i == 4 ? toe4 : toe5; }
	return i == 6 ? toe6 : toe7;
}

// Rotazione minima di un segmento rigido dalla posa di riposo alla posa corrente.
vec3 turn_segment(vec3 p, vec3 a, vec3 b) {
	vec3 v = cross(a,b);
	return p + cross(v,p) + cross(v,cross(v,p)) / max(0.0001,1.0+dot(a,b));
}

#define REST_SURFACE
varying vec3 rest_normal;
#include "res://shaders/patina.gdshaderinc"
varying vec3 rest_pos;
void vertex() {
	rest_pos = VERTEX;
	rest_normal = NORMAL;
	if (UV2.x >= 0.0 && dot(toe0,toe0)>0.01) {
		int id = int(UV2.x + 0.5);
		int pair_id = id / 2;
		float side = (id % 2 == 0) ? 1.0 : -1.0;
		float angle = mix(0.95,-0.95,float(pair_id)/3.0);
		vec3 radial = vec3(cos(angle)*side,0.0,sin(angle));
		vec3 up = vec3(0.0,1.0,0.0);
		vec3 hip0 = vec3(0.17*side,0.05,0.12+0.10*(1.5-float(pair_id)));
		vec3 knee0 = hip0 + radial*0.52 + up*0.42;
		vec3 tip0 = hip0 + radial*((pair_id==0 || pair_id==3)?1.12:0.98) - up*0.36;
		vec3 hip = pitch(hip0) + vec3(impulse.x,posture.xy);
		vec3 tip = target_for(id);
		if (pair_id==0) { tip += vec3(-0.075*side,0.55,0.055)*rear; }
		float a = length(knee0-hip0);
		float b = length(tip0-knee0);
		vec3 axis = normalize(tip-hip);
		float d = clamp(length(tip-hip),abs(a-b)+0.002,a+b-0.002);
		tip = hip+axis*d;
		float along = (a*a-b*b+d*d)/(2.0*d);
		vec3 pole = normalize(up-axis*axis.y);
		vec3 knee = hip + axis*along + pole*sqrt(max(0.0,a*a-along*along));
		if (abs(UV2.y-0.5)<0.002) {
			VERTEX += knee-knee0;
		} else {
			bool upper = UV2.y<0.5;
			vec3 before = normalize(upper ? knee0-hip0 : tip0-knee0);
			vec3 after = normalize(upper ? knee-hip : tip-knee);
			VERTEX = knee+turn_segment(VERTEX-knee0,before,after);
			NORMAL = normalize(turn_segment(NORMAL,before,after));
		}
	} else {
		// UV2.x=-2 distingue i cheliceri dal resto della testa.
		if (UV2.x < -1.5) {
			float side=sign(VERTEX.x);
			vec3 pivot=vec3(0.08*side,0.02,0.36);
			vec3 a=normalize(vec3(-0.03*side,-0.22,0.08));
			vec3 b=normalize(mix(a,vec3(0.42*side,-0.18,0.91),posture.w));
			VERTEX=pivot+turn_segment(VERTEX-pivot,a,b);
			NORMAL=turn_segment(NORMAL,a,b);
		}
		VERTEX=pitch(VERTEX)+vec3(impulse.x,posture.xy);
		NORMAL=pitch(NORMAL);
	}
	if (hit > 0.0 && dot(toe0,toe0)<0.01) {
		float h = hit * hit * (3.0 - 2.0 * hit);
		vec3 at = VERTEX;
		VERTEX.y -= dot(at.xz, hit_dir.xz) * 0.55 * h;      // si inclina dalla parte opposta al colpo
		VERTEX += hit_dir * 0.16 * h * (UV2.x >= 0.0 ? 1.0 - 0.8 * UV2.y : 1.0);      // il corpo cede, le punte restano piantate
		VERTEX.y -= 0.10 * h * (UV2.x >= 0.0 ? 1.0 - UV2.y : 1.0);
		if (UV2.x >= 0.0) {
			VERTEX.xz *= 1.0 - 0.20 * h * UV2.y;
			VERTEX.y += sin(TIME * 55.0 + UV2.x * 2.1) * 0.09 * h * UV2.y;
		}
	}
	if (worm > 0.5) {
		float a = VERTEX.y;
		VERTEX.x += sin(a * 2.2 - TIME * 7.0) * 0.13 * a;
		VERTEX.z += cos(a * 1.7 - TIME * 5.3) * 0.13 * a;
	}
	// da lontano gli occhi si allargano, cosi' restano due punti accesi nel buio
	if (COLOR.a > 0.5) VERTEX += NORMAL * max(length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) - 6.0, 0.0) * 0.00055;
}
#include "res://shaders/lesioni.gdshaderinc"
uniform int ceppo;
uniform vec3 iride : source_color;
void fragment() {
	vec4 fibre=surface_grain(rest_pos*2.07,ceppo==9 || ceppo==11 ?5.:6.,VERTEX,NORMAL);
	vec3 maps=cicatrici(rest_pos);
	float lum=dot(COLOR.rgb,vec3(.29,.54,.17));
	float spec=.32;
	vec3 guscio=vec3(.069,.066,.059);
	vec3 scaglia=vec3(.181,.133,.089);
	if(ceppo==10){
		guscio=vec3(.077,.046,.039);
		scaglia=vec3(.156,.068,.043);
	}else if(ceppo==9){
		guscio=vec3(.091,.023,.016);
		scaglia=vec3(.197,.113,.083);
		spec=.57;
	}else if(ceppo==11){
		guscio=vec3(.052,.050,.042);
		scaglia=vec3(.218,.194,.154);
		spec=.43;
	}
	vec3 carapace=mix(guscio,scaglia,smoothstep(.09,.34,lum))*(.30+lum*2.);
	if(ceppo==9)carapace=mix(carapace,vec3(.16,.047,.027),.3);
	if(ceppo==11)carapace+=vec3(.014,.012,.009);
	if(ceppo==10 && COLOR.a>.1)carapace=mix(vec3(.079,.029,.015),vec3(.203,.129,.072),maps.b);
	ALBEDO=dermide(carapace,maps,fibre,ceppo==9?.89:.46);
	ROUGHNESS=clamp(.35+fibre.a*.33-.16*maps.r,.245,.77);
	SPECULAR=spec;
	if(COLOR.a>.5){
		ALBEDO=iride*.14;
		EMISSION=iride*.76*eyes.a*(1.-.7*hit);
	}else EMISSION=vec3(.0);
}
