import json,subprocess,sys,numpy as np
def climbs(r):
    y=r[:,1];out=[];i=0;n=len(y)
    while i<n-1:
        if y[i+1]>y[i]:
            a=i;top=i+1;j=i+1
            while j<n and y[j]>y[top]-2 and y[j]>=y[a]:
                if y[j]>y[top]:top=j
                j+=1
            if y[top]-y[a]>=2:out.append((a,top,int(y[top]-y[a])))
            i=max(top,i+1)
        else:i+=1
    return out
def run(s):
    m=json.load(open(f'/home/claude/map/{s}.json'))
    p=subprocess.run(['/home/claude/map/r',f'/home/claude/map/{s}.bin']+[str(v) for v in m['start']+m['exit']]+[f'/home/claude/map/{s}.need'],capture_output=True,text=True)
    r=np.array([l.split() for l in p.stdout.split('\n') if l],int)[::-1]
    return m,r,p.stderr.strip()
if __name__=='__main__':
    for s in sys.argv[1:]:
        m,r,e=run(s)
        print(s,'prof',int(m['depth']),e,'| risalite >=2m (quota,altezza):',[(int(-r[a][1]),h) for a,b,h in climbs(r)] if len(r) else '')
