import numpy as np,sys
from PIL import Image,ImageDraw,ImageFont
from scipy import ndimage
from an2 import run; from need import cells
s=int(sys.argv[1]);m,r,e=run(s);P,R,fl=cells(s);P=P.astype(float)
pr=np.array(m['prim']);path=np.array(m['path']);F='/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf'
font=lambda z,b=0:ImageFont.truetype(F%('-Bold' if b else ''),z)
# tipo di ogni cella: 0 galleria/sala principale, 1 pozzo, 2 ramo o via alternativa
def onpath(p):
    a=path[:-1];d=path[1:]-a;t=np.clip(((p-a)*d).sum(1)/np.maximum((d*d).sum(1),1e-6),0,1);return np.linalg.norm(a+d*t[:,None]-p,axis=1).min()
kind=np.array([1 if q[8]==0 else (0 if max(onpath(q[:3]+q[3:6]*u) for u in (0,.5,1))<9 else 2) for q in pr])
best=np.full(len(P),1e9);T=np.zeros(len(P),int)
o=np.argsort(P[:,1]);Y=P[o,1]
for q,k in zip(pr,kind):
    a=q[:3];d=q[3:6];rr=max(q[6],q[7])*1.35;lo=min(a[1],a[1]+d[1])-rr;hi=max(a[1],a[1]+d[1])+rr
    ii=o[np.searchsorted(Y,lo):np.searchsorted(Y,hi)];v=P[ii]-a;t=np.clip((v@d)/max(d@d,1e-6),0,1);D=np.linalg.norm(v-t[:,None]*d,axis=1)-(q[6]+(q[7]-q[6])*t)
    g=D<best[ii];best[ii[g]]=D[g];T[ii[g]]=k
c=P[:,[0,2]].mean(0);_,_,vt=np.linalg.svd((P[::50,[0,2]]-c),full_matrices=False)
H=(P[:,[0,2]]-c)@vt[0];Q=(P[:,[0,2]]-c)@vt[1];dep=-P[:,1]
rh=(r[:,[0,2]]-c)@vt[0];rq=(r[:,[0,2]]-c)@vt[1];rd=-r[:,1].astype(float)
# risalita locale: quanto si deve salire in piu' rispetto alla via principale alla stessa quota
yy=np.arange(-int(m['depth'])-60,60);mainR=np.zeros(len(yy))
rk={tuple(k):v for k,v in zip(P.astype(int)[fl|True][:0],[])}
from scipy.spatial import cKDTree
RT=cKDTree(P);_,ix=RT.query(r);rR=R[ix].astype(float)
for i,y in enumerate(yy):
    w=np.abs(r[:,1]-y)<=6;mainR[i]=rR[w].min() if w.any() else np.nan
mainR=np.interp(yy,yy[~np.isnan(mainR)],mainR[~np.isnan(mainR)])
loc=R-np.interp(P[:,1],yy,mainR);trap=fl&(R<65535)&(loc>=4)
COL=np.array([[232,170,92],[86,172,232],[150,196,120]],float)
def xray(h,v,t,w,hh,x0,y0,sc,gain):
    img=np.zeros((hh,w,3));acc=np.zeros((hh,w))
    n=int(np.ceil(sc))
    for k in range(3):
        g=t==k;a=np.zeros((hh,w));X=((h[g]-x0)*sc).astype(int);V=((v[g]-y0)*sc).astype(int);ok=(X>=0)&(X<w)&(V>=0)&(V<hh);np.add.at(a,(V[ok],X[ok]),1.)
        if n>1: a=ndimage.uniform_filter(a,n)*n*n/ (1)
        a=ndimage.gaussian_filter(a,.6*max(1,sc*.45));al=1-np.exp(-a*gain/max(1,1/sc**2 if sc<1 else 1))
        edge=ndimage.gaussian_gradient_magnitude((a>.35).astype(float),.8);al=np.clip(al*.62+edge*.55,0,.9)
        img=img*(1-al[...,None])+COL[k]*al[...,None]
    return img
W,Hh=2500,2560;bg=np.array([15,14,17]);im=np.ones((Hh,W,3))*bg
def put(x,y,a):
    h,w=a.shape[:2];z=a.max(2,keepdims=True)/255;im[y:y+h,x:x+w]=im[y:y+h,x:x+w]*(1-np.clip(z*1.2,0,1))+a
sc=(Hh-330)/(dep.max()+30);x0=H.min()-10;LX,LY=170,230
mw=int((H.max()-x0+10)*sc);put(LX,LY,xray(H,dep,T,mw,int((dep.max()+25)*sc),x0,-10,sc,.10))
# zoom sul tratto con spirale
sp=[q for q,k in zip(pr,kind) if k==2 and q[4]<-3]
zc=float(sys.argv[2]);zh=float(sys.argv[3]);z=(dep>zc)&(dep<zc+zh);g=(rd>zc)&(rd<zc+zh);hx=(rh[g].min()+rh[g].max())/2
ZX,ZY=LX+mw+230,230;zw=W-ZX-70;zs=1450/zh;zx0=hx-zw/zs/2
put(ZX,ZY,xray(H[z],dep[z],T[z],zw,1450,zx0,zc,zs,.045))
# pianta
PX,PY=ZX,1850;ps=min(zw/(H.max()-H.min()+20),(Hh-PY-90)/(Q.max()-Q.min()+20));put(PX,PY,xray(H,Q,T,zw,Hh-PY-70,H.min()-10,Q.min()-10,ps,.06))
I=Image.fromarray(np.clip(im,0,255).astype('uint8'));d=ImageDraw.Draw(I,'RGBA');INK=(228,220,205);DIM=(150,143,133)
def line(pts,col,w): d.line([tuple(p) for p in pts],fill=col,width=w,joint='curve')
sm=lambda a,k:ndimage.uniform_filter1d(a.astype(float),k,mode='nearest')
A=lambda h,v:np.stack([LX+(h-x0)*sc,LY+(v+10)*sc],1);Z=lambda h,v:np.stack([ZX+(h-zx0)*zs,ZY+(v-zc)*zs],1);Pl=lambda h,q:np.stack([PX+(h-H.min()+10)*ps,PY+(q-Q.min()+10)*ps],1)
line(A(sm(rh,9),sm(rd,9))[::3],(255,255,255,235),3);line(Z(sm(rh,5),sm(rd,5))[(rd>zc)&(rd<zc+zh)],(255,255,255,235),4);line(Pl(sm(rh,9),sm(rq,9))[::3],(255,255,255,200),2)
for xy,rad,g in ((A(H[trap],dep[trap]),1,None),(Z(H[trap&z],dep[trap&z]),int(zs*.6)+1,None)):
    for x,y in xy: d.rectangle([x-rad,y-rad,x+rad,y+rad],fill=(255,60,50,200))
ex=np.array(m['exit']);xh=(ex[[0,2]]-c)@vt[0];xq=(ex[[0,2]]-c)@vt[1];sh=(np.array(m['start'])[[0,2]]-c)@vt[0];sq=(np.array(m['start'])[[0,2]]-c)@vt[1]
def dot(p,col,t,dx=18,f=26):
    x,y=p;d.ellipse([x-10,y-10,x+10,y+10],fill=col,outline=(0,0,0));d.text((x+dx,y-16),t,font=font(f,1),fill=col)
dot(A(np.array([sh]),np.array([4.]))[0],(255,214,110),'Bivacco');dot(A(np.array([xh]),np.array([-ex[1]]))[0],(255,90,70),'Botola')
dot(Pl(np.array([sh]),np.array([sq]))[0],(255,214,110),'Bivacco');dot(Pl(np.array([xh]),np.array([xq]))[0],(255,90,70),'Botola')
for q in m['rest'][1:]:
    p=A(np.array([(np.array(q)[[0,2]]-c)@vt[0]]),np.array([-q[1]]))[0];d.ellipse([p[0]-8,p[1]-8,p[0]+8,p[1]+8],outline=(255,214,110),width=4)
for v in range(0,int(dep.max())+1,100):
    y=LY+(v+10)*sc;d.line([LX-28,y,LX-12,y],fill=DIM,width=2);d.text((LX-36,y),f'{v} m',font=font(22),fill=DIM,anchor='rm')
for v in range(int(np.ceil(zc/25)*25),int(zc+zh)+1,25):
    y=ZY+(v-zc)*zs;d.line([ZX-28,y,ZX-12,y],fill=DIM,width=2);d.text((ZX-36,y),f'{v}',font=font(22),fill=DIM,anchor='rm')
a,b=LY+(zc+10)*sc,LY+(zc+zh+10)*sc;g0=LX+(zx0-x0)*sc;g1=g0+zw/zs*sc;d.rectangle([max(LX,g0),a,min(LX+mw,g1),b],outline=(255,255,255,130),width=2)
d.text((60,40),f'Livello 1, seed {s}',font=font(50,1),fill=INK);d.text((62,108),f'Uscita a {int(m["depth"])} m. Sezione di lato, stesse proporzioni in altezza e larghezza. Più chiaro = più spazio sovrapposto.',font=font(25),fill=DIM)
lx=62;ly=160
for col,t in (((86,172,232),'Pozzi e abisso'),((232,170,92),'Gallerie, sale, strettoie'),((150,196,120),'Vie alternative e vicoli ciechi'),((255,255,255),'Percorso con meno salita'),((255,60,50),'Conche: da qui si risale 4 m o più'),((255,214,110),'Ristoro')):
    d.ellipse([lx,ly+4,lx+22,ly+26],fill=None if t=='Ristoro' else col,outline=col,width=4);d.text((lx+32,ly),t,font=font(24),fill=INK);lx+=60+d.textlength(t,font=font(24))
d.text((ZX,ZY-34+0),f'',font=font(28,1),fill=INK);d.text((ZX+6,ZY-32),f'Ingrandimento, da {int(zc)} a {int(zc+zh)} m',font=font(28,1),fill=INK);d.text((PX,PY-46),'Vista dall\'alto',font=font(28,1),fill=INK)
I.save(f'/home/claude/map/mappa-caverna.png');print(I.size,mw,trap.sum(),[ (int(x)) for x in np.unique((dep[trap]/25).astype(int)*25)]);print([(q['type'],int(-q['y0']),int(-q['y1'])) for q in m['sec']])
