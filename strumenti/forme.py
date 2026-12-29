"""Attrezzi per modellare personaggi a facce piatte sopra lo scheletro e le animazioni di strumenti/scheletro.glb.
Il modello guarda +Z, la sua sinistra e' +X, braccia distese. Superfici: Corpo (colori nei vertici), Tinta (colore del
giocatore), Luce (lampade), Fiala (liquido verde); Attrezzo e AttrezzoLuce fanno la mesh dell'oggetto in mano."""
import json, math, random, struct
R = random.Random(7)
SRC = 'strumenti/scheletro.glb'      # Quaternius, CC0: serve solo qui, non entra nel gioco
raw = open(SRC, 'rb').read(); jl = struct.unpack_from('<I', raw, 12)[0]
JTXT = raw[20:20 + jl]; J = json.loads(JTXT); BIN = raw[28 + jl:]
JN = [J['nodes'][j]['name'] for j in J['skins'][0]['joints']]; IDX = {n: i for i, n in enumerate(JN)}
T = {'Corpo': [], 'Tinta': [], 'Luce': [], 'Attrezzo': [], 'Fiala': [], 'AttrezzoLuce': []}

# ---- colori (lineari)
SKIN, SKIN2 = (.36, .235, .165), (.24, .13, .095)
CLOTH, CAPE, TROU = (.060, .055, .050), (.034, .037, .045), (.085, .070, .050)
GREEN, OLIVE, LEATH = (.048, .060, .024), (.110, .108, .045), (.085, .045, .022)
BAND, STEEL, RUST = (.37, .29, .185), (.27, .25, .225), (.21, .085, .035)
BOOT, SOLE, HAIR, DARK = (.080, .054, .036), (.022, .020, .019), (.012, .011, .012), (.012, .010, .010)

def add(a, b): return tuple(x + y for x, y in zip(a, b))
def sub(a, b): return tuple(x - y for x, y in zip(a, b))
def mul(a, k): return tuple(x * k for x in a)
def dot(a, b): return sum(x * y for x, y in zip(a, b))
def cross(a, b): return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])
def norm(a):
    l = math.sqrt(dot(a, a)); return mul(a, 1 / l) if l > 1e-9 else (0, 1, 0)
def mix(a, b, t): return tuple(x + (y - x) * t for x, y in zip(a, b))
def jit(p, k): return tuple(x + R.uniform(-k, k) for x in p)

def tri(a, b, c, w, col, surf='Corpo', var=.22, two=False):
    """a, b, c: punti; w: un peso {osso: quota} per tutti o una lista di tre."""
    if not isinstance(w, list): w = [w, w, w]
    n = cross(sub(b, a), sub(c, a))
    if dot(n, n) < 1e-14: return
    n = norm(n)
    k = 1 + R.uniform(-var, var) + (.45 if R.random() < .05 and var > .1 else 0)      # qualche faccia piu' chiara, come consumata
    cc = tuple(min(1, max(0, x * k)) for x in col)
    T[surf].append(((a, b, c), n, w, cc))
    if two: T[surf].append(((a, c, b), mul(n, -1), [w[0], w[2], w[1]], tuple(x * .55 for x in cc)))

def quad(a, b, c, d, w, col, **k):
    ww = w if isinstance(w, list) else [w] * 4
    if R.random() < .5: tri(a, b, c, [ww[0], ww[1], ww[2]], col, **k); tri(a, c, d, [ww[0], ww[2], ww[3]], col, **k)
    else: tri(a, b, d, [ww[0], ww[1], ww[3]], col, **k); tri(b, c, d, [ww[1], ww[2], ww[3]], col, **k)

def ring(c, u, v, ru, rv, n, ph=0., j=0.):
    return [jit(add(c, add(mul(u, ru * math.cos(ph + math.tau * i / n)), mul(v, rv * math.sin(ph + math.tau * i / n)))), j) for i in range(n)]

def loft(rs, ws, cols, caps=(True, True), **k):
    """Anelli uno dopo l'altro. u x v deve puntare lungo il verso degli anelli."""
    n = len(rs[0])
    for q in range(len(rs) - 1):
        col = cols[q] if isinstance(cols, list) else cols
        for i in range(n):
            m = (i + 1) % n; quad(rs[q][i], rs[q][m], rs[q+1][m], rs[q+1][i], [ws[q], ws[q], ws[q+1], ws[q+1]], col, **k)
    for e, on in ((0, caps[0]), (-1, caps[1])):
        if not on: continue
        r = rs[e]; c = mul(tuple(map(sum, zip(*r))), 1 / n); col = (cols[e] if isinstance(cols, list) else cols)
        for i in range(n):
            m = (i + 1) % n
            tri(*((c, r[m], r[i]) if e == 0 else (c, r[i], r[m])), ws[e], col, **k)

def frame(d):
    d = norm(d); u = norm(cross((0, 1, 0) if abs(d[1]) < .9 else (0, 0, 1), d)); return u, cross(d, u)

def tube(pts, rad, w, col, n=6, j=0., caps=(True, True), ph=0., **k):
    rs = []
    for i, p in enumerate(pts):
        u, v = frame(sub(pts[min(i + 1, len(pts) - 1)], pts[max(i - 1, 0)])); r = rad[i] if isinstance(rad, list) else rad
        rs.append(ring(p, u, v, r, r, n, ph, j))
    loft(rs, w if isinstance(w, list) else [w] * len(pts), col, caps, **k)

def box(c, sx, sy, sz, w, col, ax=None, j=0., taper=1., **k):
    X, Y, Z = ax or ((1, 0, 0), (0, 1, 0), (0, 0, 1)); P = {}
    for a in (-1, 1):
        for b in (-1, 1):
            for e in (-1, 1):
                t = taper if b > 0 else 1.
                P[a, b, e] = jit(add(c, add(add(mul(X, a*sx/2*t), mul(Y, b*sy/2)), mul(Z, e*sz/2*t))), j)
    for f in (((-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)), ((1,-1,-1),(-1,-1,-1),(-1,1,-1),(1,1,-1)), ((1,-1,1),(1,-1,-1),(1,1,-1),(1,1,1)),
              ((-1,-1,-1),(-1,-1,1),(-1,1,1),(-1,1,-1)), ((-1,1,1),(1,1,1),(1,1,-1),(-1,1,-1)), ((-1,-1,-1),(1,-1,-1),(1,-1,1),(-1,-1,1))):
        quad(*[P[q] for q in f], w, col, **k)

X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
SP = [('Body', .87), ('Hips', .93), ('Abdomen', 1.05), ('Torso', 1.24), ('Chest', 1.40)]
def spine(y):
    for (a, ya), (b, yb) in zip(SP, SP[1:]):
        if y <= ya: return {a: 1.}
        if y < yb: t = (y - ya) / (yb - ya); return {a: 1 - t, b: t}
    return {'Chest': 1.}
def level(rows, n, col, ws=None, ph=None, j=.008, caps=(True, True), **k):
    """Pila di anelli orizzontali dal basso: (y, raggio x, raggio z, centro z[, centro x])."""
    ph = math.pi / 2 if ph is None else ph
    # Z x X = Y: cosi' le facce guardano fuori
    loft([ring((r[4] if len(r) > 4 else 0, r[0], r[3]), Z, X, r[2], r[1], n, ph, j) for r in rows], ws or [spine(r[0]) for r in rows], col, caps, **k)

def clip(c, h, r, w, col, yaw=0.):
    pts = [add(c, (r * math.sin(q) * math.cos(yaw), h * math.cos(q), r * math.sin(q) * math.sin(yaw))) for q in [math.tau * i / 8 for i in range(9)]]
    tube(pts, .0058, w, col, 4, caps=(False, False), var=.12)

def mark(): return {k: len(v) for k, v in T.items()}
def grow(m, c, k):
    """Ingrandisce attorno a c cio' che e' stato aggiunto dopo mark()."""
    k = k if isinstance(k, tuple) else (k,) * 3
    for s, v in T.items():
        for i in range(m[s], len(v)):
            p, n, w, col = v[i]; q = tuple(tuple(c[j] + (x[j] - c[j]) * k[j] for j in range(3)) for x in p)
            v[i] = (q, norm(cross(sub(q[1], q[0]), sub(q[2], q[0]))), w, col)

def move(m, d):
    for s, v in T.items():
        for i in range(m[s], len(v)): p, n, w, col = v[i]; v[i] = (tuple(add(x, d) for x in p), n, w, col)

H, HN = {'Head': 1.}, {'Neck': 1.}
def neck(k=1., skin=SKIN):
    level([(1.47, .043*k, .045*k, .040), (1.54, .036*k, .040*k, .048), (1.62, .040*k, .044*k, .050)], 7, skin, [{'Chest': .6, 'Neck': .4}, HN, H], j=.003)
def face(skin=SKIN, skin2=SKIN2, nose=1., jaw=1., eye=(.62, .56, .44), brow=.35, frown=.12):
    level([(1.560, .020*jaw, .021, .108), (1.584, .038*jaw, .046, .084), (1.620, .044*jaw, .064, .071), (1.655, .046*(1+jaw)/2, .077, .060), (1.690, .067, .088, .053), (1.715, .066, .086, .052),
           (1.742, .074, .096, .050), (1.79, .070, .088, .045), (1.83, .035, .045, .040)], 10, [skin, skin, skin2, skin, skin, skin2, skin, skin], [H] * 9, j=.0025)
    tip = (.003, 1.690 - .034*nose, .146 + .042*nose); top = (0, 1.728, .141)
    for s in (1, -1):
        al = (s*.018, 1.655, .134); br = (s*.012, 1.722, .134); hk = (s*.008, 1.702, .146 + .014*nose); md = (0, 1.705, .148 + .018*nose)
        for t in [(top, br, hk), (br, al, hk), (hk, al, tip), (al, (0, 1.650, .134), tip), (top, hk, md), (md, hk, tip)]: tri(*(t if s < 0 else (t[0], t[2], t[1])), H, mix(skin, skin2, .25), two=True)
        box((s*.032, 1.705, .121), .034, .021, .012, H, skin2, j=.001); box((s*.032, 1.708, .1275), .019, .0095, .008, H, eye, var=.03); box((s*.029, 1.708, .1325), .0065, .0085, .003, H, DARK, var=0)
        q = brow * s; box((s*.034, 1.7275, .131), .044, .0100, .016, H, HAIR, ax=((math.cos(q), math.sin(q), 0), (-math.sin(q), math.cos(q), 0), Z))
        box((s*.072, 1.688, .047), .012, .046, .028, H, skin, j=.004)
        tri(*[(s*.056, 1.672, .100), (s*.036*jaw, 1.624, .118), (s*.044*jaw, 1.620, .098)][::s], H, skin2, two=True)
    q = frown; box((.003, 1.6235, .1345), .044, .0055, .008, H, DARK, ax=((math.cos(q), math.sin(q), 0), (-math.sin(q), math.cos(q), 0), Z), var=0)
    box((0, 1.612, .131), .030, .009, .010, H, skin2)
def strands(n, a0, a1, l0, l1, col=HAIR, y=1.755, out_=1.12, r=.018):
    for i in range(n):
        a = math.radians(a0 + i * (a1 - a0) / max(1, n - 1)); c = (math.sin(a)*.076, y, .045 + math.cos(a)*.096); l = R.uniform(l0, l1)
        e = (c[0]*R.uniform(1., out_*1.1), y - l, c[2] + R.uniform(-.02, .02)); m = jit(mix(c, e, .5), .008)
        tube([c, m, e], [r, r*.7, .002], [H, H, {'Head': .6, 'Neck': .4}], col, 4, caps=(False, False), var=.5)
def helmet(col, band=LEATH):
    level([(1.738, .128, .158, .046), (1.752, .124, .152, .046), (1.768, .100, .124, .044), (1.815, .096, .116, .040), (1.858, .070, .084, .036), (1.882, .026, .032, .034)], 11, [band, col, col, col, col], [H]*6, j=.004)
    level([(1.772, .103, .128, .044), (1.790, .103, .126, .043)], 11, band, [H]*2, j=.001)

def armw(s):
    S = '.L' if s > 0 else '.R'; return S, {'UpperArm'+S: 1.}, {'UpperArm'+S: .5, 'LowerArm'+S: .5}, {'LowerArm'+S: 1.}, {'Wrist'+S: 1.}
def ap(s, x, y=1.432):      # punto lungo il braccio disteso
    return (s*x, y, .060 if x < .334 else .060 + (x - .334) * .11)
def sleeve(s, xs, rs, col, n=7, j=.006, **k):
    S, U, E, Lw, Wr = armw(s); w = [{'Shoulder'+S: .6, 'Chest': .4} if x < .14 else U if x < .31 else E if x < .36 else Lw if x < .565 else Wr for x in xs]
    tube([ap(s, x) for x in xs], rs, w, col, n, j, **k)
def forearm(s, skin=SKIN, k=1.): sleeve(s, [.305, .334, .37, .43, .50, .572], [r*k for r in (.023, .027, .025, .022, .018, .016)], skin, j=.002)
def wraps(s, n, col=BAND, x0=.405, r=.028):
    for k in range(n):
        x = x0 + k*.031; q = r - k*.0014; sleeve(s, [x, x+.012, x+.030], [q, q+.003, q-.0015], col, j=.0015, ph=k*.4)
def hand(s, shut, skin=SKIN):
    S, U, E, Lw, Wr = armw(s)
    if not shut:
        box(ap(s, .640, 1.430), .145, .024, .074, Wr, skin, j=.004)
        for nm, z, l in (('Index', .117, .100), ('Middle', .096, .112), ('Ring', .075, .104), ('Pinky', .055, .080)):
            tube([(s*.700, 1.432, z), (s*(.722 + l*.45), 1.430, z+.003), (s*(.722 + l), 1.420, z+.002)], [.0115, .0100, .0055], [Wr, {nm+'2'+S: 1.}, {nm+'3'+S: 1.}], skin, 5, .001)
        tube([(s*.590, 1.424, .112), (s*.648, 1.410, .147), (s*.705, 1.398, .172)], [.014, .012, .006], [Wr, {'Thumb1'+S: 1.}, {'Thumb2'+S: 1.}], skin, 5)
    else:
        box((s*.622, 1.430, .087), .105, .026, .072, Wr, skin, j=.003)
        for z, l in ((.117, 1.), (.097, 1.08), (.077, 1.02), (.058, .85)): tube([(s*.665, 1.436, z), (s*.708, 1.430, z), (s*.712, 1.398, z), (s*.678, 1.386 + (1-l)*.02, z)], [.0125, .0125, .0115, .0085], Wr, skin, 5, .001)
        tube([(s*.600, 1.420, .116), (s*.640, 1.398, .136), (s*.682, 1.388, .122)], [.014, .012, .008], Wr, skin, 5)

def leg(y, S):
    if y > .60: return {'UpperLeg'+S: 1.}
    if y > .47: t = (.60 - y) / .13; return {'UpperLeg'+S: 1-t, 'LowerLeg'+S: t}
    return {'LowerLeg'+S: 1.}
def trousers(s, rows, col, tear=.10, n=8, j=.013):
    """rows dall'alto in basso: (y, raggio x, raggio z, centro z)."""
    S = '.L' if s > 0 else '.R'; x = .121*s
    level([(y, a, b, c, x) for y, a, b, c in rows[::-1]], n, col, [leg(r[0], S) if r[0] < .9 else {'Body': .6, 'UpperLeg'+S: .4} for r in rows[::-1]], j=j, var=.32)
    yb, rx, rz, zc = rows[-1]
    for i in range(n if tear else 0):
        a, b = math.tau*i/n, math.tau*(i+1)/n; p = lambda q, k, y: (x + rx*k*math.sin(q), y, zc + rz*k*math.cos(q))
        tri(p(a, 1, yb+.005), p((a+b)/2, 1.10, yb - R.uniform(.03, tear)), p(b, 1, yb+.005), leg(yb, S), col, two=True)
def patch(s, y, q, rx, rz, zc, col):
    S = '.L' if s > 0 else '.R'; o = (math.cos(q), 0, -math.sin(q)); box((.121*s + rx*math.sin(q), y, zc + rz*math.cos(q)), .062, .070, .010, leg(y, S), col, ax=(o, Y, cross(o, Y)), j=.006)
def boot(s, col=BOOT, lace=BAND):
    S = '.L' if s > 0 else '.R'; x = .121*s; F = {'Foot'+S: 1.}; K = leg(.3, S)
    level([(.055, .056, .070, .055, x), (.10, .054, .066, .056, x), (.155, .050, .054, .062, x), (.205, .057, .060, .064, x), (.222, .052, .055, .064, x)], 8, col, [F, F, {'Foot'+S: .5, 'LowerLeg'+S: .5}, K, K], j=.003)
    secs = [(-.028, .038, .078), (.030, .044, .086), (.090, .050, .080), (.150, .055, .060), (.195, .046, .050), (.222, .026, .036)]
    loft([[(x-hw, .016, z), (x+hw, .016, z), (x+hw*.92, h*.72, z), (x+hw*.45, h, z), (x-hw*.45, h, z), (x-hw*.92, h*.72, z)] for z, hw, h in secs], [F]*6, col, var=.28)
    loft([[(x-hw-.006, .0, z), (x+hw+.006, .0, z), (x+hw+.006, .019, z), (x-hw-.006, .019, z)] for z, hw, h in secs], [F]*6, SOLE)
    if lace:
        for y, z in ((.093, .128), (.113, .121), (.140, .117), (.170, .121)): box((x, y, z), .050, .007, .008, F if y < .12 else K, lace)
def shin(s, y0=.47):
    """Stinco di ferro, dal ginocchio allo stivale."""
    S = '.L' if s > 0 else '.R'; x = .121*s; K = leg(.3, S)
    level([(y0-.085, .047, .049, .076, x), (y0-.065, .056, .058, .077, x), (y0-.030, .056, .058, .079, x), (y0, .050, .052, .080, x)], 8, [STEEL, RUST, STEEL], [K]*4, j=.002)
    tube([(x, y0-.07, .076), (x, .285, .070), (x, .165, .065)], [.024, .019, .021], K, STEEL, 6, .001)
    for d in (-1, 1): tube([(x+d*.040, y0-.07, .078), (x+d*.036, .16, .066)], .0085, K, RUST, 5); tube([(x+d*.046, .345, .072), (x+d*.058, .345, .072)], .010, K, STEEL, 6)
    for y in (.335, .225): level([(y, .046, .034, .072, x), (y+.020, .046, .034, .072, x)], 7, RUST if y > .3 else STEEL, [K]*2, j=.001)

def skirt(y, a):
    """Pesi di un panno che pende: sotto la vita segue le gambe, ognuna dal suo lato."""
    if y >= .93: return spine(y)
    t = min(.7, (.93 - y) * 2.2); l = min(1, max(0, .5 + .9*math.sin(a))); return {'Body': 1-t, 'UpperLeg.L': t*l + 1e-6, 'UpperLeg.R': t*(1-l) + 1e-6}
def cape(prof, hem, col, N=16, drop=(0, .03, .10, .17), j=.022, w=skirt, a0=0., a1=360., left=0., var=.3):
    """Panno a giri (y, raggio x, raggio z, centro z) con orlo a punte lunghe diverse. a0..a1 in gradi: aperto se non e' un giro."""
    full = a1 - a0 >= 360; M = N if full else N + 1; an = [math.radians(a0 + (a1-a0)*i/N) for i in range(M)]
    P = lambda r, a, k=1.: (r[1]*k*math.sin(a), r[0], r[3] + r[2]*k*math.cos(a))
    rows = [[jit(P(r, a), j if q > 1 else j*.4) for a in an] for q, r in enumerate(prof)]
    for q in range(len(prof) - 1):
        for i in range(N):
            m = (i+1) % M; quad(rows[q][i], rows[q+1][i], rows[q+1][m], rows[q][m], [w(prof[q][0], an[i]), w(prof[q+1][0], an[i]), w(prof[q+1][0], an[m]), w(prof[q][0], an[m])], col, two=True, var=var)
    L = prof[-1]; low = []
    for i in range(M): r = (hem[0] - R.choice(drop) - left*max(0, math.sin(an[i])), *hem[1:]); low.append((P(r, an[i], R.uniform(.95, 1.10)), w(r[0], an[i])))
    for i in range(N):
        m = (i+1) % M; am = math.radians(a0 + (a1-a0)*(i+.5)/N); r = (hem[0] + R.uniform(.03, .08), *hem[1:]); mid = (P(r, am, R.uniform(.94, 1.04)), w(r[0], am)); ta, tb = (rows[-1][i], w(L[0], an[i])), (rows[-1][m], w(L[0], an[m]))
        for t in ((ta, low[i], mid), (ta, mid, tb), (tb, mid, low[m])): tri(*[x[0] for x in t], [x[1] for x in t], col, two=True, var=var)
def coil(c, a, b, n, r=.0125, w=None, surf='Tinta', step=.011):
    for k in range(n):
        d = add(c, (k*step, -k*.008 + R.uniform(-.01, .01), R.uniform(-.012, .012))); p, q = a + R.uniform(0, .02), b + R.uniform(0, .03)
        tube([add(d, (.014*math.sin(3*t+k), q*math.cos(t), p*math.sin(t))) for t in [math.tau*i/12 for i in range(13)]], r, w or {'Chest': 1.}, (.95 - .1*(k % 2),)*3, 5, surf=surf, caps=(False, False), var=.25)
def back(y): return {'Chest': 1.} if y > 1.25 else {'Chest': .6, 'Torso': .4}
def cyl(a, b, r, w, col, n=8, **k): tube([a, b], r, w, col, n, **k)

# ---- scrittura: animazioni e scheletro sono quelli di partenza
def save(name):
    """Scrive assets/corpi/NAME.glb e svuota tutto per il prossimo."""
    global out, views, acc
    J = json.loads(JTXT); DST = 'assets/corpi/%s.glb' % name; out = bytearray(); views = []; acc = []
    SZ = {5121: 1, 5123: 2, 5125: 4, 5126: 4}; NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}
    def raw_put(b):
        while len(out) % 4: out.append(0)
        views.append({'buffer': 0, 'byteOffset': len(out), 'byteLength': len(b)}); out.extend(b); return len(views) - 1
    def keep(i):
        a = dict(J['accessors'][i]); o = J['bufferViews'][a['bufferView']]['byteOffset']; a['bufferView'] = raw_put(BIN[o:o + a['count'] * SZ[a['componentType']] * NC[a['type']]]); acc.append(a); return len(acc) - 1
    def put(rows, comp, typ, extra=None):
        f = '<%d%s' % (NC[typ], {5121: 'B', 5125: 'I', 5126: 'f'}[comp]); a = {'bufferView': raw_put(b''.join(struct.pack(f, *r) for r in rows)), 'componentType': comp, 'count': len(rows), 'type': typ}
        a.update(extra or {}); acc.append(a); return len(acc) - 1
    def prim(name, mat):
        P, Nn, C, JJ, WW = [], [], [], [], []
        for p, n, w, c in T[name]:
            for k in range(3):
                P.append(p[k]); Nn.append(n); C.append(tuple(round(x * 255) for x in c) + (255,))
                q = sorted(w[k].items(), key=lambda e: -e[1])[:4]; t = sum(e[1] for e in q); q += [(JN[0], 0)] * (4 - len(q))
                JJ.append(tuple(IDX[e[0]] for e in q)); WW.append(tuple(e[1] / t for e in q))
        mm = {'min': [min(p[k] for p in P) for k in range(3)], 'max': [max(p[k] for p in P) for k in range(3)]}
        return {'material': mat, 'indices': put([(i,) for i in range(len(P))], 5125, 'SCALAR'), 'attributes': {'POSITION': put(P, 5126, 'VEC3', mm), 'NORMAL': put(Nn, 5126, 'VEC3'),
            'COLOR_0': put(C, 5121, 'VEC4', {'normalized': True}), 'JOINTS_0': put(JJ, 5121, 'VEC4'), 'WEIGHTS_0': put(WW, 5126, 'VEC4')}}
    body = [prim(n, k) for k, n in enumerate(('Corpo', 'Tinta', 'Luce', 'Fiala')) if T[n]]; tool = [prim(n, k) for n, k in (('Attrezzo', 0), ('AttrezzoLuce', 2)) if T[n]]
    times = {}
    for a in J['animations']:
        for s in a['samplers']:
            if s['input'] not in times: times[s['input']] = keep(s['input'])
            s['input'] = times[s['input']]; s['output'] = keep(s['output'])
    J['skins'][0]['inverseBindMatrices'] = keep(J['skins'][0]['inverseBindMatrices'])
    if tool: arm = next(n for n in J['nodes'] if n['name'] == 'CharacterArmature'); J['nodes'].append({'name': 'Attrezzo', 'mesh': 1, 'skin': 0}); arm['children'].append(len(J['nodes']) - 1)
    J['meshes'] = [{'name': 'Corpo', 'primitives': body}, {'name': 'Attrezzo', 'primitives': tool}][:2 if tool else 1]
    J['materials'] = [{'name': 'Corpo'}, {'name': 'Tinta'}, {'name': 'Luce'}, {'name': 'Fiala'}]
    while len(out) % 4: out.append(0)
    J['accessors'], J['bufferViews'], J['buffers'] = acc, views, [{'byteLength': len(out)}]; J['asset'] = {'version': '2.0', 'copyright': 'Scheletro e animazioni: Quaternius, CC0'}
    j = json.dumps(J, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
    with open(DST, 'wb') as f: f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(out)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(out), 0x004E4942) + out)
    print(name, {k: len(v) for k, v in T.items()}, 'triangoli', sum(map(len, T.values())), (28 + len(j) + len(out)) // 1024, 'KB')
    for v in T.values(): v.clear()
