import numpy as np, wave
from PIL import Image, ImageDraw
import os
R=np.random.default_rng(7); O=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','assets','')
# ---- texture roccia tileable
N=1024
fx=np.fft.fftfreq(N)[:,None]*N; fy=np.fft.fftfreq(N)[None,:]*N; f=np.sqrt(fx**2+fy**2); f[0,0]=1
def fr(b,lo=1,hi=400):
    s=np.fft.fft2(R.standard_normal((N,N)))*f**(-b)*((f>=lo)&(f<=hi)); a=np.real(np.fft.ifft2(s)); return a/a.std()
strat=np.real(np.fft.ifft2(np.fft.fft2(R.standard_normal((N,N)))*np.exp(-((fx/40)**2+(fy/5)**2)))); strat/=strat.std()
cr=1-np.abs(fr(1.9,3,130))/0.35; cr=np.clip(cr,0,1)**2
h=fr(1.5,2)*.5+strat*.35-cr*.9+fr(1.3,20,170)*.10
h=(h-h.min())/(h.max()-h.min()); lo,hi=np.percentile(h,[1,99]); h=np.clip((h-lo)/(hi-lo),0,1)

gx=(np.roll(h,-1,1)-np.roll(h,1,1))*5; gy=(np.roll(h,-1,0)-np.roll(h,1,0))*5
n=np.dstack([-gx,gy,np.ones_like(h)]); n/=np.linalg.norm(n,axis=2,keepdims=True)

im=Image.new('RGB',(256,256),(10,9,10)); d=ImageDraw.Draw(im)
d.polygon([(128,20),(150,120),(136,236),(120,236),(106,120)],fill=(196,34,26)); d.line([(60,70),(196,100)],fill=(222,206,178),width=12); d.line([(66,110),(190,72)],fill=(222,206,178),width=8)
im.save(O+'icon.png')
# ---- suoni
SR=32000
def t(s): return np.arange(int(s*SR))/SR
def noise(s): return R.standard_normal(int(s*SR))
def bp(x,lo,hi,soft=.3):
    F=np.fft.rfft(x); q=np.fft.rfftfreq(len(x),1/SR)+1e-6
    return np.fft.irfft(F/(1+(lo/q)**(2/soft))**.5/(1+(q/hi)**(2/soft))**.5,len(x))
ir=noise(3.2)*np.exp(-t(3.2)*2.1); ir=bp(ir,90,2600); ir/=np.sqrt((ir**2).sum())
def rev(x,w=.35,tail=2.5):
    x=np.concatenate([x,np.zeros(int(tail*SR))]); L=len(x)+len(ir)
    y=np.fft.irfft(np.fft.rfft(x,L)*np.fft.rfft(ir,L),L)[:len(x)]; return x+y*w
def save(n,x,g=.8,loop=False):
    if loop:
        k=int(.6*SR); a=np.linspace(0,1,k); x=x.copy(); e=x[-k:]*(1-a)**.5+x[:k]*a**.5; x=np.concatenate([e,x[k:-k]])
    else:
        k=min(200,len(x)//4); x[:k]*=np.linspace(0,1,k); x[-k:]*=np.linspace(1,0,k)
    x=x/np.abs(x).max()*g
    w=wave.open(O+'sfx/'+n+'.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32767).astype('<i2').tobytes()); w.close()
def env(s,a,d): x=t(s); return np.minimum(x/a,1)*np.exp(-x/d)
# ambiente
T=24; x=t(T); dr=sum(np.sin(2*np.pi*f0*x+3*np.sin(2*np.pi*x*k/T)+p)*(.6+.4*np.sin(2*np.pi*x*m/T+p)) for f0,k,m,p in [(36.5,1,1,0),(38.7,2,3,1),(54.8,1,2,2),(73.4,3,1,4),(77.8,1,5,3)])
save('amb_low',dr*.4+bp(noise(T),20,140)*3*(.6+.4*np.sin(2*np.pi*x/T*2)),.6,True)
save('amb_wind',bp(noise(20),180,520)*(.55+.45*np.sin(2*np.pi*t(20)/10))+bp(noise(20),600,900,.1)*.4*(.5+.5*np.sin(2*np.pi*t(20)/6.66)),.5,True)
save('fog',bp(noise(8),300,2200)*(.8+.2*np.sin(2*np.pi*t(8)*.5)),.5,True)
save('slide',bp(noise(3),900,3800)*(.7+.3*np.sin(2*np.pi*t(3)*22)),.4,True)
save('fall_wind',bp(noise(5),250,1400),.7,True)
save('torch',bp(noise(6),80,600)*.5+bp((R.random(6*SR)>.9994)*R.standard_normal(6*SR)*18,500,5000),.4,True)
hb=np.zeros(int(1.1*SR))
for o,a in ((.05,1),(.33,.7)):
    k=int(o*SR); s=np.sin(2*np.pi*(52*t(.22)-25*t(.22)**2))*env(.22,.008,.06)*a; hb[k:k+len(s)]+=s
save('heart',hb,.9)
br=np.concatenate([bp(noise(.7),500,2200)*np.sin(np.pi*t(.7)/.7)**1.5*.8,np.zeros(int(.12*SR)),bp(noise(.9),300,1500)*np.sin(np.pi*t(.9)/.9)**1.3,np.zeros(int(.25*SR))]); save('breath',br,.5)
wh=np.zeros(9*SR)
for i in range(26):
    L=R.uniform(.12,.4); k=int(R.uniform(0,8.4)*SR); c=R.uniform(900,2800); s=bp(noise(L),c*.8,c*1.5,.15)*np.sin(np.pi*t(L)/L)*R.uniform(.4,1); wh[k:k+len(s)]+=s[:len(wh)-k]
save('whisper',rev(wh,.5),.6)
for i in range(3): save(f'step{i}',bp(noise(.16),90,1300+i*500)*env(.16,.004,.03)+bp(noise(.16),2000,5000)*env(.16,.01,.02)*.25,.5)
for i in range(3):
    s=.5; m=sum(np.sin(2*np.pi*f0*(1+i*.035)*t(s))*np.exp(-t(s)*d)*a for f0,d,a in ((1730,16,1),(2890,22,.7),(4410,30,.45),(5870,40,.3))); save(f'hammer{i}',rev(m+bp(noise(s),200,3000)*env(s,.001,.02)*1.4,.3,2),.8)
s=1.2; save('piton_ok',rev(sum(np.sin(2*np.pi*f0*t(s))*np.exp(-t(s)*5)*a for f0,a in ((880,1),(1320,.6),(2210,.3))),.3,1.5),.5)
save('piton_bad',rev(bp(noise(.4),100,900)*env(.4,.002,.09)+np.sin(2*np.pi*310*t(.4))*np.exp(-t(.4)*18)*.6,.3,1),.7)
save('snap',rev(bp(noise(.3),500,6000)*env(.3,.0005,.02)+np.sin(2*np.pi*140*t(.3))*env(.3,.001,.05),.6,2.5),.95)
save('rope',bp(noise(.5),500,2600)*np.sin(np.pi*t(.5)/.5)*(.6+.4*np.sin(2*np.pi*t(.5)*17)),.5)
save('clip',(np.sin(2*np.pi*3100*t(.12))+np.sin(2*np.pi*4700*t(.12))*.6)*env(.12,.001,.015)+bp(noise(.12),1500,6000)*env(.12,.001,.01)*.6,.5)
save('grab',bp(noise(.22),200,2200)*env(.22,.004,.05),.6)
rk=np.zeros(int(1.6*SR))
for i in range(22):
    k=int(R.exponential(.35)*SR); L=R.uniform(.04,.14); s=bp(noise(L),R.uniform(150,500),R.uniform(900,2600))*env(L,.001,L/4)*R.uniform(.3,1)
    if k+len(s)<len(rk): rk[k:k+len(s)]+=s
save('rocks',rev(rk,.45,2.5),.8)
save('hurt',bp(noise(.35),60,700)*env(.35,.003,.07)+np.sin(2*np.pi*(95*t(.35)-60*t(.35)**2))*env(.35,.004,.09)*1.3,.95)
save('splat',bp(noise(.35),200,1800)*env(.35,.003,.06)*(1+.6*np.sin(2*np.pi*t(.35)*38)),.6)
save('throw',bp(noise(.25),400,1400)*np.sin(np.pi*t(.25)/.25)**2,.3)
save('ladder',rev(sum(np.sin(2*np.pi*f0*t(.5))*np.exp(-t(.5)*12)*a for f0,a in ((420,1),(673,.8),(1120,.5)))+bp(noise(.5),400,3000)*env(.5,.002,.03),.25,1),.6)
s=2.6; ph=np.cumsum(140*np.exp(t(s)*.95))/SR*2*np.pi; save('teleport',rev((np.sin(ph)+np.sin(ph*1.503)*.6+bp(noise(s),800,5000)*.4)*(t(s)/s)**1.4,.6,2.5),.8)
save('pickup',bp(noise(.2),300,2500)*env(.2,.01,.04)+np.sin(2*np.pi*620*t(.2))*env(.2,.004,.04)*.3,.45)
for i in range(3): 
    d=np.sin(2*np.pi*(1150+i*330)*t(.12)*(1+t(.12)*1.6))*env(.12,.002,.018); save(f'drip{i}',rev(d,.9,3),.5)
# presenze
s=3.2; x=t(s); p0=(330+150*np.sin(np.pi*x/s)+18*np.sin(2*np.pi*x*6.5)+bp(noise(s),1,14)*60); ph=np.cumsum(p0)/SR*2*np.pi
sc=np.tanh(sum(np.sin(ph*k)/k for k in range(1,9))*2.5)*np.sin(np.pi*x/s)**.7*(.7+.5*bp(noise(s),20,90)); save('scream',bp(rev(bp(sc,300,1900),1.6,4),90,1500),.7)
s=4; x=t(s); gr=np.tanh(sum(np.sin(2*np.pi*k*np.cumsum(41+6*np.sin(2*np.pi*x*.4)+bp(noise(s),2,20)*8)/SR) for k in range(1,14))*.8)*np.sin(np.pi*x/s)*(.6+.4*np.sign(np.sin(2*np.pi*x*19))); save('growl',rev(bp(gr,60,700),.7,3),.8)
sk=np.zeros(int(1.4*SR))
for i in range(30):
    k=int((i/30)**.8*1.2*SR+R.uniform(0,600)); s_=bp(noise(.03),900,5000)*env(.03,.001,.006)*R.uniform(.4,1)*(1-i/38); sk[k:k+len(s_)]+=s_[:len(sk)-k]
save('scurry',rev(sk,.4,2),.7)
s=5; x=t(s); save('sting',rev(sum(np.sin(2*np.pi*f0*x*(1-.012*x))*a for f0,a in ((61,1),(64.6,.9),(183,.3),(194,.3),(518,.1),(549,.1)))*np.minimum(x/1.6,1)*np.exp(-np.maximum(x-1.8,0)*1.5),.6,3),.8)
s=1.6; save('hatch',rev(bp(noise(s),40,600)*env(s,.01,.25)*2+sum(np.sin(2*np.pi*f0*t(s))*np.exp(-t(s)*4)*a for f0,a in ((93,1),(141,.7),(236,.4))),.5,3),.8)
# ---- texture unica: RG = normale, B = altezza
Image.fromarray((np.dstack([n[...,0]*.5+.5,n[...,1]*.5+.5,h])*255).astype('uint8')).save(O+'tex/rock.png')
# acqua e armi: vedi genera_suoni.py
