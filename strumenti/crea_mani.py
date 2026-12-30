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

NAIL = None      # [colore, lunghezza] degli artigli di chi li ha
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
    if NAIL: d = norm(sub(pts[-1], pts[-2])); tube([add(pts[-1], mul(d, -r*.5)), add(pts[-1], mul(d, NAIL[1]*.5)), add(add(pts[-1], mul(d, NAIL[1])), (0, -NAIL[1]*.18, 0))], [r*.62, r*.46, .0008], None, NAIL[0], 5)
    elif nail: d = norm(sub(pts[-1], pts[-2])); o = norm(sub(mul(add(pts[-1], pts[-2]), .5), mul(add(pts[0], pts[-2]), .5))); u = norm(cross(d, o)) if abs(dot(d, o)) < .98 else X; w = norm(cross(u, d)); box(add(mix(pts[-2], pts[-1], .80), mul(w, -r*.62)), r*1.1, r*.5, r*1.4, None, (.20, .14, .09), ax=(u, w, cross(u, w)), var=.1)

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
    f, w = c.get('dita', .0105), c.get('largo', 1.); g = c.get('guanto') or c['pelle']; cut = 1 if c.get('guanto') else 9
    for x, l in ((-.031, .92), (-.010, 1.06), (.011, 1.0), (.031, .80)):
        x *= w; finger([(x, .016, -.040), (x*1.18, .030, -.040 - .040*l), (x*1.26, .017, -.040 - .072*l), (x*1.24, -.010, -.040 - .088*l)], f, g, tip=c['pelle'], cut=cut)
        oval((x, .023, -.040), (.009,.006,.012), mix(g, SKIN2, .4) if not c.get('guanto') else mul(g, 1.26), var=.06)
        if not c.get('guanto'): tube([(x*.98,.022,-.034),(x*.87,.027,-.005),(x*.63,.030,.023),(x*.5,.030,.041)], [.002,.0017,.00145,.0004],None,mix(g,SKIN2,.12),6)      # tendini
    finger([(-.028*w, .010, .022), (-.052*w, .010, -.004), (-.062*w, .002, -.030), (-.058*w, -.010, -.048)], f*1.15, g, tip=c['pelle'], cut=2 if c.get('guanto') else 9)
    loft([ring((0, y, z), X, Y, a*w, b*w, 18, .2, .001) for z, y, a, b in ((-.046, .012, .042, .012), (-.010, .012, .043, .0165), (.034, .013, .036, .019), (.066, .014, c['polso']*1.35, c['polso']*1.1))], [None]*4, g, var=.18)
    c['manica'](Arm((0, .014, .060), (0, 0, 1), .74))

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

GOB, TRO, FURC, FUR2, BONE = (.190, .200, .105), (.270, .130, .090), (.060, .056, .058), (.032, .030, .033), (.10, .085, .050)
def fur(s0, s1, r, n=26):      # ciuffi verso la mano
    def f(a):
        for i in range(n):
            q, s = R.uniform(0, math.tau), R.uniform(s0, s1); o = add(mul(a.u, math.cos(q)), mul(a.v, math.sin(q)))
            tube([add(a.at(s), mul(o, r*.94)), add(a.at(s - R.uniform(.030, .055)), mul(o, r*1.16))], [.011, .001], None, R.choice((FURC, FUR2, (.085, .080, .080))), 4)
    return f
WHO = [
    # nell'ordine di Body.NAMES. Umano: dita lunghe e nodose, avambraccio bendato, mantella nera
    dict(pelle=SKIN, polso=.0165, dita=.0090, manica=dress(bare(SKIN, .0165, .027), lambda a: a.bands(.030, 5, .0225), lambda a: a.cord(.172, .029, 3), cuff(.215, .038, (.034, .037, .045), .06, flare=1.15))),
    # goblin: verde e secco, unghie aguzze, manica corta a brandelli
    dict(pelle=GOB, polso=.0150, dita=.0084, largo=.94, unghie=(BONE, .020), manica=dress(bare(GOB, .0150, .024), strap(.030, .014, .0195, LEATH), strap(.050, .014, .0205, LEATH), lambda a: a.cord(.120, .0245, 2), cuff(.235, .044, (.070, .078, .034), .070, flare=1.30, j=.006))),
    # troll: mano larga e rossastra, mantella gialla
    dict(pelle=TRO, polso=.0290, dita=.0138, largo=1.32, unghie=((.09, .065, .045), .014), manica=dress(bare(TRO, .0290, .041), strap(.040, .026, .0365, RUST), lambda a: a.cord(.110, .0415, 3), cuff(.200, .062, (.27, .165, .030), .085, flare=1.28, j=.008))),
    # uomo talpa: pelliccia, artigli lunghi, bende, tunica
    dict(pelle=(.115, .072, .056), polso=.0320, dita=.0142, largo=1.30, unghie=((.045, .038, .032), .046), manica=dress(bare(FURC, .0330, .044), fur(-.010, .085, .037), lambda a: a.bands(.085, 5, .0445, BAND, .027), strap(.224, .014, .0500, ONE, 'Tinta'), cuff(.236, .058, (.105, .036, .030), .050, flare=1.18, j=.006))),
]
def store(name):
    OUT[name] = {k: list(v) for k, v in T.items() if v}
    for v in T.values(): v.clear()
for i, c in enumerate(WHO):
    R.seed(106 + i); k = 'm%d_' % i; NAIL = c.get('unghie')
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
