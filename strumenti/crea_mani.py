"""Mani in prima persona, una serie per ogni corpo giocabile, in assets/corpi/mani.glb. Uso: python strumenti/crea_mani.py
Spazio della vista: -Z avanti, Y su, mano destra (la sinistra si specchia). Nelle prese il manico passa per l'origine, lungo Y.
Mesh: m<corpo>_<posa>, piu' m<corpo>s_<posa> se la sinistra e' diversa. Pose: presa, larga, sotto (arma o scala da sotto), aperta."""
import json, math, struct
from forme import *
OUT = {}
NC = {'VEC3': 3, 'VEC4': 4}
PALE, WINE, CREAM, YEL, MOSS = (.40, .28, .215), (.120, .016, .022), (.30, .255, .185), (.30, .175, .026), (.060, .074, .032)
WHITE, GREY, BLACK = (.50, .50, .48), (.20, .20, .21), (.022, .021, .024)
ONE = (1,) * 3

FWD, UNDER = (.08, -.115, .30), (.14, -.20, .22)
class Arm:
    """Avambraccio dal polso in giu'; s in metri dal polso."""
    def __init__(a, p, d, L): a.p, a.d, a.L = p, norm(d), L; a.u, a.v = frame(a.d)
    def at(a, s): return add(a.p, mul(a.d, s))
    def seg(a, ss, rs, col, surf='Corpo', n=8, j=.0015, **k):
        ss = [min(s, a.L) for s in ss]; loft([ring(a.at(s), a.u, a.v, r, r, n, 0., j) for s, r in zip(ss, rs)], [None]*len(ss), col, surf=surf, **k)
    def rag(a, s, r, col, tear=.05, n=11):
        """Orlo strappato verso la mano."""
        for i in range(n):
            q, w = math.tau*i/n, math.tau*(i+1)/n; P = lambda q, s, r: add(a.at(s), add(mul(a.u, r*math.cos(q)), mul(a.v, r*math.sin(q))))
            tri(P(q, s, r), P(w, s, r), P((q+w)/2, s - R.uniform(.012, tear), r*1.06), None, col, two=True)
    def bands(a, s0, n, r, col=BAND, step=.026):
        for k in range(n): s = s0 + k*step; a.seg([s, s+.010, s+.025], [r, r+.0035, r-.001], col, j=.0012)
    def cord(a, s, r, n=3, surf='Tinta'):
        for k in range(n):
            c = a.at(s + k*.0095); tube([add(c, add(mul(a.u, r*math.cos(q)), mul(a.v, r*math.sin(q)))) for q in [math.tau*i/10 for i in range(11)]], .0052, None, tuple(x*(1 - .12*(k % 2)) for x in ONE), 5, surf=surf, caps=(False, False), var=.15)

def finger(pts, r, col, nail=True, tip=None, cut=9):
    """cut: da quale tratto in poi si vede la pelle (guanto senza dita)."""
    n = len(pts); rs = [r*1.0, r*1.08, r*.98, r*.70][:n]; cols = [col if i < cut else tip for i in range(n-1)]
    tube(pts, rs, None, cols, 6, .0006, var=.16)
    if nail: d = norm(sub(pts[-1], pts[-2])); o = norm(sub(mul(add(pts[-1], pts[-2]), .5), mul(add(pts[0], pts[-2]), .5))); u = norm(cross(d, o)) if abs(dot(d, o)) < .98 else X; w = norm(cross(u, d)); box(add(mix(pts[-2], pts[-1], .80), mul(w, -r*.62)), r*1.1, r*.5, r*1.4, None, (.20, .14, .09), ax=(u, w, cross(u, w)), var=.1)

def fist(c, r, d):
    """Mano chiusa attorno a un manico di raggio r; d = verso dell'avambraccio."""
    f, w = c.get('dita', .0105), c.get('largo', 1.); g = c.get('guanto') or c['pelle']; q = r + f
    for i, (y, l) in enumerate(((.036, .8), (.012, 1.), (-.012, .95), (-.034, .7))):
        y *= w; finger([(q+.010, y, -.004), (q*.80, y*1.02, -(q+.003)), (-q*.72, y, -q*.92), (-(q+.001), y, q*(.10 + .30*l))], f*(1 if i < 3 else .88), g, tip=c['pelle'], cut=1 if c.get('guanto') else 9)
    z = [(-.020, q+.008, .0, .0135, .047), (.012, q+.007, .0, .0185, .046), (.046, q*.75, -.004, .0205, .037), (.076, q*.55, -.009, c['polso']*1.12, c['polso']*1.35)]
    loft([ring((x, y*w, zz), X, Y, a*w, b*w, 9, .2, .001) for zz, x, y, a, b in z], [None]*4, g, var=.18)
    for y in (.036, .012, -.012, -.034): box((q+.021*w, y*w, -.010), .008, .013, .016, None, mix(g, SKIN2, .4) if not c.get('guanto') else mul(g, 1.5), j=.001)      # nocche
    finger([(q*.35, .028*w, .048), (-q*.55, .040*w, q*.80+.012), (-(q+.006), .044*w, .004), (-(q+.002), .042*w, -.026)], f*1.18, g, tip=c['pelle'], cut=2 if c.get('guanto') else 9)
    c['manica'](Arm((q*.5, -.010*w, .070), d, 1.1 if d == UNDER else .36))

def flat(c):
    """Mano aperta che si aggrappa: palmo verso -Y, dita avanti e un poco uncinate."""
    f, w = c.get('dita', .0105), c.get('largo', 1.); g = c.get('guanto') or c['pelle']; cut = 1 if c.get('guanto') else 9
    for x, l in ((-.031, .92), (-.010, 1.06), (.011, 1.0), (.031, .80)):
        x *= w; finger([(x, .016, -.040), (x*1.18, .030, -.040 - .040*l), (x*1.26, .017, -.040 - .072*l), (x*1.24, -.010, -.040 - .088*l)], f, g, tip=c['pelle'], cut=cut)
        box((x, .026, -.040), .013, .008, .015, None, mix(g, SKIN2, .4) if not c.get('guanto') else mul(g, 1.5), j=.001)
        if not c.get('guanto'): tube([(x*.98, .0275, -.034), (x*.5, .029, .035)], .0026, None, mix(g, SKIN2, .3), 4)      # tendini
    finger([(-.028*w, .010, .022), (-.052*w, .010, -.004), (-.062*w, .002, -.030), (-.058*w, -.010, -.048)], f*1.15, g, tip=c['pelle'], cut=2 if c.get('guanto') else 9)
    loft([ring((0, y, z), X, Y, a*w, b*w, 9, .2, .001) for z, y, a, b in ((-.046, .012, .042, .012), (-.010, .012, .043, .0165), (.034, .013, .036, .019), (.066, .014, c['polso']*1.35, c['polso']*1.1))], [None]*4, g, var=.18)
    c['manica'](Arm((0, .014, .060), (0, 0, 1), .74))

def iron(a):      # avambraccio di Verricello
    a.seg([.0, .006, .030, .036], [.044, .048, .048, .044], STEEL, n=9); a.seg([.030, .034, .085, .090], [.034, .037, .037, .034], (.16, .15, .14), n=9)
    a.seg([.088, .094, .116, .122], [.048, .052, .052, .048], RUST, n=9); a.seg([.12, .124, a.L], [.040, .044, .052], STEEL, n=9, var=.3)
    a.cord(.150, .053, 5); a.seg([.250, .255, .275, .280], [.056, .061, .061, .056], RUST, n=9)
    for k in range(6): q = math.tau*k/6; p = add(a.at(.105), add(mul(a.u, .052*math.cos(q)), mul(a.v, .052*math.sin(q)))); box(p, .010, .010, .010, None, STEEL, ax=(a.u, a.v, a.d))
def claw(r, d, open_):
    if open_:
        for x, k in ((-.040, 1), (0, -1), (.040, 1)): tube([(x*.6, .014, -.004), (x*1.35, .044, -.050), (x*1.3, .034, -.100), (x*.8, -.018, -.128)], [.014, .0155, .0115, .003], None, STEEL, 5, .001, var=.25); cyl((x*1.33-.012, .042, -.046), (x*1.33+.012, .042, -.046), .0115, None, RUST, 7)
        cyl((0, .012, -.012), (0, .012, .055), .036, None, RUST, 9); iron(Arm((0, .012, .050), (0, 0, 1), .74))
    else:
        q = r + .013
        for y in (.030, -.030): tube([(q*.9, y, .040), (q*1.55, y, .0), (q*.75, y, -q*1.35), (-q*.55, y, -q*1.05)], [.013, .0145, .0115, .003], None, STEEL, 5, .001, var=.25); cyl((q*1.5, y-.012, .0), (q*1.5, y+.012, .0), .0110, None, RUST, 7)
        tube([(-q*.1, 0, .046), (-q*1.45, 0, .020), (-q*1.25, 0, -q*.7), (-q*.1, 0, -q*1.35)], [.013, .0145, .0115, .003], None, STEEL, 5, .001, var=.25); cyl((-q*1.42, -.012, .018), (-q*1.42, .012, .018), .0110, None, RUST, 7)
        cyl((q*.4, 0, .036), (q*.4, -.004, .082), .036, None, RUST, 9); iron(Arm((q*.4, -.004, .074), d, 1.1))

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

WHO = [
    # i Reietti: dita lunghe e nodose, maniche a brandelli
    dict(pelle=SKIN, polso=.0165, dita=.0090, manica=dress(bare(SKIN, .0165, .027), lambda a: a.bands(.030, 5, .0225), lambda a: a.cord(.172, .029, 3), cuff(.215, .038, (.034, .037, .045), .06, flare=1.15))),
    dict(pelle=PALE, polso=.030, dita=.0140, largo=1.32, manica=dress(bare(PALE, .030, .040), cuff(.030, .050, WINE, .022, flare=.92, j=.005), strap(.048, .024, .0545, LEATH), lambda a: a.cord(.125, .055, 4))),
    dict(pelle=PALE, polso=.0155, dita=.0086, manica=dress(bare(PALE, .0155, .025), strap(.022, .012, .0195, LEATH), lambda a: a.bands(.055, 3, .021, CREAM), cuff(.165, .039, CREAM, .085, flare=1.30, j=.006), strap(.225, .050, .0440, ONE, 'Tinta'))),
    dict(pelle=PALE, polso=.0175, dita=.0090, largo=.92, manica=dress(bare(PALE, .0175, .028), lambda a: a.bands(.015, 3, .0225), lambda a: a.cord(.105, .0265, 2), cuff(.150, .040, MOSS, .055, flare=1.18, j=.005))),
    dict(pelle=SKIN, polso=.0180, dita=.0096, guanto=(.085, .045, .022), manica=dress(bare(SKIN, .0180, .029), strap(-.004, .036, .0235, (.085, .045, .022)), cuff(.115, .046, YEL, .075, flare=1.28, j=.007), strap(.165, .024, .0510, ONE, 'Tinta'))),
]
def store(name):
    OUT[name] = {k: list(v) for k, v in T.items() if v}
    for v in T.values(): v.clear()
for i, c in enumerate(WHO):
    R.seed(106 + i); k = 'm%d_' % i
    fist(c, .019, FWD); store(k + 'presa'); fist(c, .046, FWD); store(k + 'larga'); fist(c, .028, UNDER); store(k + 'sotto'); flat(c); store(k + 'aperta')
R.seed(200); claw(.028, UNDER, False); store('m1s_sotto'); claw(0, None, True); store('m1s_aperta')

out = bytearray(); views, acc, nodes, meshes = [], [], [], []
def put(rows, comp, typ, extra=None):
    while len(out) % 4: out.append(0)
    b = b''.join(struct.pack('<%d%s' % (NC[typ], {5121: 'B', 5126: 'f'}[comp]), *r) for r in rows); views.append({'buffer': 0, 'byteOffset': len(out), 'byteLength': len(b)}); out.extend(b)
    acc.append({'bufferView': len(views)-1, 'componentType': comp, 'count': len(rows), 'type': typ, **(extra or {})}); return len(acc)-1
for name, t in OUT.items():
    pr = []
    for s, v in t.items():
        P = [p for f in v for p in f[0]]
        pr.append({'material': 0 if s == 'Corpo' else 1, 'attributes': {'POSITION': put(P, 5126, 'VEC3', {'min': [min(p[k] for p in P) for k in range(3)], 'max': [max(p[k] for p in P) for k in range(3)]}),
            'NORMAL': put([f[1] for f in v for _ in range(3)], 5126, 'VEC3'), 'COLOR_0': put([tuple(round(x*255) for x in f[3]) + (255,) for f in v for _ in range(3)], 5121, 'VEC4', {'normalized': True})}})
    meshes.append({'name': name, 'primitives': pr}); nodes.append({'name': name, 'mesh': len(meshes)-1})
while len(out) % 4: out.append(0)
j = json.dumps({'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': list(range(len(nodes)))}], 'nodes': nodes, 'meshes': meshes, 'materials': [{'name': 'Corpo'}, {'name': 'Tinta'}], 'accessors': acc, 'bufferViews': views, 'buffers': [{'byteLength': len(out)}]}, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
with open('assets/corpi/mani.glb', 'wb') as f: f.write(struct.pack('<III', 0x46546C67, 2, 28+len(j)+len(out)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(out), 0x004E4942) + out)
print(len(OUT), 'mesh', {k: sum(map(len, v.values())) for k, v in OUT.items() if 'presa' in k or 's_' in k}, (28+len(j)+len(out))//1024, 'KB')
