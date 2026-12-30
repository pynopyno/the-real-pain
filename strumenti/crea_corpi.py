"""I quattro popoli della grotta, dal disegno del committente: umano, goblin, troll, uomo talpa. In assets/corpi.
Uso: python strumenti/crea_corpi.py [nome ...]"""
import sys
from forme import *
C1 = {'Chest': 1.}; K9 = (1,) * 3
YEL, TARP, IRON, BONE = (.27, .165, .030), (.026, .028, .034), (.100, .108, .105), (.52, .44, .29)
GOB, GOB2 = (.190, .200, .105), (.100, .108, .055)      # pelle del goblin: luce e ombra
TRO, TRO2 = (.270, .130, .090), (.140, .062, .045)
FURC, FUR2, PINK = (.060, .056, .058), (.032, .030, .033), (.400, .185, .150)
ROBE = (.090, .038, .026)

def ear(a, b, w, t, col, inn, s, up=Y):
    """Orecchio a foglia: da a (attacco) a b (punta), largo w, con la conca piu' scura davanti."""
    d = norm(sub(b, a)); v = norm(sub(up, mul(d, dot(up, d)))); f = norm(cross(v, d)); f = f if f[2] > 0 else mul(f, -1); l = math.sqrt(dot(sub(b, a), sub(b, a)))
    P = lambda k, q, z=0.: add(add(add(a, mul(d, l*k)), mul(v, w*q)), mul(f, z)); E = [P(0, .42), P(.30, .62), P(.62, .34), b, P(.60, -.20), P(.28, -.46), P(0, -.38)]
    m, bk = P(.32, .04, -t*.2), P(.32, .04, -t)
    for i in range(6):
        tri(E[i], E[i+1], m, H, inn if 0 < i < 5 else col, two=True); tri(E[i], E[i+1], bk, H, col, two=True)
def spike(a, b, r, w, col, n=5, **k): tube([a, b], [r, .0012], w, col, n, **k)
def nails(s, shut, col, l=.05, r=.010):
    """Artigli in punta alle dita di hand()."""
    S, U, E, Lw, Wr = armw(s)
    if shut:
        for z, q in ((.117, 1.), (.097, 1.08), (.077, 1.02), (.058, .85)): spike((s*.680, 1.388, z), (s*.648, 1.372, z), r, Wr, col)
        return
    for nm, z, q in (('Index', .117, .100), ('Middle', .096, .112), ('Ring', .075, .104), ('Pinky', .055, .080)):
        spike((s*(.716+q), 1.421, z+.002), (s*(.716+q+l), 1.402, z+.002), r, {nm+'3'+S: 1.}, col)
    spike((s*.700, 1.399, .170), (s*.735, 1.384, .188), r, {'Thumb2'+S: 1.}, col)
def belt(y, rx, rz, cz, clips=()):
    level([(y, rx, rz, cz), (y+.038, rx-.002, rz-.002, cz)], 10, LEATH, [spine(y+.02)]*2, j=.002); box((0, y+.019, cz+rz+.002), .046, .042, .010, spine(y), STEEL)
    for cx, cz2, yw in clips: clip((cx, y-.042, cz2), .042, .021, spine(y), STEEL, yw)
def straps(xs, prof):
    """Cinghie sul dietro dello zaino: prof = [(y, z)] dal basso."""
    for sx in xs:
        for (ya, za), (yb, zb) in zip(prof, prof[1:]): d = norm((0, yb-ya, zb-za)); box((sx, (ya+yb)/2, (za+zb)/2), .030, math.hypot(yb-ya, zb-za)+.006, .012, back(ya), LEATH, ax=(X, d, cross(X, d)))

def umano():
    """Magro e curvo: elmetto con la lampada, mantella nera, zaino verde, gamba di ferro, piccone."""
    R.seed(7)
    # ---- busto, magro
    level([(.86, .115, .085, .035), (.95, .125, .090, .035), (1.04, .100, .075, .035), (1.18, .118, .085, .035), (1.33, .150, .100, .035), (1.44, .125, .080, .04), (1.50, .055, .055, .045)], 9, CLOTH)
    # ---- mantella strappata: tre giri e un orlo a punte, visibile anche da sotto
    N = 16; rows = []
    for y, rx, rz, cz in [(1.535, .085, .080, .035), (1.485, .185, .125, .03), (1.40, .270, .175, .025), (1.24, .300, .205, .025)]:
        rows.append([jit((rx * math.sin(math.tau*i/N), y, cz + rz * math.cos(math.tau*i/N)), .012 if y > 1.45 else .026) for i in range(N)])
    edge = []
    for i in range(N * 2):
        a = math.tau * i / (N * 2); y = 1.10 + R.uniform(-.03, .03) if i % 2 == 0 else 1.17 + R.uniform(-.02, .03)
        if i % 2 == 0: y -= R.choice((0, .03, .10, .17)) + (.07 if math.sin(a) > .2 else 0)      # piu' lunga a sinistra
        else: y += R.uniform(0, .05)
        k = R.uniform(.92, 1.14); edge.append((.315 * k * math.sin(a), y, .025 + .225 * k * math.cos(a)))
    CW = [{'Chest': 1.}, {'Chest': 1.}, {'Chest': .9, 'Torso': .1}, {'Chest': .75, 'Torso': .25}]
    for q in range(3):
        for i in range(N):
            m = (i + 1) % N; quad(rows[q][i], rows[q+1][i], rows[q+1][m], rows[q][m], [CW[q], CW[q+1], CW[q+1], CW[q]], CAPE, two=True, var=.3)
    for i in range(N):
        m = (i + 1) % N; a, b, c = edge[2*i], edge[2*i+1], edge[(2*i+2) % (2*N)]
        for t in ((rows[3][i], a, b), (rows[3][i], b, rows[3][m]), (rows[3][m], b, c)): tri(*t, CW[3], CAPE, two=True, var=.3)
    # cappuccio afflosciato dietro il collo
    level([(1.46, .115, .085, -.035), (1.52, .125, .080, -.045), (1.565, .085, .050, -.055)], 8, CAPE, [{'Chest': 1.}] * 3, j=.014)

    # ---- testa
    H = {'Head': 1.}; HN = {'Neck': 1.}
    level([(1.47, .043, .045, .040), (1.54, .036, .040, .048), (1.62, .040, .044, .050)], 7, SKIN, [{'Chest': .6, 'Neck': .4}, HN, H], j=.003)
    level([(1.552, .018, .020, .112), (1.578, .036, .044, .086), (1.618, .040, .062, .072), (1.655, .043, .076, .061), (1.692, .067, .088, .053), (1.715, .066, .086, .052),
           (1.742, .074, .096, .050), (1.79, .070, .088, .045)], 10, [SKIN, SKIN, SKIN2, SKIN, SKIN, SKIN2, SKIN], [H] * 8, j=.0025)
    tip = (.010, 1.650, .196); top = (0, 1.728, .141)      # naso adunco
    for s in (1, -1):
        al = (s * .019, 1.652, .134); br = (s * .012, 1.722, .134); hook = (s * .008, 1.700, .160)
        f = [(top, br, hook), (br, al, hook), (hook, al, tip), (al, (0, 1.646, .134), tip), (top, hook, (0, 1.703, .167)), ((0, 1.703, .167), hook, tip)]
        for t in f: tri(*(t if s < 0 else (t[0], t[2], t[1])), H, mix(SKIN, SKIN2, .25), two=True)
        box((s * .032, 1.705, .121), .034, .021, .012, H, SKIN2, j=.001)            # occhiaia
        box((s * .032, 1.708, .1275), .019, .0095, .008, H, (.62, .56, .44), var=.03)      # occhio
        box((s * .029, 1.708, .1325), .0065, .0085, .003, H, DARK, var=0)
        q = .35 * s; box((s * .034, 1.7275, .131), .044, .0105, .016, H, HAIR, ax=((math.cos(q), math.sin(q), 0), (-math.sin(q), math.cos(q), 0), Z))      # sopracciglia aggrottate
        box((s * .072, 1.688, .047), .012, .046, .028, H, SKIN, j=.004)
        tri(*[(s * .056, 1.672, .100), (s * .034, 1.622, .118), (s * .042, 1.618, .098)][::s], H, SKIN2, two=True)      # guancia scavata
    box((.004, 1.6235, .1345), .046, .0055, .008, H, DARK, ax=((.99, .12, 0), (-.12, .99, 0), Z), var=0)
    box((0, 1.612, .130), .030, .009, .010, H, SKIN2)
    for i in range(13):      # capelli unti
        a = math.radians(62 + i * 236 / 12); c = (math.sin(a) * .076, 1.755, .045 + math.cos(a) * .096); l = R.uniform(.15, .29) * (1 if 2 < i < 10 else .85)
        e = (c[0] * R.uniform(1.0, 1.25), 1.755 - l, c[2] + R.uniform(-.02, .02)); m = jit(mix(c, e, .5), .008)
        tube([c, m, e], [.020, .014, .002], [H, H, {'Head': .7, 'Neck': .3}], HAIR, 4, caps=(False, False), var=.5)
    # elmetto con falda e lampada
    level([(1.738, .128, .158, .046), (1.752, .124, .152, .046), (1.768, .100, .124, .044), (1.815, .096, .116, .040), (1.858, .070, .084, .036), (1.882, .026, .032, .034)], 11, [LEATH, OLIVE, OLIVE, OLIVE, OLIVE], [H] * 6, j=.004)
    level([(1.772, .103, .128, .044), (1.790, .103, .126, .043)], 11, LEATH, [H] * 2, j=.001)
    L = (-.030, 1.812, .150); LD = norm((-.12, .08, 1)); u, v = frame(LD)
    tube([L, add(L, mul(LD, .028)), add(L, mul(LD, .045))], [.030, .038, .040], H, STEEL, 9, ph=.2)
    f = ring(add(L, mul(LD, .0465)), u, v, .031, .031, 9)
    for i in range(9): tri(add(L, mul(LD, .052)), f[i], f[(i + 1) % 9], H, (1, .62, .22), surf='Luce', var=.05)

    # ---- braccia
    for s, S in ((1, '.L'), (-1, '.R')):
        U, Lw, Wr = {'UpperArm' + S: 1.}, {'LowerArm' + S: 1.}, {'Wrist' + S: 1.}; E = {'UpperArm' + S: .5, 'LowerArm' + S: .5}
        P = lambda x, y=1.432, z=.060: (s * x, y, z)
        tube([P(.115), P(.17), P(.25), P(.315)], [.050, .046, .036, .043], [{'Shoulder' + S: .6, 'Chest': .4}, U, U, U], CLOTH, 7, .004)
        tube([P(.305), P(.334), P(.37), P(.43, z=.070), P(.50, z=.078), P(.572, z=.086)], [.023, .027, .025, .022, .018, .016], [U, E, Lw, Lw, Lw, Wr], SKIN, 7, .002)
        for k in range(5 if s > 0 else 3):      # bende
            x = .405 + k * .031; z = .066 + k * .004
            tube([P(x, z=z), P(x + .012, z=z + .002), P(x + .030, z=z + .004)], [.028 - k * .0014, .031 - k * .0014, .0265 - k * .0014], Lw, BAND, 7, .0015, ph=k * .4)
        if s > 0:      # mano sinistra: lunga, aperta
            box(P(.640, 1.430, .087), .145, .024, .074, Wr, SKIN, j=.004)
            for q, (nm, z, l) in enumerate((('Index', .117, .100), ('Middle', .096, .112), ('Ring', .075, .104), ('Pinky', .055, .080))):
                tube([P(.700, 1.432, z), P(.722 + l * .45, 1.430, z + .003), P(.722 + l, 1.420, z + .002)], [.0115, .0100, .0055], [Wr, {nm + '2' + S: 1.}, {nm + '3' + S: 1.}], SKIN, 5, .001)
            tube([P(.590, 1.424, .112), P(.648, 1.410, .147), P(.705, 1.398, .172)], [.014, .012, .006], [Wr, {'Thumb1' + S: 1.}, {'Thumb2' + S: 1.}], SKIN, 5)
        else:      # mano destra: chiusa attorno al manico (o al calcio dell'arma)
            box(P(.622, 1.430, .087), .105, .026, .072, Wr, SKIN, j=.003)
            for z, l in ((.117, 1.), (.097, 1.08), (.077, 1.02), (.058, .85)):
                tube([P(.665, 1.436, z), P(.708, 1.430, z), P(.712 * 1., 1.398, z), P(.678, 1.386 + (1 - l) * .02, z)], [.0125, .0125, .0115, .0085], Wr, SKIN, 5, .001)
            tube([P(.600, 1.420, .116), P(.640, 1.398, .136), P(.682, 1.388, .122)], [.014, .012, .008], Wr, SKIN, 5)

    # ---- gambe
    def leg(y, S):
        if y > .60: return {'UpperLeg' + S: 1.}
        if y > .47: t = (.60 - y) / .13; return {'UpperLeg' + S: 1 - t, 'LowerLeg' + S: t}
        return {'LowerLeg' + S: 1.}
    for s, S in ((1, '.L'), (-1, '.R')):
        x = .121 * s; F = {'Foot' + S: 1.}
        up = [(.93, .082, .092, .040), (.84, .092, .096, .046), (.745, .062, .064, .060), (.67, .076, .080, .064), (.60, .056, .060, .078), (.53, .078, .088, .086)]
        if s < 0: rows = [(.265, .090, .094, .062), (.31, .084, .090, .060), (.38, .056, .060, .074), (.455, .070, .076, .074)] + up[::-1]
        else: rows = [(.425, .100, .106, .078), (.475, .090, .094, .082)] + up[::-1]
        level([(y, a, b, c, x) for y, a, b, c in rows], 8, TROU, [leg(r[0], S) if r[0] < .9 else {'Body': .6, 'UpperLeg' + S: .4} for r in rows], j=.015, caps=(True, True), var=.32)
        for i in range(8):      # orlo strappato
            yb = .430 if s > 0 else .270; r = .100 if s > 0 else .092; zc = .078 if s > 0 else .062
            a, b = math.tau * i / 8, math.tau * (i + 1) / 8; pt = lambda q, k, y: (x + r * k * math.sin(q), y, zc + r * k * math.cos(q))
            tri(pt(a, 1, yb), pt((a + b) / 2, 1.10, yb - R.uniform(.03, .13)), pt(b, 1, yb), leg(.4, S), TROU, two=True)
        sh = {'LowerLeg' + S: 1.}
        if s < 0: level([(.19, .036, .038, .066, x), (.30, .042, .046, .066, x)], 7, CLOTH, [sh] * 2, j=.003)      # caviglia fasciata, sottile
        for q, y in ((.5, .64), (2.2 * s, .80)):      # toppe cucite
            c = (x + .076 * math.sin(q), y, .066 + .080 * math.cos(q)); o = (math.cos(q), 0, -math.sin(q)); box(c, .062, .070, .008, leg(y, S), R.choice((LEATH, BAND, CAPE)), ax=(o, Y, cross(o, Y)), j=.006)
        level([(.735, .068, .070, .060, x), (.765, .070, .072, .058, x)], 8, LEATH, [leg(.75, S)] * 2, j=.002)      # cinghia sulla coscia
        box((x + s * .070, .75, .062), .014, .040, .034, leg(.75, S), STEEL)
        K = leg(.3, S)
        if s > 0:      # gamba sinistra di ferro
            level([(.385, .047, .049, .076, x), (.405, .056, .058, .077, x), (.440, .056, .058, .079, x), (.47, .050, .052, .080, x)], 8, [STEEL, RUST, STEEL], [K] * 4, j=.002)
            tube([(x, .40, .076), (x, .285, .070), (x, .165, .065)], [.024, .019, .021], K, STEEL, 6, .001)
            for d in (-1, 1): tube([(x + d * .040, .40, .078), (x + d * .036, .16, .066)], .0085, K, RUST, 5)
            for y in (.335, .225): level([(y, .046, .034, .072, x), (y + .020, .046, .034, .072, x)], 7, RUST if y > .3 else STEEL, [K] * 2, j=.001)
            for d in (-1, 1): tube([(x + d * .046, .345, .072), (x + d * .058, .345, .072)], .010, K, STEEL, 6)
        else: tri((x - .02, .545, .152), (x + .022, .540, .153), (x + .004, .500, .152), leg(.53, S), SKIN, two=True)      # ginocchio scoperto
        B = [(.055, .056, .070, .055), (.10, .054, .066, .056), (.155, .050, .054, .062), (.205, .057, .060, .064), (.222, .052, .055, .064)]
        level([(y, a, b, c, x) for y, a, b, c in B], 8, BOOT, [F, F, {'Foot' + S: .5, 'LowerLeg' + S: .5}, K, K], j=.003)
        secs = [(-.028, .038, .078), (.030, .044, .086), (.090, .050, .080), (.150, .055, .060), (.195, .046, .050), (.222, .026, .036)]      # punta, dal tallone in avanti
        rs = []
        for z, hw, h in secs: rs.append([(x - hw, .016, z), (x + hw, .016, z), (x + hw * .92, h * .72, z), (x + hw * .45, h, z), (x - hw * .45, h, z), (x - hw * .92, h * .72, z)])
        loft(rs, [F] * len(rs), BOOT, var=.28)
        loft([[(x - hw - .006, .0, z), (x + hw + .006, .0, z), (x + hw + .006, .019, z), (x - hw - .006, .019, z)] for z, hw, h in secs], [F] * len(secs), SOLE)
        for y, z in ((.093, .128), (.113, .121), (.140, .117), (.170, .121)): box((x, y, z), .050, .007, .008, F if y < .12 else K, BAND)      # lacci

    # ---- cintura, brandelli, moschettoni
    BW = spine(.95)
    level([(.930, .136, .101, .036), (.968, .134, .099, .036)], 10, LEATH, [BW] * 2, j=.002)
    box((.0, .949, .138), .046, .042, .010, BW, STEEL)
    for i in range(14):
        a = math.radians(38 + i * 284 / 14); b = a + math.radians(284 / 14 * 1.15); S = '.L' if math.sin((a + b) / 2) > 0 else '.R'
        p = lambda q, k, y: (.137 * k * math.sin(q), y, .036 + .104 * k * math.cos(q)); yb = R.uniform(.56, .80); wl = {'Body': .45, 'UpperLeg' + S: .55}
        quad(p(a, 1, .94), p(a, 1.22, yb + .06), p(b, 1.22, yb + .05), p(b, 1, .94), [BW, wl, wl, BW], CLOTH if i % 3 else TROU, two=True, var=.3)
        tri(p(a, 1.22, yb + .06), p((a + b) / 2, 1.28, yb - .04), p(b, 1.22, yb + .05), wl, CLOTH if i % 3 else TROU, two=True, var=.3)
    for cx, cz, yw in ((-.070, .142, .15), (-.045, .148, .3), (.098, .122, -.5)): clip((cx, .888, cz), .042, .021, BW, STEEL, yw)
    box((.128, .905, .080), .050, .085, .065, BW, LEATH, j=.005); box((.130, .942, .083), .056, .022, .072, BW, LEATH, j=.003)

    # ---- zaino, telo e corda
    def back(y): return {'Chest': 1.} if y > 1.25 else {'Chest': .6, 'Torso': .4}
    PK = [(.985, .115, .070, -.175), (1.03, .185, .120, -.200), (1.18, .215, .145, -.220), (1.36, .225, .150, -.225), (1.50, .215, .150, -.215), (1.58, .200, .140, -.200)]
    level(PK, 9, [GREEN, mul(GREEN, .75), mul(GREEN, .75), GREEN, GREEN], [back(r[0]) for r in PK], j=.018, var=.3)
    TP = [(1.545, .235, .165, -.205), (1.61, .245, .170, -.200), (1.69, .190, .135, -.185), (1.745, .085, .065, -.180)]
    level(TP, 9, [mul(OLIVE, .75), OLIVE, OLIVE], [{'Chest': 1.}] * 4, j=.022, var=.35, ph=.4)
    for sx in (-.095, .105):      # cinghie
        for (ya, za), (yb, zb) in zip([(1.02, -.318), (1.20, -.372), (1.40, -.382), (1.56, -.378), (1.70, -.330)], [(1.20, -.372), (1.40, -.382), (1.56, -.378), (1.70, -.330), (1.752, -.215)]):
            d = norm((0, yb - ya, zb - za)); box((sx, (ya + yb) / 2, (za + zb) / 2), .030, math.hypot(yb - ya, zb - za) + .006, .012, back(ya), LEATH, ax=(X, d, cross(X, d)))
        box((sx, 1.30, -.388), .042, .034, .012, back(1.3), STEEL)
    for k in range(6):      # corda rossa arrotolata sul fianco sinistro dello zaino
        c = (.236 + k * .011, 1.335 - k * .008 + R.uniform(-.01, .01), -.150 + R.uniform(-.012, .012)); a, b = .058 + R.uniform(0, .022), .165 + R.uniform(0, .035)
        pts = [add(c, (.014 * math.sin(3 * q + k), b * math.cos(q), a * math.sin(q))) for q in [math.tau * i / 12 for i in range(13)]]
        tube(pts, .0125, {'Chest': 1.}, (.95 - .1 * (k % 2),) * 3, 5, surf='Tinta', caps=(False, False), var=.25)
    tube([(.255, 1.50, -.205), (.268, 1.515, -.150), (.262, 1.50, -.095)], .030, {'Chest': 1.}, (.75,) * 3, 6, surf='Tinta')
    for y, z in ((1.04, -.12), (1.12, -.06)): clip((.232, y, z), .040, .020, back(1.1), STEEL, 1.4)

    # ---- piccone nella mano destra: in piedi punta in basso e in avanti
    W = {'Wrist.R': 1.}; G0 = (-.690, 1.404, .087); D = norm((-.62, -.10, .78)); u, v = frame(D)
    at = lambda t: add(G0, mul(D, t))
    tube([at(-.13), at(.02), at(.17), at(.31)], [.0135, .0120, .0125, .0140], W, LEATH, 6, .001, surf='Attrezzo')
    for t in (-.12, .10, .28): tube([at(t), at(t + .022)], .0175, W, RUST, 6, surf='Attrezzo')
    q = norm(cross(D, Y)); bend = norm(add(mul(X, -.75), mul(Y, .0)))
    pts = [add(at(.30), add(mul(D, .16 * math.sin(a) ), mul(bend, .17 * (1 - math.cos(a))))) for a in [i * 1.5 / 6 for i in range(7)]]
    tube(pts, [.020, .021, .019, .016, .012, .008, .002], W, STEEL, 5, .001, surf='Attrezzo')


    save('umano')

def goblin():
    """Basso e svelto: pelle verde, naso e orecchie lunghi, berretto floscio, zaino pieno di tazze e corde, martello."""
    R.seed(33); SHIRT, PANT = (.070, .078, .034), (.082, .060, .040)
    level([(.86, .112, .084, .035), (.95, .122, .090, .035), (1.05, .100, .076, .035), (1.20, .120, .086, .035), (1.34, .146, .098, .035), (1.45, .120, .078, .04), (1.51, .052, .052, .045)], 9, SHIRT)
    m = mark(); neck(1., GOB); face(GOB, GOB2, nose=.1, jaw=.84, eye=(.60, .50, .16), brow=.55, frown=.16)
    # naso lungo e aguzzo, un po' in giu'
    n0 = [(0, 1.722, .132), (0, 1.700, .165), (.002, 1.668, .205), (.004, 1.622, .240), (.005, 1.590, .250)]
    tube(n0, [.016, .022, .020, .012, .002], H, mix(GOB, GOB2, .25), 6, .001, ph=.5, var=.25)
    for s in (1, -1):
        tube([(s*.016, 1.690, .146), (s*.021, 1.676, .166)], [.012, .009], H, GOB2, 5)
        ear((s*.066, 1.695, .040), (s*.285, 1.760, -.015), .078, .016, GOB, GOB2, s)
        box((s*.034, 1.735, .128), .052, .016, .024, H, GOB, ax=((math.cos(.45*s), math.sin(.45*s), 0), (-math.sin(.45*s), math.cos(.45*s), 0), Z), j=.002)
    spike((-.016, 1.622, .136), (-.017, 1.640, .143), .006, H, BONE); strands(9, 95, 265, .13, .25, y=1.74, out_=1.05)
    # berretto a spicchi, visiera corta, cade all'indietro
    level([(1.742, .100, .122, .046), (1.768, .108, .130, .040), (1.812, .108, .128, .022), (1.850, .078, .094, -.004), (1.868, .030, .040, -.024)], 9, (.075, .082, .036), [H]*5, j=.009, var=.35)
    level([(1.738, .102, .124, .046), (1.758, .104, .126, .045)], 10, (.050, .052, .026), [H]*2, j=.001)
    quad((-.085, 1.745, .125), (.085, 1.745, .125), (.060, 1.735, .222), (-.060, 1.735, .222), H, (.062, .068, .030), two=True); quad((-.085, 1.757, .120), (-.060, 1.740, .222), (.060, 1.740, .222), (.085, 1.757, .120), H, (.075, .082, .036), two=True)
    grow(m, (0, 1.56, .045), 1.24); move(m, (0, -.030, .030))
    # camicia a brandelli, maniche corte
    cape([(1.525, .088, .084, .032), (1.475, .178, .122, .030), (1.36, .186, .134, .030), (1.18, .164, .126, .030)], (1.02, .176, .140, .032), SHIRT, 13, (0, .03, .07, .12), .016, var=.38)
    level([(1.490, .102, .100, .040), (1.538, .092, .094, .046)], 9, K9, [C1, HN], j=.008, surf='Tinta')      # fazzoletto
    for s in (1, -1):
        sleeve(s, [.110, .17, .25, .300], [.066, .074, .078, .090], SHIRT, 8, .012, caps=(True, False), two=True); sleeve(s, [.20, .27, .334], [.034, .033, .030], GOB, 7, .002); forearm(s, GOB, 1.02); m = mark(); hand(s, s < 0, GOB); nails(s, s < 0, (.10, .085, .050), .022, .006); grow(m, (s*.575, 1.432, .087), 1.18)
    wraps(1, 2, LEATH, .50, .025)
    for s in (1, -1): trousers(s, [(.93, .082, .092, .040), (.82, .094, .098, .048), (.70, .070, .076, .062), (.60, .078, .084, .078), (.46, .070, .076, .076), (.31, .086, .090, .064)], PANT, .09); boot(s, mul(BOOT, 1.1))
    for s in (1, -1):
        S = '.L' if s > 0 else '.R'; level([(.18, .040, .042, .064, .121*s), (.30, .044, .046, .066, .121*s)], 7, BAND, [leg(.2, S)]*2, j=.003)
    patch(-1, .585, .15, .082, .088, .078, (.185, .125, .070)); patch(1, .76, .6, .086, .090, .055, (.05, .045, .040))
    belt(.930, .134, .100, .036, ((-.060, .142, .15), (.055, .145, -.2), (.108, .112, -.6)))
    # zaino basso e gonfio, telo legato sopra
    PK = [(1.00, .120, .075, -.180), (1.05, .190, .120, -.200), (1.20, .218, .145, -.220), (1.38, .212, .145, -.218), (1.50, .185, .125, -.200)]
    level(PK, 9, [(.058, .062, .030), (.045, .048, .024), (.058, .062, .030), (.070, .074, .036)], [back(r[0]) for r in PK], j=.018, var=.35)
    level([(1.49, .215, .150, -.200), (1.56, .225, .155, -.195), (1.63, .165, .115, -.185), (1.665, .070, .055, -.180)], 9, (.085, .088, .044), [C1]*4, j=.020, var=.38, ph=.4)
    straps((-.09, .10), [(1.03, -.318), (1.20, -.370), (1.38, -.370), (1.52, -.356), (1.63, -.295), (1.672, -.21)])
    tube([(-.10, 1.655, -.19), (-.055, 1.735, -.19), (.045, 1.740, -.19), (.095, 1.655, -.19)], .013, C1, LEATH, 5)      # maniglia di corda
    coil((.232, 1.33, -.150), .045, .150, 4, .0115); coil((-.245, 1.18, -.180), .040, .095, 3, .010, back(1.2))
    def cup(c, r, h, w):      # tazza di latta col manico
        level([(c[1]-h, r*.82, r*.82, c[2], c[0]), (c[1], r, r, c[2], c[0])], 8, STEEL, [w]*2, j=.001, caps=(True, False), two=True, var=.3); level([(c[1]-.008, r*1.06, r*1.06, c[2], c[0]), (c[1]+.004, r*1.06, r*1.06, c[2], c[0])], 8, RUST, [w]*2, j=.0, caps=(False, False), two=True)
        tube([add(c, (r, -h*.15, 0)), add(c, (r*1.7, -h*.35, 0)), add(c, (r*1.6, -h*.75, 0)), add(c, (r*.9, -h*.85, 0))], .006, w, STEEL, 4); cyl(c, add(c, (0, .05, 0)), .004, w, LEATH, 3)
    cup((.262, 1.165, -.255), .040, .085, back(1.2)); cup((.250, 1.030, -.200), .046, .080, back(1.1)); cup((-.262, 1.30, -.215), .042, .085, C1)
    level([(1.010, .062, .062, -.330, -.09), (1.035, .076, .076, -.330, -.09), (1.090, .074, .074, -.330, -.09), (1.098, .082, .082, -.330, -.09)], 9, IRON, [back(1.05)]*4, j=.001)      # pentolino
    for c, yw in (((.236, 1.20, -.075), 1.4), ((-.228, 1.42, -.120), 1.5)): clip(c, .040, .020, C1, STEEL, yw)
    # martello
    W = {'Wrist.R': 1.}; G0 = (-.700, 1.404, .087); D = norm((-.50, -.05, .86)); u, v = frame(D); at = lambda t: add(G0, mul(D, t))
    tube([at(-.12), at(.02), at(.20), at(.27)], [.0145, .0125, .0125, .0135], W, LEATH, 6, .001, surf='Attrezzo'); hd = norm(sub((-1, 0, 0), mul(D, dot((-1, 0, 0), D))))
    box(at(.27), .060, .150, .055, W, RUST, ax=(cross(hd, D), hd, D), j=.004, surf='Attrezzo'); box(add(at(.27), mul(hd, .085)), .070, .034, .066, W, STEEL, ax=(cross(hd, D), hd, D), j=.003, surf='Attrezzo'); box(add(at(.27), mul(hd, -.095)), .050, .060, .030, W, STEEL, ax=(cross(hd, D), mul(hd, -1), mul(D, -1)), taper=.35, surf='Attrezzo')
    save('goblin')

def troll():
    """Alto e gobbo: mandibola enorme con le zanne, berretto con gli occhialoni, mantella gialla, scala sullo zaino, bastone uncinato."""
    R.seed(56); PANT = (.045, .043, .045)
    level([(.86, .128, .100, .035), (.95, .138, .104, .035), (1.05, .125, .098, .035), (1.20, .160, .116, .035), (1.34, .200, .130, .030), (1.45, .170, .110, .035), (1.52, .080, .072, .045)], 9, CLOTH)
    m = mark(); neck(1.55, TRO)
    level([(1.548, .040, .040, .098), (1.566, .068, .068, .098), (1.598, .081, .092, .092), (1.630, .077, .094, .086), (1.648, .066, .082, .070), (1.690, .068, .086, .058), (1.722, .071, .092, .056), (1.748, .076, .099, .053), (1.79, .070, .088, .045), (1.83, .035, .045, .040)], 10, [TRO2, TRO, TRO, TRO2, TRO, TRO, TRO2, TRO, TRO], [H]*10, j=.004)
    box((0, 1.6395, .158), .092, .007, .030, H, DARK, var=0); box((0, 1.629, .176), .100, .016, .016, H, mix(TRO, TRO2, .5), j=.003); box((0, 1.6495, .150), .084, .013, .014, H, TRO2, j=.002)      # bocca, labbro di sotto in fuori
    box((0, 1.590, .182), .060, .040, .020, H, TRO, j=.005)      # mento
    for s in (1, -1):
        spike((s*.040, 1.634, .172), (s*.050, 1.690, .184), .0115, H, BONE, 6); spike((s*.017, 1.634, .177), (s*.018, 1.653, .182), .006, H, BONE)
        box((s*.032, 1.710, .127), .036, .022, .014, H, TRO2, j=.001); box((s*.031, 1.711, .1355), .020, .009, .006, H, (.62, .50, .22), var=.03); box((s*.029, 1.711, .1395), .0065, .0085, .003, H, DARK, var=0)
        q = .32*s; box((s*.034, 1.735, .130), .062, .022, .036, H, TRO, ax=((math.cos(q), math.sin(q), 0), (-math.sin(q), math.cos(q), 0), Z), j=.003)      # arcata pesante
        box((s*.020, 1.673, .148), .022, .020, .026, H, TRO2, j=.002); ear((s*.066, 1.695, .035), (s*.180, 1.775, -.030), .080, .018, TRO, TRO2, s)
        tri(*[(s*.062, 1.688, .098), (s*.030, 1.655, .150), (s*.068, 1.645, .115)][::s], H, TRO2, two=True)      # piega della guancia
    box((0, 1.692, .148), .032, .050, .026, H, TRO, j=.003, taper=.65); box((0, 1.674, .164), .036, .026, .026, H, mix(TRO, TRO2, .3), j=.003)      # naso schiacciato
    strands(8, 100, 260, .12, .22, (.022, .018, .016), y=1.745)
    HAT = (.105, .058, .034); level([(1.752, .103, .126, .044), (1.785, .108, .130, .040), (1.828, .086, .104, .034), (1.856, .034, .042, .030)], 10, HAT, [H]*4, j=.005, var=.35); level([(1.768, .110, .133, .043), (1.790, .110, .132, .042)], 11, LEATH, [H]*2, j=.001)
    for s in (1, -1): d = norm((s*.25, .15, 1)); c = (s*.040, 1.784, .160); cyl(c, add(c, mul(d, .032)), .035, H, STEEL, 9); cyl(add(c, mul(d, .0322)), add(c, mul(d, .036)), .026, H, (.30, .32, .27), 9, var=.1)
    grow(m, (0, 1.56, .045), (1.42, 1.32, 1.36)); move(m, (0, -.060, .075))
    # mantella gialla a brandelli
    cape([(1.550, .105, .100, .034), (1.49, .225, .145, .030), (1.38, .300, .190, .026), (1.20, .290, .205, .026), (1.04, .285, .215, .030)], (.86, .300, .240, .034), YEL, 15, (0, .06, .14, .24), .028, a0=26, a1=334, var=.38)
    cape([(1.555, .110, .108, .034), (1.480, .245, .165, .030)], (1.34, .325, .220, .026), mul(YEL, .8), 13, (0, .05, .11), .016, var=.38)
    level([(1.500, .118, .114, .040), (1.552, .104, .106, .046)], 9, K9, [C1, HN], j=.009, surf='Tinta')
    for s in (1, -1): sleeve(s, [.115, .18, .27, .33], [.080, .088, .086, .098], YEL, 8, .014, caps=(True, False), two=True); sleeve(s, [.24, .334, .36], [.046, .042, .044], TRO, 7, .002); forearm(s, TRO, 1.55); m = mark(); hand(s, s < 0, TRO); nails(s, s < 0, (.09, .065, .045), .014, .008); grow(m, (s*.575, 1.432, .087), (1.22, 1.45, 1.42))
    belt(.930, .152, .116, .036, ((.085, .150, -.4), (.120, .122, -.6), (-.095, .148, .3)))
    for s in (1, -1): trousers(s, [(.93, .092, .102, .040), (.82, .098, .104, .050), (.70, .078, .084, .064), (.58, .074, .080, .080), (.44, .070, .076, .076), (.24, .072, .076, .064)], PANT, .06); m = mark(); boot(s, BOOT if s > 0 else mul(BOOT, 1.1)); grow(m, (.121*s, 0, .05), (1.14, 1.05, 1.12))
    # tutore alla gamba destra
    x = -.121; Q = '.R'
    for y in (.75, .66, .40, .27): zc = .062 + (.018 if y < .7 else 0) - (.006 if y < .3 else 0); level([(y, .088, .094, zc, x), (y+.030, .088, .094, zc, x)], 8, LEATH if y > .7 else RUST, [leg(y, Q)]*2, j=.002)
    for d in (-1, 1): tube([(x+d*.092, .77, .060), (x+d*.090, .54, .086)], .013, leg(.7, Q), STEEL, 5); tube([(x+d*.090, .54, .086), (x+d*.080, .14, .062)], .013, leg(.3, Q), STEEL, 5); cyl((x+d*.080, .533, .087), (x+d*.112, .533, .087), .029, leg(.53, Q), RUST, 7)
    box((x, .535, .160), .125, .125, .034, leg(.53, Q), STEEL, j=.006, taper=.8)
    for s in (1, -1): level([(.785, .096, .102, .054, .121*s), (.815, .098, .104, .052, .121*s)], 8, LEATH, [leg(.78, '.L' if s > 0 else '.R')]*2, j=.002)
    # telo nero e scala
    PK = [(.93, .110, .070, -.190), (.98, .185, .120, -.215), (1.18, .215, .150, -.240), (1.42, .222, .158, -.245), (1.62, .215, .155, -.235), (1.78, .180, .125, -.215), (1.86, .080, .060, -.200)]
    level(PK, 9, TARP, [back(r[0]) for r in PK], j=.026, var=.5)
    for s in (1, -1):
        for a, b in (((s*.105, .95, -.400), (s*.105, 1.38, -.435)), ((s*.105, 1.38, -.435), (s*.105, 1.88, -.400))): d = norm(sub(b, a)); box(mix(a, b, .5), .036, .49, .030, C1, RUST, ax=(X, d, cross(X, d)), j=.002, var=.35)
    for k in range(7): y = 1.01 + k*.130; box((0, y, -.412 - .020*(1 - abs(y-1.40)/.45)), .235, .032, .024, C1, RUST if k % 3 else mul(RUST, .7), j=.004, var=.35)
    for y in (1.10, 1.56): level([(y, .226, .212, -.238), (y+.030, .226, .212, -.238)], 10, (.85,)*3, [back(y)]*2, j=.004, surf='Tinta')
    # bastone di tubo arrugginito, uncinato in fondo: sta ritto accanto al corpo, la mano destra ci si appoggia (body.gd)
    W = {'Root': 1.}; p = lambda y, z=.42: (-.30, y, z)
    tube([p(.0), p(.10), p(.55), p(.98)], [.016, .019, .018, .019], W, RUST, 7, .001, surf='Attrezzo', var=.35)
    for y in (.06, .22, .40, .58, .76, .90): cyl(p(y), p(y+.022), .0245, W, mul(RUST, .75), 7, surf='Attrezzo')
    tube([p(.97, .42), p(1.0, .42)], [.022, .015], W, RUST, 6, surf='Attrezzo'); tube([p(.085, .42), p(.135, .48), p(.140, .56), p(.095, .65)], [.022, .019, .013, .002], W, STEEL, 5, surf='Attrezzo')
    save('troll')

def talpa():
    """Basso e largo: pelliccia scura, orecchie tonde, muso rosa coi baffi, visiera d'osso con la fessura, tunica, bidone sulla schiena, artigli."""
    R.seed(71)
    level([(.80, .190, .165, .035), (.95, .228, .195, .045), (1.08, .250, .210, .050), (1.22, .270, .210, .040), (1.36, .285, .195, .020), (1.47, .255, .165, .000), (1.545, .165, .125, -.005), (1.585, .080, .070, .010)], 11, ROBE, j=.014)
    m = mark()
    level([(1.500, .080, .080, .060), (1.545, .104, .104, .060), (1.605, .118, .120, .060), (1.670, .122, .126, .054), (1.735, .112, .118, .046), (1.790, .080, .088, .038), (1.820, .030, .036, .034)], 11, [FUR2, FURC, FURC, FURC, FURC, FURC], [H]*7, j=.005, var=.35)
    # muso
    sn = [((0, 1.648, .130), .072), ((0, 1.636, .190), .056), ((.001, 1.622, .240), .036), ((.001, 1.615, .272), .025)]
    tube([q for q, _ in sn], [r for _, r in sn], H, [FURC, mix(FURC, PINK, .35), mix(FURC, PINK, .8)], 8, .003, var=.3)
    tube([(0, 1.620, .262), (0, 1.622, .285), (0, 1.620, .302)], [.024, .028, .014], H, PINK, 7, .001)
    for s in (1, -1): box((s*.011, 1.618, .3015), .007, .008, .006, H, (.09, .03, .03), var=0)
    box((0, 1.592, .215), .034, .006, .040, H, DARK, var=0)
    for s in (1, -1):      # orecchie tonde, conca rosa
        c = (s*.158, 1.752, .040); d = norm((s*.38, .06, 1)); u, v = frame(d); o = ring(add(c, mul(d, .012)), u, v, .092, .100, 10); q = ring(add(c, mul(d, .004)), u, v, .072, .080, 10); bk = add(c, mul(d, -.024)); mid = add(c, mul(d, -.010))
        for i in range(10):
            k = (i+1) % 10; quad(q[i], q[k], o[k], o[i], H, mul(PINK, .72)); tri(mid, q[i], q[k], H, PINK, var=.3); tri(bk, o[k], o[i], H, FURC)
        for i in range(5): a = R.uniform(-.045, .035); tube([(s*.040, 1.622+a*.3, .235), (s*(.120+R.uniform(0, .03)), 1.625+a, .225), (s*(.175+R.uniform(0, .035)), 1.615+a*1.7, .200)], [.0022, .0018, .0008], H, (.30, .28, .25), 3, var=.1)      # baffi
    for i in range(46):      # ciuffi
        a = R.uniform(0, math.tau); y = R.uniform(1.53, 1.80); 
        if y > 1.58 and math.cos(a) > .55: continue
        r = .118 - max(0, y-1.70)*.45; p = (r*math.sin(a), y, .052 + r*math.cos(a)); q = add(p, (.030*math.sin(a), R.uniform(-.045, .010) if y < 1.74 else .040, .030*math.cos(a))); spike(p, q, .016, H, R.choice((FURC, FUR2, (.090, .085, .085))), 4)
    for i in range(9): a = math.radians(-50 + i*12.5); p = (.085*math.sin(a), 1.545, .060 + .098*math.cos(a)); spike(p, add(p, (.012*math.sin(a), -R.uniform(.05, .10), .016)), .018, H, R.choice((FURC, FUR2)), 4)      # barba
    # visiera d'osso con la fessura
    L = [math.radians(-62 + i*124/8) for i in range(9)]; V = lambda a, y, k: ((.131+k)*math.sin(a), y, .054 + (.136+k)*math.cos(a))
    for i in range(8):
        a, b = L[i], L[i+1]; h = .031 if 1 <= i <= 6 else .022
        for y0, y1, c in ((1.692-h, 1.686, BONE), (1.686, 1.699, DARK) if 1 <= i <= 6 else (1.686, 1.699, BONE), (1.699, 1.692+h, BONE)):
            k = .004 if c == DARK else .012; quad(V(a, y0, k), V(b, y0, k), V(b, y1, k), V(a, y1, k), H, c, var=0 if c == DARK else .22)
        quad(V(a, 1.692+h, .012), V(b, 1.692+h, .012), V(b, 1.692+h, -.012), V(a, 1.692+h, -.012), H, BONE); quad(V(b, 1.692-h, .012), V(a, 1.692-h, .012), V(a, 1.692-h, -.012), V(b, 1.692-h, -.012), H, BONE)
    level([(1.683, .126, .130, .053), (1.701, .125, .129, .053)], 12, LEATH, [H]*2, j=.001, caps=(False, False))
    grow(m, (0, 1.54, .04), 1.16); move(m, (0, -.055, .070))
    # tunica lunga, spallacci
    cape([(1.10, .256, .216, .048), (.92, .250, .216, .048), (.72, .262, .232, .050), (.52, .282, .250, .052)], (.34, .300, .268, .054), ROBE, 16, (0, .03, .07), .016, var=.36)
    cape([(1.560, .130, .118, .012), (1.480, .290, .190, .004)], (1.33, .350, .232, .006), (.098, .032, .027), 14, (0, .03, .07), .016, var=.36)
    for x, y, z, c in ((-.105, .66, .272, (.205, .125, .065)),): box((x, y, z), .120, .115, .012, skirt(y, -.4), c, ax=((.97, .22, 0), (-.22, .97, 0), Z), j=.010)
    level([(1.505, .150, .140, .020), (1.560, .125, .125, .030)], 9, K9, [C1, C1], j=.010, surf='Tinta')
    for s in (1, -1):
        sleeve(s, [.10, .17, .26, .334, .400], [.115, .122, .108, .100, .098], ROBE, 8, .012); wraps(s, 5, BAND, .395, .078)
        sleeve(s, [.545, .575, .600], [.060, .064, .050], FURC, 8, .004, var=.4)
        m = mark(); hand(s, s < 0, (.115, .072, .056)); nails(s, s < 0, (.045, .038, .032), .058, .0105); grow(m, (s*.575, 1.432, .087), (1.28, 1.75, 1.72))
        for i in range(12): a = R.uniform(0, math.tau); p = add(ap(s, .600), (s*R.uniform(-.03, .06), .044*math.cos(a), .058*math.sin(a))); spike(p, add(p, (s*.045, .016*math.cos(a), .018*math.sin(a))), .013, armw(s)[4], R.choice((FURC, FUR2)), 4)
    for s in (1, -1): trousers(s, [(.90, .110, .120, .040), (.70, .108, .114, .060), (.45, .104, .110, .074), (.22, .112, .116, .062)], (.040, .038, .042), .04); m = mark(); boot(s, mul(BOOT, 1.05)); grow(m, (.121*s, 0, .05), (1.40, 1.05, 1.18))
    # cinture incrociate, moschettoni, lanterna accesa sul fianco
    level([(.925, .256, .222, .048), (.972, .256, .222, .048)], 12, LEATH, [spine(.95)]*2, j=.003); box((.02, .948, .272), .062, .056, .014, spine(.95), STEEL)
    pts = [(-.205, 1.500, .100), (-.150, 1.36, .215), (-.040, 1.21, .262), (.090, 1.07, .262), (.190, .965, .200)]
    for a, b in zip(pts, pts[1:]): d = norm(sub(b, a)); o = norm((mix(a, b, .5)[0]*.6, 0, 1)); box(mix(a, b, .5), .046, math.sqrt(dot(sub(b, a), sub(b, a)))+.014, .014, spine((a[1]+b[1])/2), LEATH, ax=(norm(cross(d, o)), d, norm(cross(norm(cross(d, o)), d))))
    clip((-.135, 1.255, .245), .055, .028, spine(1.25), STEEL, .3); clip((-.110, .890, .265), .052, .026, spine(.95), STEEL, .2)
    W = {'Body': .75, 'UpperLeg.L': .25}; c = (.135, .800, .315); L_ = lambda y, x=0., z=0.: (c[0]+x, y, c[2]+z)
    clip(L_(.915), .040, .022, W, STEEL, 0); tube([L_(.872, -.036), L_(.900), L_(.872, .036)], .006, W, STEEL, 4)
    for y, r in ((.690, .050), (.706, .054), (.842, .054), (.856, .044), (.868, .026)): cyl(L_(y), L_(y+.014), r, W, RUST, 8)
    for i in range(6): q = math.tau*i/6; cyl(L_(.715, .046*math.cos(q), .046*math.sin(q)), L_(.845, .046*math.cos(q), .046*math.sin(q)), .0050, W, RUST, 4)
    cyl(L_(.775), L_(.785), .049, W, RUST, 8); tube([L_(.722), L_(.750), L_(.800), L_(.836)], [.020, .034, .032, .016], W, (1, .60, .20), 7, surf='Luce', var=.05)
    # bidone con le cinghie
    TN = [(1.02, .120, -.300), (1.05, .158, -.300), (1.60, .162, -.310), (1.68, .130, -.310), (1.72, .060, -.310)]
    level([(y, r, r, z, .015) for y, r, z in TN], 12, [IRON, IRON, mul(IRON, 1.25), IRON], [back(r[0]) for r in TN], j=.003, var=.32)
    for y in (1.14, 1.36, 1.55): level([(y, .168, .168, -.306, .015), (y+.034, .168, .168, -.306, .015)], 12, RUST if y != 1.36 else LEATH, [back(y)]*2, j=.002)
    straps((-.075, .105), [(1.05, -.462), (1.30, -.470), (1.60, -.474), (1.70, -.420), (1.735, -.31)]); tube([(-.075, 1.720, -.31), (-.045, 1.775, -.31), (.075, 1.775, -.31), (.105, 1.720, -.31)], .012, C1, STEEL, 5)
    for s in (1, -1): tube([(s*.150, 1.575, -.130), (s*.175, 1.560, .030), (s*.180, 1.455, .165), (s*.200, 1.30, .175)], .020, C1, LEATH, 5)
    save('talpa')

for f in (umano, goblin, troll, talpa):
    if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]: f()
