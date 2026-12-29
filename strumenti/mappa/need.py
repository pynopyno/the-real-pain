import numpy as np,sys
from an2 import run,climbs
from scipy import ndimage
def cells(s):
    b=open(f'/home/claude/map/{s}.bin','rb');n=np.fromfile(b,'<u4',1)[0];k=np.fromfile(b,'<u4',3*n).reshape(n,3).astype(int)-100000
    V=np.fromfile(b,np.uint8,n*4096);R=np.fromfile(f'/home/claude/map/{s}.need','<u2')
    i=np.nonzero(V<125)[0];c=i>>12
    P=np.stack([k[c,0]*16+(i&15),k[c,1]*16+((i>>4)&15),k[c,2]*16+((i>>8)&15)],1)
    # pavimento: sotto non e' aria
    key=lambda p:(p[:,1]+5000)*40000000+(p[:,0]+3000)*6000+(p[:,2]+3000)
    a=np.sort(key(P));q=key(P-[0,1,0]);j=np.searchsorted(a,q);fl=~(a[np.minimum(j,len(a)-1)]==q)
    return P,R[i],fl
if __name__=='__main__':
    for s in sys.argv[1:]:
        m,r,e=run(s);P,R,fl=cells(s);ok=R<65535
        print(s,e,'| pavimento da cui serve risalire: >=3m %.1f%%  >=8m %.1f%%  isolato %.1f%%'%tuple(100*x[fl].mean() for x in ((R>=3)&ok,(R>=8)&ok,~ok)),'max',R[fl&ok].max())
        # gruppi
        S=P[fl&ok&(R>=5)];V=R[fl&ok&(R>=5)]
        g=np.round(S/12).astype(int);u,inv=np.unique(g,axis=0,return_inverse=True)
        from scipy.cluster.hierarchy import fcluster,linkage
        if len(u)>1:
            l=fcluster(linkage(u,'single'),1.8,'distance')[inv.ravel()]
            out=[(int(-S[l==i][:,1].mean()),int(V[l==i].max()),int((l==i).sum())) for i in np.unique(l) if (l==i).sum()>25]
            print('   zone (quota,risalita max,m2):',sorted(out))
