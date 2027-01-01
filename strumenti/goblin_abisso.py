"""Esploratore Goblin. Coordinate in metri nella posa di riposo di Quaternius."""
from forme import *
from crea_corpi import ear, C1, GOB, GOB2

GIACCA=(.046,.050,.029)
PANT=(.065,.047,.034)
TELA=(.082,.083,.045)
MARRONE=(.100,.055,.028)
CUOIO=(.052,.030,.018)
VINO=(.122,.023,.014)
BRONZO=(.245,.143,.055)
FERRO=(.158,.148,.137)
PUNTO=(.32,.224,.128)


def nastro(percorso, larghezza, colore=CUOIO, w=None, verso=Z, bordo=True, dorsale=False, asse_x=False, **kw):
    """Fettuccia continua a sezione piatta. I vertici di ogni sezione hanno pesi comuni."""
    sezioni=[]
    for j,p in enumerate(percorso):
        d=norm(sub(percorso[min(j+1,len(percorso)-1)],percorso[max(0,j-1)]))
        u=norm(sub(X,mul(d,d[0]))) if dorsale else norm(sub(mul(X,-1.),mul(d,-d[0]))) if asse_x else norm(cross(verso,d))
        n=norm(cross(d,u))
        sezioni.append([add(p,add(mul(u,t*larghezza),mul(n,v))) for t,v in
                       [(-.5,-.005),(.5,-.005),(.5,.004),(.42,.007),(-.42,.007),(-.5,.004)]])
    pesi=[w or (back(p[1]) if dorsale else spine(p[1])) for p in percorso]
    loft(sezioni,pesi,colore,**kw)
    if bordo:
        for i in [3,4]:
            tube([s[i] for s in sezioni],.00145,pesi,mul(colore,1.55),3,caps=(False,False))


def fibbia(x,y,z,lar,w,verso=1):
    for k in (-1,1):
        box((x+k*lar*.53,y,z),.006,.035,.008,w,FERRO)
        box((x,y+.016*k,z),lar+.004,.007,.008,w,STEEL)
    box((x,y,z-.003*verso),lar-.002,.027,.005,w,CUOIO)
    box((x,y-.006,z+.003*verso),.004,.022,.005,w,BRONZO)


def volto():
    # Un solo profilo per labbra, mandibola e zigomi. La bocca emerge dalla
    # pelle, così le due labbra restano visibili anche in luce radente.
    righe=[(1.560,.016,.119,.086),(1.569,.031,.132,.049),(1.583,.039,.137,.021),
           (1.598,.042,.135,.007),(1.608,.044,.131,.003),(1.615,.045,.134,-.002),
           (1.619,.045,.139,-.003),(1.623,.046,.138,-.004),(1.627,.046,.140,-.006),
           (1.633,.046,.137,-.008),(1.648,.047,.136,-.016),(1.663,.052,.134,-.026),
           (1.679,.064,.136,-.032),(1.690,.068,.135,-.034),(1.702,.068,.132,-.036),
           (1.711,.069,.131,-.036),(1.720,.070,.137,-.038),(1.729,.072,.144,-.041),
           (1.742,.074,.144,-.042),(1.76,.075,.142,-.047),(1.787,.070,.134,-.043),
           (1.81,.060,.111,-.032),(1.834,.019,.070,.009)]
    def g(x,c,w): return math.exp(-((x-c)/w)**2)
    def solco(x): return -.0016*(x/.026)**2+.0008*x/.026
    def profilo(y,b,f,r,x,coseno):
        z=.5*(f+r+(f-r)*coseno)
        if coseno>0:
            a=abs(x)
            z+=.013*g(a,.042,.019)*g(y,1.682,.014)-.010*g(a,.032,.016)*g(y,1.709,.011)
            z-=.006*g(a,.040,.012)*g(y,1.648,.018)
            z+=.004*g(a,.024,.021)*g(y,1.729,.009)
            z+=.003*g(a,.011,.014)*g(y,1.624,.012)
            y+=solco(x)*g(a,0,.033)*g(y,1.623,.013)
        return (x,y,z)
    anelli=[]; tinte=[]
    for y,b,f,r in righe:
        anelli.append([profilo(y,b,f,r,b*math.sin(math.tau*i/64),math.cos(math.tau*i/64)) for i in range(64)])
        tinte.append(mix(GOB,GOB2,.19+.44*g(y,1.703,.012)+.23*g(y,1.605,.014)))
    loft(anelli,[H]*len(anelli),tinte,var=.035)
    for s in (-1,1):
        def occhio(u,y=0,z=0): return (s*(.032+.016*u),1.709+.001*u+y,.127-.005*u+z)
        oval(occhio(0,-.002),(.019,.010,.009),GOB2,H)
        oval(occhio(0,0,.005),(.014,.006,.008),(.322,.298,.205),H)
        oval(occhio(.055,.0002,.0123),(.0059,.0057,.0025),(.119,.074,.020),H)
        oval(occhio(.057,.0002,.0142),(.0037,.0042,.0014),DARK,H)
        oval(occhio(.057-.13*s,.0019,.0152),(.0009,.0009,.0006),(.85,.76,.53),H,7,4)
        for k in (-1,1):
            palpebra=[occhio(u,k*(.001+.0035*(1-u*u))-.0002,.005+.0082*(1-u*u))
                      for u in (-1.,-.7,-.32,0,.32,.7,1.)]
            tube(palpebra,[.001,.002,.0025,.0029,.003,.002,.001],H,mix(GOB,GOB2,.52),5)
        arco=[occhio(u,.012+.0024*math.cos(u*2)+u*.0005,.003) for u in (-1.4,-1.,-.6,0,.6,1.1,1.6)]
        tube(arco,[.002,.004,.005,.006,.005,.004,.002],H,GOB,7)
        tube([add(p,(0,.001,.005)) for p in arco],[.0007,.002,.0028,.003,.0025,.0018,.0004],H,(.039,.034,.022),5)
    for off,dz,r,col in ((0,.0013,.0013,(.031,.020,.013)),(-.004,.0002,.0033,(.133,.116,.063)),
                         (.0037,.0004,.0028,(.111,.098,.050))):
        line=[]
        for i in range(-8,9):
            x=.026*i/8
            p=profilo(1.623,.046,.138,-.004,x,math.sqrt(1-(x/.046)**2))
            line.append(add(p,(0,off,dz+.0007)))
        tube(line,[r*(1-.91*(i/8)**2) for i in range(-8,9)],H,col,6,var=.035)


def testa():
    neck(1.11,GOB)
    inizio=mark()
    volto()
    # Il ponte del naso prosegue fra le orbite, la punta ricade appena sopra il labbro.
    naso=[(1.638,.0018,.004,.191),(1.642,.006,.013,.184),(1.650,.010,.030,.165),
          (1.661,.014,.032,.157),(1.673,.014,.029,.152),(1.693,.011,.022,.144),
          (1.710,.010,.015,.136),(1.727,.009,.009,.132)]
    level(naso,10,mix(GOB,GOB2,.19),[H]*len(naso),j=.0004,var=.045)
    for s in [-1,1]:
        oval((s*.014,1.662,.147),(.012,.0095,.024),mix(GOB,GOB2,.36),H)
        oval((s*.015,1.658,.165),(.005,.0028,.0042),mul(GOB2,.22),H,8,5)
        # Rughe d'espressione e zigomo scavato.
        tube([(s*.020,1.662,.146),(s*.026,1.652,.131),(s*.031,1.635,.121),(s*.030,1.621,.118)],
             [.002,.003,.002,.0004],H,mix(GOB,GOB2,.54),4)
        tube([(s*.021,1.700,.135),(s*.034,1.698,.130),(s*.047,1.702,.116)],
             [.0007,.002,.0004],H,GOB2,4)
        ear((s*.064,1.692,.046),(s*.163,1.767,.011),.062,.014,GOB,mix(GOB2,(.18,.076,.044),.48),s)
        tube([(s*.073,1.685,.051),(s*.090,1.697,.054),(s*.101,1.716,.046),(s*.137,1.744,.035)],
             [.004,.005,.003,.0006],H,mix(GOB,GOB2,.38),5)
    strands(15,107,253,.068,.134,col=(.033,.026,.015),r=.010,y=1.756)
    # Berretto corto, pannelli cuciti, falda curvata e lampada laterale.
    prof=[(1.739,.080,.102,.049),(1.755,.088,.109,.047),(1.782,.091,.115,.045),
          (1.823,.076,.094,.037),(1.847,.046,.062,.032),(1.855,.013,.019,.027)]
    level(prof,13,TELA,[H]*6,j=.004,var=.18)
    level([(1.738,.085,.108,.050),(1.753,.089,.111,.048)],11,mul(TELA,.60),[H,H],j=.001)
    for i in range(6):
        a=math.tau*(i+.48)/6
        tube([(math.sin(a)*rx*1.012,y,zc+math.cos(a)*rz*1.012) for y,rx,rz,zc in prof[1:]],.002,H,mul(TELA,1.7),3)
    oval((0,1.855,.027),(.013,.006,.013),MARRONE,H,9,4)
    def visiera(u):
        z=.190-.059*u*u
        h=1.749-.016*u*u
        return [(.078*u,h-.001,.111),(.078*u,h-.014,z-.006),(.078*u,h-.010,z),(.078*u,h-.007,z-.005),(.078*u,h+.008,.111)]
    loft([visiera(1-i/12) for i in range(25)],[H]*25,TELA,var=.08)
    c=(.078,1.772,.108)
    d=norm((.41,-.04,1.))
    v=Y
    u=norm(cross(v,d))
    def ottone(t):
        return add(c,mul(d,t))
    tube([ottone(t) for t in [-.042,-.030,.002,.010,.017,.024]],
         [.017,.025,.031,.034,.034,.031],H,[CUOIO,BRONZO,FERRO,BRONZO,CUOIO],11)
    tube([ottone(.022),ottone(.026),ottone(.029)],[.027,.026,.016],H,(1.,.56,.19),9,surf='Luce')
    for a,b in [(u,v),(v,u)]:
        for j in [-1,1]:
            tube([add(ottone(.024+.010*(1-t*t)),add(mul(b,.010*j),mul(a,t*.030)))
                  for t in [-1.,-.64,0.,.64,1.]],.0019,H,BRONZO,3)
    grow(inizio,(0,1.57,.045),(1.08,1.02,1.035))
    move(inizio,(0,-.013,.014))


def torso():
    # Giacca in tela pesante, con tasche a soffietto sotto gli spallacci.
    level([(.829,.164,.104,.038),(.858,.177,.115,.038),(.948,.156,.110,.038),
           (1.002,.155,.100,.038),(1.035,.166,.113,.039),(1.079,.148,.106,.039),
           (1.166,.149,.112,.040),(1.258,.163,.118,.043),(1.365,.179,.119,.042),
           (1.454,.161,.102,.043),(1.498,.092,.084,.043),(1.520,.057,.063,.044)],
          12,GIACCA,j=.008,var=.23)
    nastro([(0,.981,.145),(0,1.035,.153),(0,1.079,.148),(0,1.166,.154),
            (0,1.258,.164),(0,1.365,.164),(0,1.442,.151)],.026,mul(GIACCA,.78))
    for y,z in [(1.067,.157),(1.156,.161),(1.246,.171),(1.336,.171)]:
        cyl((0,y,z),(0,y,z+.004),.007,spine(y),BRONZO,5)
    for s in [-1,1]:
        q=.36*s
        e=(math.cos(q),0,-math.sin(q)); f=(math.sin(q),0,math.cos(q))
        box((s*.067,1.254,.149),.081,.096,.021,spine(1.254),GIACCA,ax=(e,Y,f),j=.004)
        box((s*.067,1.289,.156),.086,.034,.016,spine(1.289),mul(GIACCA,1.4),ax=(e,Y,f))
        # La fascia gira sopra la spalla e rientra allo zaino.
        nastro([(s*x,y,z) for x,y,z in [(.156,.985,.083),(.143,1.073,.110),(.127,1.184,.130),
                (.120,1.304,.144),(.127,1.395,.142),(.120,1.443,.121),(.111,1.464,.087),
                (.112,1.474,.027),(.125,1.455,-.036),(.125,1.414,-.151)]],
               .043,MARRONE,verso=Z,asse_x=True)
        fibbia(.12*s,1.342,.153,.045,spine(1.342))
        nastro([(s*.122,1.334,.154),(s*.124,1.289,.159),(s*.131,1.225,.158)],.027,MARRONE)
    # Fazzoletto vinaccia con bordo nel colore della squadra.
    cols=[mul(VINO,.65),VINO,mul(VINO,.85),VINO,mul(VINO,1.14)]
    prof=[(1.391,.044,.036,.122,.021),(1.452,.096,.086,.090,.004),
          (1.492,.116,.113,.053,0.),(1.507,.099,.098,.050,0.),
          (1.539,.101,.108,.046,-.004),(1.554,.073,.089,.048,0.)]
    level(prof,12,cols,[C1,C1,C1,C1,HN,HN],j=.005)
    for i in [-1,1]:
        tube([(u*.095,1.525-.040*(1-u*u)+u*.016*i,.068+.095*(1-u*u)) for u in [-1.,-.7,-.4,0.,.4,.7,1.]],
             .009,C1,mul(VINO,1.16),6,j=.0015)
    level([(1.528,.103,.109,.047),(1.537,.103,.109,.047)],10,(.58,.54,.49),[HN,HN],j=.001,surf="Tinta")


PRESA=(-.672,1.405,.087)
MANICO=norm((-.64,.51,.58))
LATO=norm(sub((-1,0,0),mul(MANICO,dot((-1,0,0),MANICO))))
DORSO=cross(LATO,MANICO)


def pugno():
    # Le quattro dita avvolgono lo stesso asse usato dal martello. Il pollice
    # si oppone all'indice dal lato del palmo, senza intersecare il legno.
    W={'Wrist.R':1.}
    def p(t,u,v):
        return add(PRESA,add(mul(MANICO,t),add(mul(LATO,u),mul(DORSO,v))))
    oval((-.613,1.429,.088),(.047,.021,.036),GOB,W,14,7)
    oval(p(-.013,-.024,.021),(.052,.020,.041),GOB,W,14,7,axes=(LATO,DORSO,mul(MANICO,-1)))
    for t,k in ((.030,1.),(.010,1.05),(-.010,1.),(-.029,.86)):
        tube([p(t,-.024,.026),p(t,.005,.024),p(t,.024,.015),
              p(t,.023,-.010),p(t,.010,-.022),p(t,-.007*k,-.020)],
             [.012,.012,.011,.0105,.010,.008],W,GOB,6,.0006)
    tube([(-.606,1.424,.112),p(.022,-.042,.006),p(.031,-.026,-.008),
          p(.028,-.019,-.020),p(.013,-.009,-.028)],[.017,.016,.014,.011,.008],W,GOB,7)


def arti():
    for s in [-1,1]:
        S,U,E,L,W=armw(s)
        sleeve(s,[.105,.153,.194,.251,.272,.304,.333,.352,.376,.398,.424,.435],
               [.067,.078,.073,.058,.062,.051,.056,.055,.051,.052,.045,.045],GIACCA,n=9,j=.006)
        sleeve(s,[.382,.391,.408,.417,.430],[.052,.056,.051,.054,.049],mul(GIACCA,1.35),n=8,j=.004)
        sleeve(s,[.415,.441,.468,.501,.550,.579,.606],[.034,.035,.032,.029,.022,.019,.020],GOB,n=8,j=.002)
        wraps(s,2 if s>0 else 3,mul(BAND,.58),.438,.035)
        sleeve(s,[.529,.535,.559,.565],[.026,.028,.027,.025],CUOIO,n=7,j=.001)
        if s<0: pugno()
        else: hand(s,False,GOB)
        trousers(s,[(.945,.092,.108,.044),(.86,.110,.113,.046),(.820,.108,.107,.049),
            (.742,.095,.105,.055),(.643,.078,.094,.067),(.606,.082,.090,.071),
            (.561,.073,.090,.079),(.520,.075,.087,.078),(.491,.070,.080,.077),
            (.450,.074,.081,.074),(.364,.068,.073,.072),(.310,.063,.069,.069),
            (.288,.071,.072,.062),(.248,.062,.066,.062),(.234,.068,.067,.062),(.195,.046,.047,.062)],
            PANT,tear=0,n=8,j=.008)
        x=s*.121
        level([(.738,.099,.109,.055,x),(.774,.103,.112,.053,x)],8,CUOIO,[leg(.74,S)]*2,j=.002)
        nastro([(s*.151,.951,.110),(s*.121,.861,.160),(s*.078,.770,.157),
                (s*.053,.749,.135)],.028,MARRONE,leg(.8,S))
        patch(s,.551,.16*s,.079,.094,.079,(.100,.069,.038))
        boot(s,BOOT,lace=mul(BAND,.63))
        foot={'Foot'+S:1.}
        oval((x,.050,.182),(.054,.028,.047),(.043,.029,.018),foot,12,5)
        for z in [.0,.042,.105,.146,.182]:
            box((x,.011,z),.097 if z<.1 else .114,.020,.023,foot,SOLE)
    level([(.925,.189,.124,.039),(.978,.179,.117,.040)],12,CUOIO,[spine(.944)]*2,j=.002)
    fibbia(0,.950,.167,.061,spine(.95))
    for s in [-1,1]:
        box((s*.097,.870,.146),.024,.154,.016,spine(.93),CUOIO)
        clip((s*.080,.894,.177),.055,.026,spine(.93),STEEL,.39*s)
    clip((-.119,.906,.166),.047,.021,spine(.93),FERRO,-.69)
    box((.165,.910,.073),.071,.102,.091,spine(.914),MARRONE,j=.004)
    box((.165,.945,.081),.074,.042,.096,spine(.930),CUOIO,j=.002)

def zaino():
    # Sacco lungo a sezione arrotondata, patella e due cinghie di compressione.
    prof=[(.996,.120,.076,-.182),(1.035,.175,.120,-.193),(1.095,.183,.131,-.194),
          (1.209,.181,.126,-.202),(1.326,.183,.126,-.202),(1.44,.178,.134,-.198),
          (1.520,.164,.113,-.188),(1.575,.141,.099,-.187)]
    level(prof,11,[mul(TELA,.60),mul(TELA,.70),TELA,TELA,mul(TELA,.88),TELA,TELA],
          [back(r[0]) for r in prof],j=.011,var=.19)
    level([(1.394,.196,.146,-.206),(1.471,.192,.148,-.202),(1.552,.179,.124,-.183),
           (1.594,.137,.088,-.181),(1.601,.091,.042,-.182)],11,mul(TELA,.72),[C1]*5,j=.010)
    level([(1.391,.198,.148,-.206),(1.412,.198,.148,-.206)],11,CUOIO,[C1]*2,j=.002)
    box((0.,1.142,-.326),.225,.168,.052,back(1.14),mul(TELA,.76),j=.008,taper=1.05)
    box((0.,1.210,-.344),.231,.055,.034,back(1.14),TELA,j=.006)
    # Telo arrotolato, sotto il livello della lampada.
    telo=mark()
    drap=(.150,.115,.049)
    tube([(x,1.614,-.189) for x in [-.191,-.179,-.120,-.069,.044,.077,.136,.174,.181]],
         [.066,.077,.077,.070,.075,.069,.076,.073,.065],C1,drap,8,j=.007)
    for s in [-1,1]:
        tube([(s*.189,1.614+.064*(1-i/27)*math.sin(i*.60),-.189+.064*(1-i/27)*math.cos(i*.60))
               for i in range(25)],.005,C1,mul(drap,.55),3)
    grow(telo,(0,1.614,-.189),(.90,.84,.84))
    move(telo,(0,-.045,-.058))
    for s in [-1,1]:
        strap=[(s*.080,y,z) for y,z in [(1.025,-.292),(1.064,-.353),(1.202,-.366),
              (1.278,-.327),(1.392,-.346),(1.497,-.349),(1.552,-.313),
              (1.590,-.309),(1.625,-.281),(1.632,-.235),(1.602,-.185),(1.535,-.162)]]
        nastro(strap,.030,CUOIO,verso=(0.,0.,-1.),dorsale=True)
        fibbia(.08*s,1.431,-.353,.033,C1,-1)
    # Matassa laterale compressa sotto le cinghie.
    for j in range(4):
        tube([(.171+.014*j,1.313+.146*math.cos(t),-.195+.058*math.sin(t))
              for t in [math.tau*i/16 for i in range(17)]],.008,C1,mul(GIACCA,1.5-.16*j),4,caps=(False,False))
    for k in (-1,1):
        box((.197,1.315,-.195+.058*k),.097,.033,.031,C1,CUOIO)
    # Tazza di latta, con passante di cuoio a fermare il manico.
    x,z=-.216,-.217
    table=[(1.161,.043),(1.17,.048),(1.260,.052),(1.266,.055)]
    level([(y,r,r,z,x) for y,r in table],9,FERRO,[C1]*4,caps=(True,False),two=True,j=.0005,var=.09)
    level([(1.256,.055,.055,z,x),(1.267,.055,.055,z,x)],9,STEEL,[C1]*2,j=.0001,two=True,caps=(False,False))
    tube([(x,y,q) for y,q in [(1.245,-.172),(1.271,-.155),(1.264,-.133),(1.204,-.133),(1.195,-.173)]],.005,C1,FERRO,4)
    nastro([(-.148,1.342,-.17),(-.198,1.333,-.154),(-.21,1.27,-.151),(-.213,1.240,-.149),
            (-.197,1.229,-.151),(-.14,1.23,-.16)],.016,CUOIO,C1)
    box((-.168,1.227,-.220),.048,.086,.090,C1,MARRONE)


def martello():
    # Il martello segue il polso, asse fra il palmo e le dita della mano destra.
    W={'Wrist.R':1.}
    base,asse,lato=PRESA,MANICO,LATO
    ax=(cross(lato,asse),lato,asse)
    def p(t,h=0.):
        return add(add(base,mul(asse,t)),mul(lato,h))
    tube([p(t) for t in [-.104,-.098,-.084,-.01,.047,.154,.218,.268]],
         [.018,.019,.015,.013,.013,.012,.014,.013],W,MARRONE,6,.0007,surf='Attrezzo')
    for t in [-.096,.074,.091,.108]:
        cyl(p(t),p(t+.012),.0154,W,CUOIO,5,surf='Attrezzo')
    cyl(p(.210),p(.257),.017,W,FERRO,6,surf='Attrezzo')
    box(p(.260),.047,.118,.049,W,mul(FERRO,.62),ax=ax,surf='Attrezzo')
    box(p(.260,.064),.056,.027,.056,W,STEEL,ax=ax,surf='Attrezzo')
    box(p(.260,-.082),.039,.061,.031,W,FERRO,ax=ax,taper=1.12,surf='Attrezzo')
    box(p(.257,-.112),.036,.016,.018,W,STEEL,ax=ax,surf='Attrezzo')
    cyl(p(.280),p(.288),.010,W,BRONZO,5,surf='Attrezzo')


def goblin():
    R.seed(3307)
    testa()
    torso()
    arti()
    zaino()
    martello()
    save('goblin')


if __name__=='__main__':
    goblin()
