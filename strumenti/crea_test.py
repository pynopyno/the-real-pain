"""TEST: esploratore curvo a facce piatte, dal primo a sinistra del disegno del committente. Uso: python strumenti/crea_test.py"""
from forme import *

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

save('test')
