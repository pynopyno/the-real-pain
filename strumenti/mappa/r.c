#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <math.h>
static uint32_t n; static int *K; static uint8_t *V; static int *nbk; 
static int find(int x,int y,int z){for(uint32_t i=0;i<n;i++)if(K[3*i]==x&&K[3*i+1]==y&&K[3*i+2]==z)return i;return -1;}
static int fl(int a){return a>=0?a/16:-((15-a)/16);}
static int id(int x,int y,int z){int c=find(fl(x),fl(y),fl(z));if(c<0)return -1;return c*4096+(x&15)+((y&15)<<4)+((z&15)<<8);}
static int nb(int c,int d){int k=c>>12,l=c&4095,s=(d>>1)*4,v=(l>>s)&15;if(d&1){if(v<15)return c+(1<<s);k=nbk[k*6+d];return k<0?-1:(k<<12)|(l&~(15<<s));}if(v>0)return c-(1<<s);k=nbk[k*6+d];return k<0?-1:(k<<12)|(l|(15<<s));}
/* d: 0 -x 1 +x 2 -y 3 +y 4 -z 5 +z */
#define AIR(t) ((t)>=0&&V[t]<125)
int main(int a,char**v){FILE*f=fopen(v[1],"rb");fread(&n,4,1,f);K=malloc(12*n);fread(K,4,3*n,f);for(uint32_t i=0;i<3*n;i++)K[i]-=100000;V=malloc(4096L*n);fread(V,4096,n,f);
 nbk=malloc(24*n);for(uint32_t i=0;i<n;i++)for(int d=0;d<6;d++){int q[3]={K[3*i],K[3*i+1],K[3*i+2]};q[d>>1]+=(d&1)?1:-1;nbk[i*6+d]=find(q[0],q[1],q[2]);}
 int s=-1,e=-1;for(int w=0;w<2;w++){int X=round(atof(v[2+w*3])),Y=round(atof(v[3+w*3])),Z=round(atof(v[4+w*3])),r=-1;for(int y=0;y<6&&r<0;y++)for(int x=-2;x<3&&r<0;x++)for(int z=-2;z<3&&r<0;z++){int c=id(X+x,Y+y,Z+z);if(AIR(c))r=c;}if(w)e=r;else s=r;}
 long N=4096L*n;uint16_t*D=malloc(2*N);memset(D,255,2*N);int*P=malloc(4*N);memset(P,255,4*N);uint8_t*done=calloc(N,1);
 /* bucket queue */ int*cur=malloc(4*N*2),*nx=malloc(4*N*2);long cn=0,nn=0;D[s]=0;cur[cn++]=s;int dist=0;
 while(cn||nn){if(!cn){int*t=cur;cur=nx;nx=t;cn=nn;nn=0;dist++;continue;}int c=cur[--cn];if(done[c]||D[c]!=dist)continue;done[c]=1;if(c==e)break;
  int dn=nb(c,2),B=dn<0||!AIR(dn),W=0;int d2=dn<0?-1:nb(dn,2);int B2=!AIR(d2);static const int h[4]={0,1,4,5};for(int i=0;i<4;i++){int t=nb(c,h[i]);if(!AIR(t))W=1;}
  if(!B&&D[dn]>dist){D[dn]=dist;P[dn]=c;cur[cn++]=dn;}
  for(int i=0;i<4;i++){int t=nb(c,h[i]);if(!AIR(t))continue;int td=nb(t,2);int TB=!AIR(td);if((B||(TB&&(W||B2)))&&D[t]>dist){D[t]=dist;P[t]=c;cur[cn++]=t;}
   else if(W&&!B&&D[t]>dist+1){D[t]=dist+1;P[t]=c;nx[nn++]=t;}}
  if(B||W){int t=nb(c,3);if(AIR(t)&&D[t]>dist+1){D[t]=dist+1;P[t]=c;nx[nn++]=t;}}}

 if(D[e]==65535){fprintf(stderr,"nessun percorso");return 1;}
 fprintf(stderr,"totale %d",D[e]);for(int c=e;c!=-1;c=P[c]){int k=c>>12;printf("%d %d %d\n",K[3*k]*16+(c&15),K[3*k+1]*16+((c>>4)&15),K[3*k+2]*16+((c>>8)&15));}
 /* a ritroso dall'uscita: quanti metri bisogna risalire da OGNI punto */
 uint16_t*R=D;memset(R,255,2*N);memset(done,0,N);cn=nn=0;dist=0;R[e]=0;cur[cn++]=e;
 #define BB(c) (!AIR(nb(c,2)))
 while(cn||nn){if(!cn){int*t=cur;cur=nx;nx=t;cn=nn;nn=0;dist++;continue;}int t=cur[--cn];if(done[t]||R[t]!=dist)continue;done[t]=1;
  int u=nb(t,3);if(AIR(u)&&R[u]>dist){R[u]=dist;cur[cn++]=u;}
  static const int h[4]={0,1,4,5};int TB=BB(t);
  for(int i=0;i<4;i++){int c=nb(t,h[i]);if(!AIR(c)||R[c]<=dist)continue;int B=BB(c),W=0;for(int j=0;j<4;j++)if(!AIR(nb(c,h[j])))W=1;int d1=nb(c,2),B2=B||!AIR(nb(d1,2));
   if(B||(TB&&(W||B2))){R[c]=dist;cur[cn++]=c;}else if(W&&R[c]>dist+1){R[c]=dist+1;nx[nn++]=c;}}
  int c=nb(t,2);if(AIR(c)&&R[c]>dist+1){int W=0;for(int j=0;j<4;j++)if(!AIR(nb(c,h[j])))W=1;if(BB(c)||W){R[c]=dist+1;nx[nn++]=c;}}}
 FILE*o=fopen(v[8],"wb");fwrite(R,2,N,o);fclose(o);return 0;}
