"""Uomo Talpa. Volto umano e attrezzatura da speleologo sullo scheletro del gioco."""
from forme import *

PELLE = (.374,.253,.186)
OMBRA = (.204,.102,.069)
OSSO = (.297,.229,.145)
TELA = (.129,.042,.026)
FALDA = (.099,.029,.020)
CUOIO = (.049,.028,.018)
ZINCO = (.151,.154,.144)
FIBBIA = (.254,.241,.234)
METALLO = (.079,.080,.078)
RAME = (.237,.128,.057)
NERO = (.006,.004,.003)
CASTANO = (.028,.018,.012)
PETTO = {'Chest':1.}
FIANCHI = {'Hips':1.}

def orecchio(s):
    # Padiglione allungato con elice, antelice, trago e lobo umano.
    u=norm((1,0,-.55*s))
    f=cross(u,Y)
    def p(x,y,z):
        return add((s*.092,1.682,.048),add(mul(u,s*(x+.28*y)),add(mul(Y,y),mul(f,z))))
    prof=[(.08,-.013),(.72,-.010),(.96,-.003),(1.,.003),(.92,.010),(.77,.0105),(.69,.005),(.60,-.001),(.28,-.005),(.03,-.007)]
    def curva(a):
        y=math.sin(a)*.050
        x=math.cos(a)*(.031+.007*math.sin(a))-.006
        return x,y
    anelli=[[p(x*k,y*k,z) for x,y in (curva(s*math.tau*i/26) for i in range(26))] for k,z in prof]
    loft(anelli,[H]*len(prof),[OMBRA,PELLE,PELLE,PELLE,PELLE,mix(PELLE,OMBRA,.48),OMBRA,OMBRA,mul(OMBRA,.65)],var=.05)
    tube([p(x,y,z) for x,y,z in [(-.015,-.029,.007),(.004,-.016,.005),(.008,-.005,.004),(.006,.010,.006),(-.003,.022,.005),(-.023,.018,.005)]],[.003,.005,.004,.005,.004,.001],H,mix(PELLE,OMBRA,.25),4)
    tube([p(.006,.009,.006),p(.014,.019,.005),p(.011,.026,.004)],[.005,.003,.001],H,mix(PELLE,OMBRA,.34),4)
    oval(p(-.017,-.008,.006),(.006,.010,.007),PELLE,H,8,5)
    oval(p(-.005,-.006,-.003),(.006,.009,.004),mul(OMBRA,.39),H,8,5)

def viso():
    neck(1.42,PELLE)
    # La piccola punta del naso è parte della superficie facciale.
    def g(x,c,r):return math.exp(-((x-c)/r)**2)
    prof=[(1.556,.012,.116,.066),(1.564,.035,.137,.041),(1.577,.044,.142,.017),(1.592,.048,.139,.002),
          (1.603,.050,.133,-.006),(1.613,.052,.137,-.010),(1.621,.052,.138,-.012),(1.631,.053,.138,-.013),
          (1.644,.054,.137,-.017),(1.654,.058,.136,-.022),(1.660,.060,.135,-.026),(1.664,.061,.135,-.028),
          (1.668,.062,.135,-.029),(1.672,.064,.136,-.031),(1.676,.066,.136,-.032),(1.680,.067,.137,-.034),
          (1.689,.069,.136,-.035),(1.702,.070,.133,-.037),(1.710,.071,.132,-.038),(1.721,.072,.140,-.040),
          (1.734,.075,.144,-.045),(1.750,.076,.143,-.045),(1.775,.074,.137,-.044),(1.792,.070,.124,-.040),
          (1.811,.059,.109,-.031),(1.826,.034,.084,-.014),(1.830,.018,.061,.018)]
    rs=[];cols=[]
    for y,r,a,b in prof:
        row=[]
        for i in range(64):
            q=math.tau*i/64
            x=r*math.sin(q)
            z=(a+b)/2+(a-b)*math.cos(q)/2
            y_punta=0.
            if math.cos(q)>0.:
                h=abs(x)
                z+=(.024*g(y,1.687,.024)+.036*g(y,1.676,.0076))*g(h,0,.012)
                y_punta=.003*g(y,1.675,.008)*g(h,0,.011)
                z+=.019*g(h,.014,.0068)*g(y,1.666,.007)
                z+=.014*g(h,.044,.017)*g(y,1.682,.015)-.007*g(h,.039,.014)*g(y,1.641,.021)
                z+=.006*g(h,.015,.013)*g(y,1.626,.019)-.003*g(h,0,.004)*g(y,1.644,.010)
                z-=.010*g(h,.031,.018)*g(y,1.710,.012)
                z+=.006*g(h,.028,.020)*g(y,1.728,.009)
            row.append((x,y+y_punta,z))
        rs.append(row)
        cols.append(mix(PELLE,OMBRA,.09+.48*g(y,1.705,.016)+.22*g(y,1.605,.010)+.25*g(y,1.660,.006)))
    loft(rs,[H]*len(rs),cols,var=.035)
    for s in (-1,1):
        oval((s*.013,1.663,.149),(.004,.0023,.004),mul(OMBRA,.21),H,8,4)
        tube([(s*.019,1.665,.142),(s*.024,1.652,.136),(s*.031,1.635,.128),(s*.033,1.615,.119)],[.001,.002,.0017,.0004],H,mix(PELLE,OMBRA,.72),4)
        orecchio(s)
    for dy,dz,r,col in ((-.005,0,.0046,(.246,.124,.091)),(.004,.001,.0035,(.247,.111,.086)),(0,.002,.0013,(.046,.017,.013))):
        tube([(.029*u,1.621+dy-.004*u*u+.001*u,.142+dz-.014*u*u) for u in (-1.,-.8,-.52,-.27,0,.27,.52,.8,1.)],[r*k for k in (.21,.68,.92,1,.84,1,.92,.68,.21)],H,col,5,var=.03)
    # Capelli castani solo sul cranio, tirati verso la nuca.
    level([(1.600,.045,.032,-.006),(1.646,.063,.050,.002),(1.729,.082,.065,.004),(1.765,.080,.086,.029),
           (1.788,.078,.099,.030),(1.814,.070,.087,.030),(1.841,.042,.050,.025),(1.844,.010,.012,.028)],12,CASTANO,[H]*8,j=.002)
    for i in range(28):
        a=(i-13.5)/13.5
        h=abs(a)
        r=R.uniform(.009,.015)
        piega=.014*math.sin(4*a+1.)-.013*math.cos(3.2*a)
        onda=.006*math.cos(7*a)+R.uniform(-.003,.003)
        tube([(a*.068+piega*.35,1.764-.012*h+onda,.111-.047*h*h),
              (a*.069+piega*.45,1.782-.011*h+onda,.131-.063*h*h),
              (a*.072+piega*.7,1.801-.022*h+onda,.124-.046*h*h),
              (a*.076+.008,1.831-.048*h*h+onda,.090-.024*h),
              (a*.077+.004,1.841-.050*h*h+onda,.039),
              (a*.076,1.815-.065*h*h,-.030+.024*h*h),(a*.060,1.751-.079*h,-.061+.027*h*h)],
             [r*.43,r*.74,r,r*1.05,r,r*.79,.0012],H,mul(CASTANO,R.uniform(.64,1.52)),4,var=.18)
    for i in range(7):
        x=-.067+.007*i
        tube([(x+.046,1.818,.113),(x+.018,1.798,.128+.25*x),(x+.008,1.779,.144+.39*x),
              (x,1.753+.004*math.sin(i*2),.148+.43*x)],[.005,.009,.006,.0007],H,mul(CASTANO,R.uniform(.77,1.57)),4)
    for s in (-1,1):
        for i in range(8):
            z=.069-.013*i
            tube([(s*.064,1.757,z),(s*.078,1.728,z-.006),(s*.074,1.672,z-.032),(s*.068,1.604+.005*i,z-.035)],[.009,.011,.010,.001],H,mul(CASTANO,R.uniform(.65,1.6)),4)
    visiera()

def visiera():
    # Due feritoie separate e incassate in una montatura curva lavorata a mano.
    level([(1.699,.086,.117,.045),(1.717,.086,.117,.045)],16,CUOIO,[H,H],j=0.,caps=(False,False))
    def p(x,y,d=0):
        return (x,1.708+y,.173-.060*(x/.091)**2+d)
    xs=[-.091+i*.0035 for i in range(53)]
    def lim(x):
        k=max(0.,(abs(x)-.077)/.014)
        return (-.025+.015*math.exp(-(x/.017)**2)+.010*k*k,.026-.012*k*k)
    for i,(a,b) in enumerate(zip(xs,xs[1:])):
        h=abs((a+b)*.5)
        fessura=.012<h<.069
        def row(x):
            low,high=lim(x)
            sp=.0042 if .016<abs(x)<.066 else .0026
            return [low,-sp,sp,high]
        A,B=row(a),row(b)
        for q in range(3):
            incasso=fessura and q==1
            d=-.003 if incasso else .003
            quad(p(a,A[q],d),p(b,B[q],d),p(b,B[q+1],d),p(a,A[q+1],d),H,NERO if incasso else OSSO,var=.065)
        for q in (0,3):
            quad(p(a,A[q],.003),p(b,B[q],.003),p(b,B[q],-.018),p(a,A[q],-.018),H,mul(OSSO,.72),two=True)
        if fessura:
            for q in (1,2):
                quad(p(a,A[q],.003),p(b,B[q],.003),p(b,B[q],-.003),p(a,A[q],-.003),H,mul(OSSO,.41),two=True)
    for s in (-1,1):
        x=s*.091
        lo,hi=lim(x)
        quad(p(x,lo,.003),p(x,hi,.003),p(x,hi,-.018),p(x,lo,-.018),H,mul(OSSO,.6),two=True)
        for a in (.0105,.070):
            x=s*a
            quad(p(x,-.003,.003),p(x,.003,.003),p(x,.003,-.003),p(x,-.003,-.003),H,CUOIO,two=True)
        box((s*.086,1.708,.094),.012,.025,.038,H,LEATH)
        for y in (-.009,.009):
            oval(p(s*.078,y,.003),(.0038,.0038,.0038),RAME,H,7,4)

def cinghia(pts,rad,col=CUOIO,osso=None):
    out=[]
    for i,p in enumerate(pts):
        d=norm(sub(pts[min(i+1,len(pts)-1)],pts[max(i-1,0)]))
        u=norm(cross(d,Z))
        n=cross(d,u)
        out.append([add(p,add(mul(u,x*rad),mul(n,z*.006))) for x,z in [(1,.7),(.85,1),(-.85,1),(-1,.7),(-1,-.7),(-.85,-1),(.85,-1),(1,-.7)]])
    loft(out,[osso or spine(x[1]) for x in pts],col,var=.13)

def peso_falda(s,y):
    S='.L' if s>0 else '.R'
    if y>=.944:return FIANCHI
    if y>=.862:return blend_weights(FIANCHI,leg(.70,S),(.944-y)/.082)
    return leg(y,S)

def falde():
    # Due lembi separati dalla cintura in giù, ciascuno solidale alla propria coscia.
    # Il taglio dietro lascia flettere indipendentemente i fianchi in arrampicata.
    for s in (-1,1):
        prof=[(.960,.176,.141,.037),(.935,.186,.148,.037),(.884,.210,.161,.044),
              (.853,.225,.165,.045),(.817,.233,.170,.046),(.731,.239,.169,.054),
              (.660,.236,.163,.061),(.606,.239,.158,.068),(.579,.241,.161,.074)]
        grille=[]
        for y,rx,rz,zc in prof:
            t=min(1.,max(0.,(.95-y)/.26))
            rang=[]
            for i in range(25):
                a=i*math.pi/24
                b=a+(.11*t+.038*s)*max(0.,math.cos(a))**4
                b+=.019*max(0.,-math.cos(a))**4
                def power(x):return math.copysign(abs(x)**(1.-.33*min(1.,t*2.7)),x)
                k=1+t*(.031*math.sin(11.*a+2.*t)+.017*math.sin(17.*a+s))
                x=rx*k*power(math.sin(b))
                z=zc+rz*k*power(math.cos(b))
                h=y+t**4*(.011*math.cos(3*a+s)+.008*math.sin(7*a+.6*s)+.018*math.cos(a))
                rang.append((s*x,h,z))
            grille.append(rang)
        for j,(aa,bb) in enumerate(zip(grille,grille[1:])):
            wa=peso_falda(s,prof[j][0]); wb=peso_falda(s,prof[j+1][0])
            for i in range(24):
                pts=[aa[i],bb[i],bb[i+1],aa[i+1]]
                col=FALDA if i in (0,23) or j==len(grille)-2 else TELA
                quad(*pts[::s],[wa,wb,wb,wa],col,two=True,var=.11)

def spallaccio(s):
    # Cinghia continua, dal cerchio superiore del bidone, sotto il braccio
    # fino al cerchio inferiore. Le due estremità seguono il carico rigido.
    prof=[(.128,1.544,-.206),(.122,1.515,-.137),(.130,1.493,-.076),(.133,1.501,-.026),
          (.132,1.510,.035),(.138,1.496,.104),(.145,1.463,.144),(.149,1.410,.171),
          (.153,1.366,.181),(.149,1.327,.174),(.153,1.288,.142),(.170,1.246,.112),
          (.186,1.223,.066),(.191,1.201,.014),(.181,1.175,-.038),(.157,1.156,-.113),(.125,1.137,-.201)]
    pts=[(s*x,y,z) for x,y,z in prof]
    ws=[spine(y) if i<14 else blend_weights(spine(y),PETTO,(i-13)/3) for i,(x,y,z) in enumerate(pts)]
    rows=[]
    for i,p in enumerate(pts):
        d=norm(sub(pts[min(i+1,len(pts)-1)],pts[max(i-1,0)]))
        phi=max(0.,min(1.,(i-8)/5))*1.28
        axis=(math.cos(phi),-s*math.sin(phi),0.)
        n=norm(cross(axis,d)); u=cross(d,n)
        rows.append([add(p,add(mul(u,x*.024),mul(n,z*.008))) for x,z in [(1,.7),(.85,1),(-.85,1),(-1,.7),(-1,-.7),(-.85,-1),(.85,-1),(1,-.7)]])
    loft(rows,ws,CUOIO,var=.13)
    for y,z in ((1.546,-.18),(1.136,-.18)):
        box((s*.128,y,z),.052,.048,.023,PETTO,LEATH)
        oval((s*.131,y,z+.011),(.008,.008,.006),RAME,PETTO,7,4)
    box((s*.153,1.367,.189),.050,.043,.009,spine(1.367),FIBBIA)
    box((s*.153,1.367,.195),.034,.029,.006,spine(1.367),LEATH)

def tunica():
    level([(.84,.192,.128,.037),(.95,.165,.131,.036),(1.05,.172,.143,.034),(1.18,.184,.146,.032),
           (1.33,.211,.155,.029),(1.433,.198,.130,.036),(1.49,.129,.100,.034),(1.516,.066,.072,.041)],12,TELA,j=.009)
    # Falda aperta per lasciare liberi ginocchia e imbracatura.
    falde()
    cape([(1.528,.093,.092,.032),(1.475,.229,.144,.034),(1.395,.261,.170,.033)],
         (1.33,.276,.174,.033),FALDA,16,(0,.022,.042),.009,left=.024)
    # Collo piegato, con bordo pigmentato.
    for i in range(3):
        pts=[]
        for j in range(29):
            a=math.tau*j/28
            pts.append(((.115-.010*i)*math.sin(a),1.482+.022*i-.057*max(0.,math.cos(a))**4+.012*math.sin(3*a+.9*i),.040+(.128-.012*i)*math.cos(a)))
        tube(pts,.027,PETTO,mul(FALDA,.82+.12*i),5,.003,caps=(False,False))
    level([(1.530,.111,.110,.035),(1.555,.102,.100,.035)],11,(.56,.52,.45),[PETTO,PETTO],j=.004,surf='Tinta')
    cinghia([(-.018,1.363,.197),(-.020,1.310,.191),(-.022,1.236,.184),(-.018,1.135,.181),(-.019,1.018,.183),(-.016,.934,.172)],.022,mul(TELA,.76))
    for j in range(5):
        y=1.320-.069*j
        oval((-.016,y,.200 if j==0 else .189),(.008,.008,.006),RAME,spine(y),7,4)
    for s in (-1,1):
        spallaccio(s)
    cinghia([(-.151,1.353,.185),(-.08,1.354,.210),(.018,1.349,.220),(.082,1.339,.210),(.151,1.323,.184)],.014)
    box((.048,1.341,.224),.042,.037,.014,PETTO,RAME)
    cinghia([(-.141,1.439,.168),(-.116,1.358,.202),(-.039,1.286,.205),(.043,1.201,.188),
             (.103,1.132,.158),(.139,1.052,.123),(.154,.973,.112)],.023,LEATH)
    clip((-.067,1.265,.194),.041,.021,spine(1.27),FIBBIA,.27)
    # Cintura ventrale e moschettoni.
    level([(.932,.192,.155,.038),(.951,.192,.155,.038),(.988,.184,.155,.038)],12,CUOIO,[FIANCHI]*3,j=.002)
    box((.008,.958,.196),.083,.062,.015,FIANCHI,RAME)
    box((.008,.958,.203),.064,.045,.011,FIANCHI,LEATH)
    for x in [-.087,-.128,.065]:
        clip((x,.908,.208-.40*abs(x)),.047,.023,FIANCHI,FIBBIA,-x*4.)
    box((-.168,.945,.118),.091,.119,.074,FIANCHI,LEATH,ax=((.72,0,.694),Y,(-.694,0,.72)))
    box((-.187,.974,.144),.096,.051,.030,FIANCHI,CUOIO,ax=((.72,0,.694),Y,(-.694,0,.72)))
    oval((-.199,.963,.158),(.007,.007,.007),RAME,FIANCHI,7,4)

def arti():
    for s in (-1,1):
        S,U,E,LW,WR=armw(s)
        sleeve(s,[.105,.161,.242,.292,.324,.36,.396,.432,.480,.538,.585],[.071,.079,.075,.062,.060,.064,.054,.054,.046,.039,.037],FALDA,9,.006)
        sleeve(s,[.253,.273,.286,.301],[.079,.077,.081,.072],TELA,9,.006)
        sleeve(s,[.38,.40,.41],[.063,.059,.059],LEATH,9,.003)
        wraps(s,5,mul(BAND,.77),.404,.057)
        sleeve(s,[.53,.552,.575,.59,.614],[.048,.052,.045,.041,.039],CUOIO,8,.004)
        sleeve(s,[.537,.545,.555],[.054,.056,.053],LEATH,7,.001)
        m=mark()
        hand(s,s<0,CUOIO)
        for z in (.055,.076,.097,.117):
            oval((s*.673,1.448,z),(.024,.007,.009),LEATH,WR,7,4)
        grow(m,(s*.575,1.432,.087),(1.04,1.26,1.14))
        rows=[(.948,.059,.070,.038,.093*s),(.884,.073,.082,.044,.111*s),(.818,.087,.099,.046,.121*s),
              (.64,.091,.100,.064,.121*s),(.55,.088,.093,.084,.121*s),(.47,.090,.096,.073,.121*s),
              (.38,.095,.103,.069,.121*s),(.309,.089,.092,.065,.121*s),(.27,.094,.087,.067,.121*s),
              (.232,.079,.084,.063,.121*s),(.205,.063,.071,.061,.121*s)]
        level(rows[::-1],10,(.050,.044,.036),[peso_falda(s,r[0]) for r in rows[::-1]],j=.007,var=.28)
        for y in (.282,.329,.415):
            c=.121*s
            r=.091 if y<.39 else .093
            rows=[(y-.013,r-.006,r-.006,.072,c),(y,r,r+.006,.072,c),(y+.010,r-.006,r-.006,.072,c)]
            level(rows,8,(.058,.050,.042),[leg(y,S)]*3,j=.009)
        m=mark()
        boot(s,BOOT,lace=None)
        for i in range(4):
            y=.091+i*.021
            z=.127-i*.002
            for k in (-1,1):
                tube([(.121*s-.026*k,y,z),(.121*s,y+.009,z+.004),(.121*s+.026*k,y+.017,z-.003)],.0025,leg(y,S) if y>.12 else {'Foot'+S:1.},(.20,.15,.10),3)
        for z in (.015,.056,.120,.159,.189):
            box((.121*s,.012,z),.106,.02,.020,{'Foot'+S:1.},SOLE)
        level([(.191,.060,.068,.061,s*.121),(.211,.062,.068,.061,s*.121)],8,LEATH,[leg(.2,S)]*2,j=.002)
        grow(m,(.121*s,0.,.05),(1.12,1.09,1.13))

def lanterna():
    w={'Hips':.76,'UpperLeg.L':.24}
    def p(y,x=0,z=0):return (.166+x,y,.211+z)
    tube([p(.964,-.016,-.093),p(.958,-.012,-.048),p(.951,-.006,-.012),p(.943)],.012,[FIANCHI,FIANCHI,w,w],CUOIO,5)
    clip(p(.918),.035,.017,w,FIBBIA,.2)
    tube([p(.870,-.039),p(.895,-.034),p(.904),p(.895,.034),p(.870,.039)],.004,w,RAME,4)
    level([(y,r,r,.211,.166) for y,r in [(.688,.035),(.696,.052),(.717,.054),(.727,.045),(.817,.046),(.833,.055),(.843,.043),(.863,.027),(.868,.017),(.880,.018)]],
          8,[RAME,CUOIO,RAME,METALLO,RAME,LEATH,RAME,METALLO,RAME],[w]*10,j=.0004)
    for i in range(6):
        a=math.tau*i/6
        cyl(p(.713,.049*math.cos(a),.049*math.sin(a)),p(.831,.049*math.cos(a),.049*math.sin(a)),.0038,w,RAME,4)
    cyl(p(.766),p(.775),.055,w,LEATH,8)
    tube([p(.718),p(.741),p(.790),p(.828)],[.044,.048,.048,.044],w,(1.,.61,.21),9,surf='Luce',var=.04)

def bidone():
    # Bidone rigido con cerchiature solidali.
    def cercles(y,r,h,c):
        rows=[(y,r-.006,r-.006,-.284),(y+.006,r,r,-.284),(y+h-.005,r,r,-.284),(y+h,r-.005,r-.005,-.284)]
        level(rows,11,c,[PETTO]*4,j=.0004,var=.055)
    pleins=[(1.005,.099),(1.017,.143),(1.039,.162),(1.109,.164),(1.472,.164),(1.57,.163),(1.611,.157),
            (1.647,.142),(1.679,.112),(1.692,.083),(1.701,.058),(1.72,.058)]
    level([(y,r,r,-.284) for y,r in pleins],14,[METALLO,ZINCO,ZINCO,ZINCO,ZINCO,ZINCO,ZINCO,ZINCO,ZINCO,METALLO,ZINCO],[PETTO]*len(pleins),j=.0017,var=.12)
    for y,r,h,c in [(1.025,.168,.023,METALLO),(1.115,.172,.042,LEATH),(1.253,.168,.014,METALLO),
                    (1.372,.166,.019,METALLO),(1.525,.171,.042,LEATH),(1.595,.167,.020,METALLO),(1.705,.070,.027,RAME),(1.728,.065,.016,METALLO)]:
        cercles(y,r,h,c)
    tube([(-.046,1.742,-.281),(-.048,1.77,-.281),(-.034,1.786,-.281),(.032,1.786,-.281),(.046,1.77,-.281),(.046,1.742,-.281)],.01,PETTO,METALLO,6)
    for s in (-1,1):
        cinghia([(s*.085,1.052,-.415),(s*.085,1.123,-.436),(s*.085,1.35,-.432),
                 (s*.085,1.547,-.436),(s*.085,1.608,-.424),(s*.085,1.672,-.368)],.022,CUOIO,PETTO)
        for y in (1.136,1.546):
            box((s*.085,y,-.449),.055,.052,.014,PETTO,RAME)
            box((s*.085,y,-.457),.036,.037,.011,PETTO,LEATH)
            oval((s*.169,y,-.284),(.009,.009,.009),FIBBIA,PETTO,7,4)
    box((0.,1.313,-.449),.107,.070,.006,PETTO,RAME)
    box((0.,1.313,-.453),.092,.056,.004,PETTO,(.48,.45,.39),surf='Tinta')

def talpa():
    R.seed(71)
    viso()
    tunica()
    arti()
    bidone()
    lanterna()
    save('talpa')

if __name__=='__main__':
    talpa()
