"""Mani in prima persona, una serie per ogni corpo giocabile, in assets/corpi/mani.glb. Uso: python strumenti/crea_mani.py
Spazio della vista: -Z avanti, Y su, mano destra (la sinistra si specchia). Nelle prese il manico passa per l'origine, lungo Y.
Mesh: m<corpo>_<posa>, piu' m<corpo>s_<posa> se la sinistra e' diversa. Pose: presa, larga, sotto (arma o scala da sotto), aperta."""
import json, math, struct
from forme import *
OUT = {}
NC = {'SCALAR':1,'VEC3': 3, 'VEC4': 4}
PALE, WINE, CREAM, YEL, MOSS = (.40, .28, .215), (.120, .016, .022), (.30, .255, .185), (.30, .175, .026), (.060, .074, .032)
WHITE, GREY, BLACK = (.50, .50, .48), (.20, .20, .21), (.022, .021, .024)
ONE = (1,) * 3

FWD, UNDER = (.08, -.115, .30), (.14, -.20, .22)
class Arm:
    """Avambraccio dal polso in giu'; s in metri dal polso."""
    def __init__(a, p, d, L): a.p, a.d, a.L = p, norm(d), L; a.u, a.v = frame(a.d)
    def at(a, s): return add(a.p, mul(a.d, s))
    def seg(a, ss, rs, col, surf='Corpo', n=18, j=.0015, **k):
        ss = [min(s, a.L) for s in ss]; loft([ring(a.at(s), a.u, a.v, r, r, n, 0., j) for s, r in zip(ss, rs)], [None]*len(ss), col, surf=surf, **k)
    def rag(a, s, r, col, tear=.05, n=11):
        """Orlo strappato verso la mano."""
        for i in range(n):
            q, w = math.tau*i/n, math.tau*(i+1)/n; P = lambda q, s, r: add(a.at(s), add(mul(a.u, r*math.cos(q)), mul(a.v, r*math.sin(q))))
            tri(P(q, s, r), P(w, s, r), P((q+w)/2, s - R.uniform(.012, tear), r*1.06), None, col, two=True)
    def bands(a, s0, n, r, col=BAND, step=.026):
        for k in range(n):
            start=s0+k*step
            rr=r*(.94+.16*k/max(1,n-1))
            rows=[]
            for shift,th in ((-.003,.94),(.001,1.02),(.004,1.05),(.022,1.01),(.027,.94)):
                row=[]
                for l in range(24):
                    t=math.tau*l/24
                    row.append(add(a.at(start+shift+.004*math.sin(t+.73*k)),mul(add(mul(a.u,math.cos(t)),mul(a.v,math.sin(t))),rr*th)))
                rows.append(row)
            loft(rows,[None]*5,mul(col,.85+.09*(k%2)))
    def cord(a, s, r, n=3, surf='Tinta'):
        for k in range(n):
            c = a.at(s + k*.0095); tube([add(c, add(mul(a.u, r*math.cos(q)), mul(a.v, r*math.sin(q)))) for q in [math.tau*i/10 for i in range(11)]], .0052, None, tuple(x*(1 - .12*(k % 2)) for x in ONE), 5, surf=surf, caps=(False, False), var=.15)

def finger(pts, r, col, nail=True, tip=None, cut=9):
    """cut: da quale tratto in poi si vede la pelle (guanto senza dita)."""
    n = len(pts); rs = [r*1.0, r*1.08, r*.98, r*.70][:n]; cols = [col if i < cut else tip for i in range(n-1)]
    # Tre falangi, rigonfiamento articolare e polpastrello arrotondato.
    path=[pts[0]]; rad=[rs[0]]; tones=[]
    for i in range(n-1):
        a,b=pts[i],pts[i+1]; before=pts[max(0,i-1)]; after=pts[min(n-1,i+2)]
        for t in (.23,.50,.77,1.):
            p=add(mix(a,b,t),mul(add(mul(sub(a,before),1-t),mul(sub(b,after),t)),.28*t*(1-t)))
            path.append(p);rad.append((rs[i]*(1-t)+rs[i+1]*t)*(1-.065*math.sin(math.pi*t)))
            tones.append(cols[i])
    axis=norm(sub(pts[-1],pts[-2]))
    for d,sc in ((.32,.82),(.56,.48),(.64,.13)):
        path.append(add(pts[-1],mul(axis,d*r)));rad.append(rs[-1]*sc);tones.append(cols[-1])
    tube(path,rad,None,tones,8,.00019,var=.07)
    if nail and cut == 9: d = norm(sub(pts[-1], pts[-2])); o = norm(sub(mul(add(pts[-1], pts[-2]), .5), mul(add(pts[0], pts[-2]), .5))); u = norm(cross(d, o)) if abs(dot(d, o)) < .98 else X; w = norm(cross(u, d)); box(add(mix(pts[-2], pts[-1], .80), mul(w, -r*.62)), r*1.1, r*.5, r*1.4, None, (.20, .14, .09), ax=(u, w, cross(u, w)), var=.1)

def fist(c, r, d):
    """Mano chiusa attorno a un manico di raggio r; d = verso dell'avambraccio."""
    f, w = c.get('dita', .0105), c.get('largo', 1.); g = c.get('guanto') or c['pelle']; q = r + f
    for i, (y, l) in enumerate(((.036, .8), (.012, 1.), (-.012, .95), (-.034, .7))):
        y *= w; finger([(q+.010, y, -.004), (q*.80, y*1.02, -(q+.003)), (-q*.72, y, -q*.92), (-(q+.001), y, q*(.10 + .30*l))], f*(1 if i < 3 else .88), g, tip=c['pelle'], cut=1 if c.get('guanto') else 9)
    z = [(-.020, q+.008, .0, .0135, .047), (.012, q+.007, .0, .0185, .046), (.046, q*.75, -.004, .0205, .037), (.076, q*.55, -.009, c['polso']*1.12, c['polso']*1.35)]
    loft([ring((x, y*w, zz), X, Y, a*w, b*w, 18, .2, .001) for zz, x, y, a, b in z], [None]*4, g, var=.18)
    for y in (.036, .012, -.012, -.034): oval((q+.018*w, y*w, -.010), (.007,.009,.011), mix(g, SKIN2, .4) if not c.get('guanto') else mul(g, 1.26), var=.06)      # nocche
    finger([(q*.35, .028*w, .048), (-q*.55, .040*w, q*.80+.012), (-(q+.006), .044*w, .004), (-(q+.002), .042*w, -.026)], f*1.18, g, tip=c['pelle'], cut=2 if c.get('guanto') else 9)
    c['manica'](Arm((q*.5, -.010*w, .070), d, 1.1 if d == UNDER else .36))

def flat(c):
    """Mano aperta che si aggrappa: palmo verso -Y, dita avanti e un poco uncinate."""
    if 'largo' in c:
        return flat_explorer(c)
    f, w = c.get('dita', .0105), c.get('largo', 1.); g = c.get('guanto') or c['pelle']; cut = 1 if c.get('guanto') else 9
    for x, l in ((-.031, .92), (-.010, 1.06), (.011, 1.0), (.031, .80)):
        x *= w; finger([(x, .016, -.040), (x*1.18, .030, -.040 - .040*l), (x*1.26, .017, -.040 - .072*l), (x*1.24, -.010, -.040 - .088*l)], f, g, tip=c['pelle'], cut=cut)
        oval((x, .023, -.040), (.009,.006,.012), mix(g, SKIN2, .4) if not c.get('guanto') else mul(g, 1.26), var=.06)
        if not c.get('guanto'): tube([(x*.98,.022,-.034),(x*.87,.027,-.005),(x*.63,.030,.023),(x*.5,.030,.041)], [.002,.0017,.00145,.0004],None,mix(g,SKIN2,.12),6)      # tendini
    finger([(-.028*w, .010, .022), (-.052*w, .010, -.004), (-.062*w, .002, -.030), (-.058*w, -.010, -.048)], f*1.15, g, tip=c['pelle'], cut=2 if c.get('guanto') else 9)
    loft([ring((0, y, z), X, Y, a*w, b*w, 18, .2, .001) for z, y, a, b in ((-.046, .012, .042, .012), (-.010, .012, .043, .0165), (.034, .013, .036, .019), (.066, .014, c['polso']*1.35, c['polso']*1.1))], [None]*4, g, var=.18)
    c['manica'](Arm((0, .014, .060), (0, 0, 1), .74))

def flat_explorer(c):
    f,w,r = c['dita'],c['largo'],c['polso']
    g=c['pelle']
    glove=bool(c.get('guanto'))
    # Il palmo si chiude a sezione circolare sul polso, con un raccordo sotto il cinturino.
    rows=[(-.049,.011,.029*w,.007*w),(-.040,.012,.040*w,.011*w),
          (-.021,.013,.043*w,.015*w),(.000,.013,.042*w,.017*w),
          (.018,.013,.040*w,.018*w),(.033,.014,.035*w,.019*w),
          (.049,.014,r*1.39,r*1.06),(.065,.014,r*1.18,r*1.02),(.084,.014,r*.99,r*.98)]
    loft([ring((0,y,z),X,Y,a,b,22,.20,.0006) for z,y,a,b in rows],[None]*len(rows),g,var=.07)
    for i,(x,l) in enumerate(((-.030,.95),(-.010,1.04),(.010,.97),(.029,.78))):
        x*=w
        h=f*(1.,1.02,.93,.8)[i]
        finger([(x,.014,-.032),(x*1.19,.023,-.037-.036*l),
                (x*1.31,.014,-.037-.062*l),(x*1.37,-.012,-.037-.080*l)],
                h,g,nail=not glove)
        oval((x,.018,-.033),(h*1.05,h*.74,.015),mul(g,1.04),var=.045)
        if not glove:
            tube([(x,.020,-.032),(x*.82,.026,-.009),(x*.58,.030,.018),(x*.44,.030,.043)],
                 [.0018,.0016,.0012,.0002],None,mul(g,.95),6)
    oval((-.028*w,.009,.010),(.016*w,.017*w,.032*w),g,var=.05)
    finger([(-.028*w,.011,.020),(-.051*w,.008,-.002),(-.064*w,-.003,-.026),(-.066*w,-.022,-.043)],
           f*1.18,g,nail=not glove)
    if glove:
        # Rinforzo in cuoio con cuciture corte sul dorso.
        oval((0,.027,-.001),(.033,.0055,.032),mul(g,1.25),None,20,7)
        def q(t): return (.028*math.sin(t),.0301,-.001+.027*math.cos(t))
        for i in range(24):
            t=i*math.tau/24
            tube([q(t),q(t+.14)],.00058,None,(.23,.155,.065),4)
    c['manica'](Arm((0,.014,.060),(0,0,1),.74))

def bare(skin, r0, r1):
    def f(a): a.seg([-.012, .03, .10, .20, a.L], [r0, r0*1.02, r0+(r1-r0)*.55, r1, r1*1.02], skin, j=.0012)
    return f
def dress(*fs):
    def f(a):
        for g in fs: g(a)
    return f
def cuff(s, r, col, tear=0., surf='Corpo', flare=1.0, j=.003):
    def f(a):
        a.seg([s, s+.012, s+.08, a.L], [r*flare, r*1.04, r*1.02, r*1.12], col, surf=surf, j=j, var=.3)
        if tear: a.rag(s+.004, r*flare, col, tear)
    return f
def strap(s, w, r, col, surf='Corpo'): return lambda a: a.seg([s, s+.003, s+w-.003, s+w], [r*.96, r, r, r*.96], col, surf=surf)

GOB, TRO = (.190, .200, .105), (.171, .153, .143)
CUOIO = (.049, .028, .018)
def cinturino(s, r, w=.022):
    # Cinturino di cuoio con ribattini e filo lungo i due bordi.
    def f(a):
        strap(s, w, r, CUOIO)(a)
        def p(t, y):
            return add(a.at(y),add(mul(a.u,r*math.cos(t)),mul(a.v,r*math.sin(t))))
        for i in range(18):
            q=math.tau*i/18
            for y in (s+.004, s+w-.004):
                tube([p(q,y),p(q+.21,y)],.00062,None,(.245,.164,.079),4)
            if i % 6 == 0:
                oval(p(q,s+w*.5),(.0024,.0024,.0024),(.274,.184,.078),None,8,4)
    return f
WHO = [
    # nell'ordine di Body.NAMES. Umano: dita lunghe e nodose, avambraccio bendato, mantella nera
    dict(pelle=SKIN, polso=.0165, dita=.0090, manica=dress(bare(SKIN, .0165, .027), lambda a: a.bands(.030, 5, .0225), lambda a: a.cord(.172, .029, 3), cuff(.215, .038, (.034, .037, .045), .06, flare=1.15))),
    # Dita scoperte e polsi fasciati del Goblin.
    dict(pelle=GOB, polso=.016, dita=.0088, largo=.96,
        manica=dress(bare(GOB,.016,.026), cinturino(.020,.021),
            lambda a:a.bands(.046,4,.024), strap(.148,.013,.028,LEATH),
            cuff(.161,.036,(.046,.050,.029),.016,flare=1.09,j=.003))),
    # Bracciale robusto, pelle cenere e mantella ocra del Troll.
    dict(pelle=TRO, polso=.0245, dita=.0121, largo=1.18,
        manica=dress(bare(TRO,.0245,.040), cinturino(.027,.031,.040),
            strap(.071,.011,.032,LEATH), strap(.192,.018,.042,LEATH),
            cuff(.213,.055,(.218,.133,.029),.047,flare=1.11,j=.004))),
    # Guanti chiusi e maniche cerate dell'Uomo Talpa. Niente unghie sopra la pelle.
    dict(pelle=CUOIO, guanto=CUOIO, polso=.0195, dita=.0105, largo=1.04,
        manica=dress(bare(CUOIO,.0195,.031), cinturino(.006,.024,.024),
            lambda a:a.bands(.033,5,.029,BAND,.027), strap(.167,.021,.034,LEATH),
            lambda a:a.cord(.191,.034,2), cuff(.211,.043,(.129,.042,.026),.019,flare=1.10))),
]
def store(name):
    OUT[name] = {k: list(v) for k, v in T.items() if v}
    for v in T.values(): v.clear()
for i, c in enumerate(WHO):
    R.seed(106 + i); k = 'm%d_' % i
    fist(c, .019, FWD); store(k + 'presa'); fist(c, .046, FWD); store(k + 'larga'); fist(c, .028, UNDER); store(k + 'sotto'); flat(c); store(k + 'aperta')

out = bytearray(); views, acc, nodes, meshes = [], [], [], []
def put(rows, comp, typ, extra=None):
    while len(out) % 4: out.append(0)
    b = b''.join(struct.pack('<%d%s' % (NC[typ], {5121: 'B', 5125:'I', 5126: 'f'}[comp]), *r) for r in rows); views.append({'buffer': 0, 'byteOffset': len(out), 'byteLength': len(b)}); out.extend(b)
    acc.append({'bufferView': len(views)-1, 'componentType': comp, 'count': len(rows), 'type': typ, **(extra or {})}); return len(acc)-1
for name, t in OUT.items():
    pr = []
    for s, v in t.items():
        data,ids=indexed(v); P=[p[0] for p in data]
        pr.append({'indices':put(ids,5125,'SCALAR'),'material': 0 if s == 'Corpo' else 1, 'attributes': {'POSITION': put(P, 5126, 'VEC3', {'min': [min(p[k] for p in P) for k in range(3)], 'max': [max(p[k] for p in P) for k in range(3)]}),
            'NORMAL': put([f[1] for f in data], 5126, 'VEC3'), 'COLOR_0': put([f[2] for f in data], 5121, 'VEC4', {'normalized': True})}})
    meshes.append({'name': name, 'primitives': pr}); nodes.append({'name': name, 'mesh': len(meshes)-1})
while len(out) % 4: out.append(0)
j = json.dumps({'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': list(range(len(nodes)))}], 'nodes': nodes, 'meshes': meshes, 'materials': [{'name': 'Corpo'}, {'name': 'Tinta'}], 'accessors': acc, 'bufferViews': views, 'buffers': [{'byteLength': len(out)}]}, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
with open('assets/corpi/mani.glb', 'wb') as f: f.write(struct.pack('<III', 0x46546C67, 2, 28+len(j)+len(out)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(out), 0x004E4942) + out)
print(len(OUT), 'mesh', {k: sum(map(len, v.values())) for k, v in OUT.items() if 'presa' in k or 's_' in k}, (28+len(j)+len(out))//1024, 'KB')
