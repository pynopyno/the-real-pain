extends RefCounted
## Sola coreografia. L'orologio fisico del colpo appartiene a Player o Raiders.
var arma := ""
var contatto := 0.13
var esito := "vuoto"
var fine := 0.0
var lato := 1.0
var peso := 0.0
var spinta := 0.0
var carica := 0.0
var bacino := Vector3.ZERO
var busto := Vector3.ZERO
var attivo := false

func inizia(k: String, n: int, arrivo: float) -> void:
	arma = Bal.kin(k)
	esito = "vuoto"
	attivo = arma in ["machete","axe","fist","club","blade","maul"]
	lato = -1.0 if n == 1 else (0.0 if n == 2 and arma != "fist" else 1.0)
	contatto = clampf(arrivo, 0.06, 0.7)
	fine = contatto + (0.28 if arma == "fist" else 0.61 if pesante() else 0.39)
	campiona(0.)

func pesante() -> bool:
	return arma in ["axe","maul"]

func campiona(t: float) -> void:
	bacino = Vector3.ZERO
	busto = Vector3.ZERO
	spinta = 0.
	carica = 0.
	peso = 0.
	if not attivo: return
	if t < 0. or t >= fine:
		attivo = false
		return
	var u := clampf(t / contatto, 0., 1.)
	var k := maxf(t-contatto,0.)
	var a := 0.52 if pesante() else 0.43
	var stacco := smoothstep(a,1.,u)
	var rientro := smoothstep(0.10 if arma=="fist" else 0.18, fine-contatto, k)
	var scarto := esito in ["parata","roccia"]
	peso = smoothstep(0.,a,u)*(1.-rientro)
	carica = smoothstep(0.,a,u)*(1.-stacco)
	spinta = stacco*(1.-rientro)
	var carico := 1.35 if pesante() else 0.72 if arma=="fist" else 1.
	var oltre := smoothstep(0.,0.15,k) * (1. if esito=="vuoto" else -0.75 if scarto else 0.2)
	bacino = Vector3(lato*(0.037*carica-0.045*spinta),-0.038*carica-0.058*spinta,0.055*carica-0.112*spinta*(1.+0.48*oltre))*carico
	busto = Vector3(0.12*carica-0.21*spinta*(1.+0.6*oltre),lato*(-0.42*carica+0.38*spinta*(1.+oltre)),lato*(0.11*carica-0.13*spinta))*carico

## Punto di presa, tre rotazioni, polso, torsione aggiuntiva e peso.
func presa(t: float) -> Array:
	var alto := is_zero_approx(lato)
	var greve := pesante()
	var a := Vector3(.43*lato+.12*float(alto),.59 if alto else .38,-.085 if lato>=0. else -.27)
	if greve: a += Vector3(-.055*lato,.095,-.055)
	var b := Vector3(.10+.11*lato,.15 if alto else .105,-.57 if greve else -.615)
	var follow := Vector3(-.38*lato+.05,-.36 if alto else -.23,-.33)
	var angoli := Vector3(-.9*lato,.48 if not alto else .9,-.85*lato)
	var taglio := Vector3(.06*lato,-.045,-1.15*lato)
	var uscita := Vector3(1.09*lato,-.29,-1.43*lato)
	var polso := 1.09
	var k := maxf(0.,t-contatto)
	var u := clampf(t/contatto,0.,1.)
	var q := pow(inverse_lerp(.52 if greve else .43,1.,maxf(u,.52 if greve else .43)),1.42)
	var dest := a.lerp(b,q)+Vector3(0,.043,-.063)*sin(q*PI)
	var rot := angoli.lerp(taglio,q)
	var wrist := lerpf(-.48 if greve else -.30,1.08 if alto else 1.01,q)
	var tempo := .165
	var stop := 0.
	match esito:
		"carne":
			stop=Bal.BLOW_STOP
			follow=b.lerp(follow,.52)+Vector3(0,-.045,.065)
			uscita=taglio.lerp(uscita,.61)
		"parata","roccia":
			var segno := 1. if alto else lato
			follow=b+Vector3(segno*(.28 if esito=="parata" else .11),.17,.23)
			uscita=taglio+Vector3(-.5*segno,.21,.53*segno)
			tempo=.10
			polso=.41
	if k>0.:
		var scia := 1.-pow(1.-clampf((k-stop)/tempo,0.,1.),2.2)
		dest=dest.lerp(follow,scia)
		rot=rot.lerp(uscita,scia)
		wrist=lerpf(wrist,polso,scia)
	return [dest,rot.x,rot.y,rot.z,wrist,0.,peso]

func pugno(t: float, sinistra: bool) -> Vector3:
	var verso := -1. if sinistra else 1.
	var fase := t-contatto+Bal.BLOW_LAND if t>=contatto else t*Bal.BLOW_LAND/contatto
	var avanti := ViewModel.estensione_pugno(fase,esito)
	if verso!=lato: return Vector3(.21*verso,.15+.10*peso,-.26)
	return Vector3(verso*(.21-.135*avanti),.145+.035*avanti,-.26-.465*avanti)

## Proiezione solo visiva sul corpo già scelto da Enemies.aimed.
static func superficie(base: Vector3, scala: float, o: Vector3, d: Vector3, basso: bool) -> Vector3:
	var piano := Vector3(d.x,0.,d.z)
	var delta := Vector3(base.x-o.x,0.,base.z-o.z)
	if piano.length_squared()<.001: return base+Vector3.UP*scala
	var t := maxf(0.,piano.dot(delta)/piano.length_squared())
	var p := o+d*t-base
	var lato_p := Vector3(p.x,0,p.z).limit_length(.29*scala)
	var h := clampf(p.y,.36*scala,(1.19 if basso else 1.69)*scala)
	return base+lato_p+Vector3.UP*h-piano.normalized()*.12*scala
