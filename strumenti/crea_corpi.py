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

def ear(a,b,w,t,col,inn,s,up=Y):
    d=norm(sub(b,a)); v=norm(sub(up,mul(d,dot(up,d)))); f=norm(cross(v,d))
    if f[2]<0:f=mul(f,-1.)
    def P(u,h,z):return add(mix(a,b,u),add(mul(v,w*h),mul(f,t*z)))
    samples=[(0,.27),(.17,.55),(.39,.50),(.69,.26),(1.,0),(.66,-.16),(.38,-.35),(.19,-.46),(0,-.27)]
    border=[P(u,h,0) for u,h in samples]
    edge=[P(.32+(u-.32)*.87,h*.74,.37) for u,h in samples]
    for j in range(len(border)):
        k=(j+1)%len(border)
        quad(border[j],border[k],edge[k],edge[j],H,col,two=True)
        tri(edge[j],edge[k],P(.29,.06,-.54),H,inn,two=True)
        tri(border[k],border[j],P(.29,.06,-.83),H,col,two=True)
    tube(border,[.009,.008,.007,.004,.001,.004,.006,.008,.009],H,col,6)
    tube([P(.1,-.28,.14),P(.19,-.12,.20),P(.30,.12,.19),P(.54,.17,.22)],[.005,.006,.004,.001],H,mix(col,inn,.3))

def sculpt_face(kind):
    # Profilo del cranio. La sezione anteriore modella zigomi, orbite, arcata e labbra.
    troll=kind==2; gob=kind==1
    skin,shadow=[(SKIN,SKIN2),(GOB,GOB2),(TRO,TRO2)][kind]
    rows=[(1.560,.016,.119,.086),(1.569,.031,.132,.049),(1.583,.042,.137,.021),(1.598,.046,.135,.007),
          (1.608,.049,.131,.003),(1.621,.050,.137,-.003),(1.633,.050,.138,-.008),(1.648,.053,.136,-.016),
          (1.663,.058,.134,-.026),(1.679,.064,.136,-.032),(1.690,.068,.135,-.034),(1.702,.068,.132,-.036),
          (1.711,.069,.131,-.036),(1.720,.070,.137,-.038),(1.729,.072,.144,-.041),(1.742,.074,.144,-.042),
          (1.76,.075,.142,-.047),(1.787,.070,.134,-.043),(1.81,.060,.111,-.032),(1.834,.019,.070,.009)]
    if troll:
        rows[:9]=[(1.541,.027,.141,.064),(1.554,.050,.170,.043),(1.567,.069,.182,.027),
        (1.585,.078,.188,.014),(1.605,.081,.183,.002),(1.622,.080,.179,.002),(1.633,.078,.176,-.008),
        (1.641,.073,.162,-.012),(1.653,.070,.154,-.017),(1.667,.070,.148,-.024)]
    def gauss(x,c,r):return math.exp(-((x-c)/r)**2)
    # Il naso umano è continuo con la pelle, anche alla radice e intorno alle narici.
    if kind==0:
        rows[8:9]=[(1.655,.055,.135,-.020),(1.660,.057,.134,-.024),(1.663,.058,.134,-.026),
            (1.667,.060,.134,-.028),(1.672,.062,.135,-.030)]
    rings=[]; colors=[]
    for y,width,front,back_ in rows:
        if gob and y<1.67:width*=.86
        row=[]
        for i in range(64):
            ang=math.tau*i/64; ca=math.cos(ang)
            x=width*math.sin(ang)
            z=(front+back_)*.5+(front-back_)*.5*ca
            if ca>0:
                xx=abs(x)
                if kind==0:
                    z+=(.032*gauss(y,1.671,.010)+.022*gauss(y,1.689,.027))*gauss(xx,0,.013)
                    z+=.025*gauss(xx,.014,.0068)*gauss(y,1.666,.0075)
                z+=.013*gauss(xx,.042,.019)*gauss(y,1.682,.014)
                z-=.010*gauss(xx,.032,.016)*gauss(y,1.709,.011)
                z-=.006*gauss(xx,.040,.012)*gauss(y,1.648,.018)
                z+=.008*gauss(xx,.016,.015)*gauss(y,1.625,.015)
                z+=.004*gauss(xx,.024,.021)*gauss(y,1.729,.009)
            row.append((x,y,z))
        rings.append(row)
        colors.append(mix(skin,shadow,.19+.44*gauss(y,1.703,.012)+.23*gauss(y,1.605,.014)))
    loft(rings,[H]*len(rows),colors,var=.035)
    for side in (-1,1):
        cx=side*.032; cy=1.709; cz=.127 if not troll else .136
        def arc(u,h=0,z=0):return (cx+side*u*.016,cy+.003*u+h,cz-.007*u+z)
        oval(arc(0,-.002,.000),(.020,.011,.010),shadow,H)
        oval(arc(0,0,.005),(.014,.007,.009),(.46,.395,.274),H)
        iris=(.23,.135,.030) if gob or troll else (.06,.054,.032)
        oval(arc(-.065,0,.013),(.0058,.006,.0025),iris,H)
        oval(arc(-.07,0,.0152),(.003,.0045,.0013),DARK,H)
        oval(arc(-.13,.002,.0165),(.0009,.0009,.0005),(.85,.76,.53),H,7,4)
        for upper in [-1,1]:
            path=[arc(u,upper*(.001+.0048*(1-u*u)),.006+.006*(1-u*u)) for u in [-1,-.7,-.32,0,.32,.7,1]]
            tube(path,[.001,.002,.0025,.0029,.003,.002,.001],H,mix(skin,shadow,.52),5)
        ridge=[arc(u,.012+.0037*math.cos(u*2)+u*.002,.002) for u in [-1.4,-1.,-.6,0,.6,1.1,1.6]]
        tube(ridge,[.005,.008,.010,.012,.010,.009,.003] if troll else [.003,.005,.006,.007,.006,.005,.002],H,skin,7)
        tube([add(p,(0,.001,.010 if troll else .005)) for p in ridge],[.001,.0035,.004,.0045,.0035,.002,.0004],H,HAIR,5)
        if kind==0:
            oval((side*.012,1.662,.157),(.004,.002,.003),mul(shadow,.22),H)
        if troll:
            oval((side*.014,1.665,.158),(.010,.008,.019),mix(skin,shadow,.32),H)
            oval((side*.013,1.662,.175),(.0046,.0023,.002),mul(shadow,.22),H)
        if kind==0:
            oval((side*.069,1.687,.049),(.014,.027,.017),skin,H)
            oval((side*.079,1.687,.053),(.005,.017,.010),shadow,H)
    if troll:
        nose=[(1.657,.006,.016,.147),(1.662,.010,.024,.151),(1.669,.013,.028,.154),(1.679,.012,.025,.148),(1.696,.010,.018,.141),(1.715,.009,.015,.136),(1.731,.010,.008,.135)]
        nose=[(y,w*1.6,d*1.17,z+.008) for y,w,d,z in nose]
        level(nose,9,mix(skin,shadow,.18),[H]*len(nose),j=0,var=.05)
    y=.0+ (1.640 if troll else 1.623)
    width=.049 if troll else .026
    lip=.173 if troll else .140
    for offset,depth,r,tone in [(0,.001,.0023,DARK),(-.005,0,.0048,mix(skin,shadow,.61)),(.004,-.001,.0036,shadow)]:
        path=[(width*u,y+offset-.003*u*u+.0015*u,lip+depth-(.023 if troll else (.017 if gob else .012))*u*u) for u in [-1,-.74,-.45,-.20,0,.20,.45,.74,1]]
        tube(path,[r*q*(1.46 if troll else 1.) for q in [.30,.66,.85,1,.91,1,.85,.66,.30]],H,tone,6,var=.04)
    if kind==0:
        # Barba corta allungata al mento, baffi e pieghe naso-labiali.
        for side in [-1,1]:
            tube([(side*.003,1.636,.136),(side*.012,1.634,.139),(side*.024,1.630,.131),(side*.031,1.617,.125)],[.002,.005,.004,.0005],H,mul(HAIR,2.),6)
        for i in range(92):
            angle=R.uniform(-1.51,1.51); s=math.sin(angle); c=math.cos(angle)
            h=1.602+.030*s*s+R.uniform(-.005,.006)
            p=(.048*s,h,.062+.067*c)
            root=(.051*s,h-.008,.064+.071*c)
            tip=(.046*s,h-.015-.037*c*c+R.uniform(-.006,.005),.070+.061*c+R.uniform(-.004,.003))
            tube([p,root,tip],[.003,.0036,.00025],H,mul(HAIR,R.uniform(1.2,3.8)),4)
    if troll:
        for side in [-1,1]:
            tube([(side*.041,1.627,.166),(side*.046,1.646,.181),(side*.048,1.669,.186),(side*.043,1.690,.179)],[.011,.0105,.0067,.0009],H,BONE,9)
            spike((side*.018,1.634,.179),(side*.019,1.653,.184),.0058,H,BONE,6)
            ear((side*.065,1.695,.035),(side*.173,1.756,-.012),.075,.017,skin,shadow,side)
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
    N = 28; rows = []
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
    sculpt_face(0)
    for i in range(25):      # ciocche sotto il casco
        a = math.radians(62 + i * 236 / 24); c = (math.sin(a) * .076, 1.755, .045 + math.cos(a) * .096); l = R.uniform(.15, .29) * (1 if 2 < i < 10 else .85)
        e = (c[0] * R.uniform(1.0, 1.25), 1.755 - l, c[2] + R.uniform(-.02, .02)); m = jit(mix(c, e, .5), .008)
        tube([c, m, e], [.012, .008, .001], [H, H, {'Head': .7, 'Neck': .3}], HAIR, 4, caps=(False, False), var=.5)
    # elmetto con falda e lampada
    level([(1.738, .128, .158, .046), (1.752, .124, .152, .046), (1.768, .100, .124, .044), (1.815, .096, .116, .040), (1.858, .070, .084, .036), (1.882, .026, .032, .034)], 11, [LEATH, OLIVE, OLIVE, OLIVE, OLIVE], [H] * 6, j=.004)
    level([(1.772, .103, .128, .044), (1.790, .103, .126, .043)], 11, LEATH, [H] * 2, j=.001)
    L = (-.030, 1.812, .150); LD = norm((-.12, .08, 1)); u, v = frame(LD)
    tube([L, add(L, mul(LD, .028)), add(L, mul(LD, .045))], [.030, .038, .040], H, STEEL, 9, ph=.2)
    f = ring(add(L, mul(LD, .0465)), u, v, .031, .031, 9)
    for i in range(9): tri(add(L, mul(LD, .052)), f[i], f[(i + 1) % 9], H, (1, .62, .22), surf='Luce', var=.05)

    for i in range(12):
        a=math.tau*i/12
        oval((.103*math.sin(a),1.781,.043+.128*math.cos(a)),(.004,.004,.004),STEEL,H,n=8,lat=4)
    for off,r,h,c in [(.038,.041,.004,DARK),(.043,.040,.003,STEEL)]:
        cyl(add(L,mul(LD,off)),add(L,mul(LD,off+h)),r,H,c,16)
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
    m = mark(); neck(1., GOB); sculpt_face(1)
    # naso lungo e aguzzo, un po' in giu'
    n0 = [(0, 1.722, .132), (0, 1.700, .165), (.002, 1.678, .193), (.003,1.654,.213),(.004,1.639,.221),(.005,1.624,.224)]
    tube(n0, [.014,.018,.016,.012,.008,.001], H, mix(GOB, GOB2, .25), 6, .001, ph=.5, var=.25)
    for s in (1, -1):
        oval((s*.014,1.681,.155),(.012,.012,.029),mix(GOB,GOB2,.58),H)
        oval((s*.019,1.678,.175),(.005,.003,.004),mul(GOB2,.29),H)
        ear((s*.066, 1.695, .040), (s*.242, 1.764, -.015), .078, .016, GOB, GOB2, s)
    spike((-.016, 1.622, .136), (-.017, 1.640, .143), .006, H, BONE); strands(9, 95, 265, .13, .25, y=1.74, out_=1.05)
    # berretto a spicchi, visiera corta, cade all'indietro
    level([(1.742, .100, .122, .046), (1.768, .108, .130, .040), (1.812, .108, .128, .022), (1.850, .078, .094, -.004), (1.868, .030, .040, -.024)], 9, (.075, .082, .036), [H]*5, j=.009, var=.35)
    level([(1.738, .102, .124, .046), (1.758, .104, .126, .045)], 10, (.050, .052, .026), [H]*2, j=.001)
    def brim(u):
        z=.228-.076*u*u
        h=1.750-.018*u*u
        return [(.094*u,h-.001,.111),(.094*u,h-.012,z-.006),(.094*u,h-.008,z),(.094*u,h-.005,z-.005),(.094*u,h+.008,.111)]
    loft([brim(1-i/10) for i in range(21)], [H]*21,(.075,.082,.036),var=.07)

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
    sculpt_face(2)
    strands(8, 100, 260, .12, .22, (.022, .018, .016), y=1.745)
    HAT = (.105, .058, .034); level([(1.752, .103, .126, .044), (1.785, .108, .130, .040), (1.828, .086, .104, .034), (1.856, .034, .042, .030)], 10, HAT, [H]*4, j=.005, var=.35); level([(1.768, .110, .133, .043), (1.790, .110, .132, .042)], 11, LEATH, [H]*2, j=.001)
    for s in (1, -1): d = norm((s*.25, .15, 1)); c = (s*.040, 1.784, .160); cyl(c, add(c, mul(d, .032)), .035, H, STEEL, 9); cyl(add(c, mul(d, .0322)), add(c, mul(d, .036)), .026, H, (.046,.070,.066), 14, var=.04); cyl(add(c,mul(d,.036)),add(c,mul(d,.037)),.019,H,(.087,.115,.104),16)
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
    for s in (1,-1):
        oval((s*.011,1.618,.3015),(.004,.006,.0035),(.055,.016,.015),H)
        oval((s*.025,1.615,.229),(.025,.022,.035),mix(FURC,PINK,.46),H)
    box((0, 1.592, .215), .034, .006, .040, H, DARK, var=0)
    for s in (1, -1):      # orecchie tonde, conca rosa
        c=(s*.150,1.749,.036); d=norm((s*.38,.06,1)); u,v=frame(d)
        prof=[(-.026,.018),(-.017,.072),(-.004,.093),(.011,.096),(.022,.086),(.023,.078),(.014,.068),(.004,.064),(-.005,.046),(-.011,.004)]
        bowl=[ring(add(c,mul(d,z)),u,v,r*.93,r*1.05,28) for z,r in prof]
        loft(bowl,[H]*len(prof),[FURC,FURC,FURC,mix(PINK,FURC,.64),mix(PINK,FURC,.4),mul(PINK,.73),PINK,mul(PINK,.72),mul(PINK,.47)])
        tube([add(c,add(mul(u,s*x),mul(v,y))) for x,y in [(-.046,-.06),(-.017,-.042),(.019,-.02),(.027,.01),(.011,.041)]],[.005,.009,.007,.006,.001],H,mix(PINK,FURC,.4))
        for i in range(5): a = R.uniform(-.045, .035); tube([(s*.040, 1.622+a*.3, .235), (s*(.120+R.uniform(0, .03)), 1.625+a, .225), (s*(.175+R.uniform(0, .035)), 1.615+a*1.7, .200)], [.0022, .0018, .0008], H, (.30, .28, .25), 3, var=.1)      # baffi
    for i in range(46):      # ciuffi
        a = R.uniform(0, math.tau); y = R.uniform(1.53, 1.80); 
        if y > 1.58 and math.cos(a) > .55: continue
        r = .118 - max(0, y-1.70)*.45; p = (r*math.sin(a), y, .052 + r*math.cos(a)); q = add(p, (.030*math.sin(a), R.uniform(-.045, .010) if y < 1.74 else .040, .030*math.cos(a))); spike(p, q, .016, H, R.choice((FURC, FUR2, (.090, .085, .085))), 4)
    for i in range(9): a = math.radians(-50 + i*12.5); p = (.085*math.sin(a), 1.545, .060 + .098*math.cos(a)); spike(p, add(p, (.012*math.sin(a), -R.uniform(.05, .10), .016)), .018, H, R.choice((FURC, FUR2)), 4)      # barba
    # visiera d'osso con la fessura
    L = [math.radians(-62 + i*124/24) for i in range(25)]; V = lambda a, y, k: ((.131+k)*math.sin(a), y, .054 + (.136+k)*math.cos(a))
    for i in range(24):
        a, b = L[i], L[i+1]; h = .031 if 3 <= i <= 20 else .022
        for y0, y1, c in ((1.692-h, 1.686, BONE), (1.686, 1.699, DARK) if 3 <= i <= 20 else (1.686, 1.699, BONE), (1.699, 1.692+h, BONE)):
            k = .004 if c == DARK else .012; quad(V(a, y0, k), V(b, y0, k), V(b, y1, k), V(a, y1, k), H, c, var=0 if c == DARK else .22)
        quad(V(a, 1.692+h, .012), V(b, 1.692+h, .012), V(b, 1.692+h, -.012), V(a, 1.692+h, -.012), H, BONE); quad(V(b, 1.692-h, .012), V(a, 1.692-h, .012), V(a, 1.692-h, -.012), V(b, 1.692-h, -.012), H, BONE)
    level([(1.683, .126, .130, .053), (1.701, .125, .129, .053)], 12, LEATH, [H]*2, j=.001, caps=(False, False))
    for sign in (-1,1):
        for angle in (.25,.66,.94):
            oval(V(angle*sign,1.709,.011),(.0045,.0045,.004),STEEL,H,n=8,lat=4)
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
