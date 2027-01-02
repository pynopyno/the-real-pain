// Le macchie seguono la casa anche nella versione con origine mobile.
uniform float usura_casa : hint_range(0.0,1.5) = 1.;
uniform vec3 impronta;
float ro_hash(vec3 p){
    vec3 q=fract(p*vec3(.1031,.11369,.13787));
    q+=dot(q,q.yzx+19.19);
    return fract((q.x+q.y)*q.z);
}
float ro_noise(vec3 p){
    vec3 i=floor(p);
    vec3 t=fract(p);
    t=t*t*(3.-2.*t);
    vec3 j=vec3(1.,0.,0.);
    vec3 k=j.zxy;
    vec3 l=j.yzx;
    vec4 a=vec4(ro_hash(i),ro_hash(i+j),ro_hash(i+l),ro_hash(i+j+l));
    vec4 b=vec4(ro_hash(i+k),ro_hash(i+j+k),ro_hash(i+k+l),ro_hash(i+j+k+l));
    vec4 c=mix(a,b,t.y);
    return mix(mix(c.x,c.y,t.x),mix(c.z,c.w,t.x),t.z);
}
void affioramenti(inout vec3 rgb,inout float rough,vec3 p,vec3 tex,float prop,float layer,float dist){
    float fade=usura_casa*(1.-smoothstep(14.,25.,dist));
    vec2 gap=1.7-abs(mod(p.xz+vec2(1.7,0.),3.4)-1.7);
    float bordo=1.-smoothstep(.21,.98,min(gap.x,gap.y));
    float angolo=1.-smoothstep(.3,1.0,max(gap.x,gap.y));
    float piede=(1.-smoothstep(.08,.86,abs(p.y)))*bordo;
    float alto=smoothstep(1.90,2.60,p.y);
    vec3 q=p+impronta;
    vec3 uvw=mat3(vec3(.8,-.48,.36),vec3(.6,.64,-.48),vec3(0.,.6,.8))*q;
    float grana=clamp(dot(tex,vec3(.34,.48,.18)),.05,1.);
    float zone=ro_noise(uvw*1.72);
    float spruzzi=ro_noise(uvw*7.9+zone);
    float colonie=ro_noise(uvw*26.+spruzzi*2.7);
    float scolo=ro_noise(q*vec3(14.,.91,14.)+zone*.6);
    float polvere=ro_noise(uvw*115.+colonie*2.);
    float acqua=zone*.35+spruzzi*.23+scolo*.185+colonie*.155+grana*.08;
    float deposito=(piede*.165+angolo*.079+alto*bordo*.089)*(1.-.52*prop);
    float massa=acqua+deposito+.028*prop+.08*(usura_casa-1.);
    float umido=smoothstep(.40,.68,massa);
    float muffa=smoothstep(.587,.728,massa+.192*(polvere-.5)+.22*(grana-.49));
    float cenere=smoothstep(.65,.82,polvere*.35+colonie*.26+spruzzi*.22+grana*.17);
    vec3 oli=vec3(.024,.033,.019);
    vec3 sali=vec3(.23,.237,.17);
    vec3 pigmento=mix(oli,vec3(.085,.102,.051),smoothstep(.38,.85,colonie*.6+polvere*.4));
    pigmento=mix(pigmento,sali,cenere*.88);
    vec3 spento=mix(rgb,vec3(dot(rgb,vec3(.3,.52,.18))),.20);
    vec3 outcol=spento*mix(vec3(.98,.94,.885),vec3(.43,.465,.39),umido);
    outcol=mix(outcol,pigmento*(.31+1.25*grana),muffa*.84);
    if(prop>.5 && layer>.5 && layer<1.5){
        float ossido=smoothstep(.45,.65,acqua+.28*(polvere-.5));
        outcol=mix(outcol,vec3(.126,.047,.015)*(.3+grana),ossido*.72);
    }
    outcol*=mix(1.,.62,clamp(deposito*2.2,0.,1.));
    float k=clamp(fade,0.,1.);
    rgb=mix(rgb,outcol,k);
    rough=mix(rough,mix(max(.38,rough-.23*umido),.94,muffa),k);
}
