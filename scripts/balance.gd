class_name Bal
## TUTTI i numeri di bilanciamento stanno qui: cambiali e rilancia.

const SEAL_TIME := 1.1                    ## dalla porta chiusa alle spalle a quando la caverna attorno cambia
# --- Livello e nube tossica ---
## Lunghezza dei livelli, 1 = circa 1500 m di profondita'. In spedizione si parte dalla prima e si avanza
## di una a ogni livello; in sandbox si sceglie, e resta quella.
const SIZES := [0.2, 0.35, 0.5, 0.75, 1.0, 1.5, 2.0]
const SIZE_NAMES := ["1/5", "1/3", "1/2", "3/4", "intera", "una volta e mezza", "doppia"]
const LEVEL_MINUTES := Vector2(8.0, 32.0)  ## la nube ha invaso tutto dopo x + y * lunghezza minuti (40 se intera)
const FOG_GRACE := Vector2(2.0, 3.0)       ## e resta ferma in superficie per x + y * lunghezza minuti (5 se intera)
const DANGER_LEVEL := 0.12                 ## ogni livello comincia piu' pericoloso di cosi' (al massimo 0.5)
const FOG_DAMAGE := 5.0            ## vita al secondo dentro la nube
const DEPTH_MIN := 1320.0          ## il divario e' stretto apposta: il livello dopo e' sempre piu' profondo
const DEPTH_MAX := 1680.0
const CAVE_WIDTH := 1150.0         ## larghezza massima della rete, a meta' discesa
const KM := 1500.0                 ## metri di discesa per taglia intera: con SPAN fa un chilometro
const SPAN := 2.0 / 3.0            ## taglia di ogni tratto fra un giro di rifugi e l'altro (richiesta del committente: uno ogni chilometro)
const REFUGES := Vector2i(4, 10)   ## quanti rifugi in fondo a un tratto; nelle caverne piccole quanti ce ne stanno, almeno due
const REFUGE_REACH := 0.82         ## quanto si allargano, rispetto alla rete
const REFUGE_GAP := 165.0          ## spazio per ciascuno
const FORKS := 0.55                 ## quante sale hanno una seconda discesa a piedi
const REFUGE_RISE := 75.0          ## sopra o sotto il chilometro tondo
const HALLS_PER_BAND := 6.0        ## hall affiancate nella fascia piu' larga (circa)
const TUNNEL := Vector2(6.0, 18.0) ## metri di galleria tra una sala e l'altra
const ROOMS := Vector2(0.3, 0.6)  ## soglie: sale piccole, medie, il resto grandi
const ROOM_CACHE := 0.05           ## quota di sale con una cassa
const HOLES := Vector3(1.0, 0.9, 0.4)      ## quota di hall, sale sulle discese sicure e altre sale con un buco nel pavimento
const HOLE_DROP := Vector2(18.0, 33.0)     ## metri di strapiombo: una corda da 40 m basta sempre
const NICHES := Vector2(0.55, 0.22)        ## quota di hall e di sale con una nicchia in alto da scalare
const TREASURE := 0.7              ## quota di nicchie con risorse buone
const HIDDEN := 0.4                ## quota di scorciatoie nascoste (in alto o dietro i rifiuti)
const SAFE_CLIMBS := 0.5            ## quota di gallerie con una o due pareti da risalire
const LEDGE_DROP := Vector2(26.0, 32.0)    ## altezza massima (circa) dei salti che interrompono ogni discesa: oltre 22 m la caduta uccide, 40 m e' la corda
const CROSSINGS := Vector2(0.8, 0.3)       ## probabilita' di una traversata in parete su ogni via, e di una seconda
const BELLS := 0.8                 ## quota di salti a campana, che a mani nude non si scendono
const WALL_UP := Vector2(7.0, 13.0)        ## altezza delle pareti da risalire
const LEDGE_CACHE := 0.2           ## quota di salti con una cassa in fondo (picchetti di riserva)

# --- Acqua ---
const LAKES := 0.35                ## quota di hall con un lago
const BROOKS := 0.35               ## quota di gallerie con un rivolo sul pavimento
const RIVER_PUSH := 4.6            ## corrente dei fiumi (m/s): piu' del passo, meno della corsa
const SWIM_DEPTH := 1.25           ## oltre questa profondita' si galleggia

# --- Movimento ---
const WALK := 3.6
const SPRINT := 5.8
const CROUCH := 1.7
const COVE_POOLS := 0.30           ## insenature asciutte con una pozza per le pozioni
const COVE_PETS := 0.45            ## con bestiole da carne
const COVE_SPIDERS := 0.10         ## con uno o due ragni piccoli
const COVE_WORMS := 0.04           ## col verme
const COVE_WORM := 0.05            ## agitazione al secondo per chi ci striscia
const CRAWL := 1.05                ## m/s strisciando
const CRAWL_WATER := 3.1           ## scivolando in discesa nell'acqua di un'insenatura
const CRAWL_UP := 0.75             ## risalendola
const CRAWL_BACK := 0.75           ## a ritroso
const NECK := 1.25                 ## quanto si gira la testa da sdraiati, in radianti
const PRONE_H := 0.56              ## altezza del corpo sdraiato
const STEP_UP := 0.52              ## gradini che si salgono camminando, senza saltare
const JUMP := 4.6
const JUMP_BUFFER := 0.13          ## secondi: Spazio premuto poco prima di atterrare vale lo stesso
const JUMP_CUT := 2.2              ## gravita' in salita se Spazio e' gia' lasciato: tocco breve, salto basso
const JUMP_FALL := 1.25            ## gravita' in discesa da un salto, solo nel primo tratto: le cadute lunghe non cambiano
const JUMP_DOWNHILL := 0.7         ## quanto della discesa sotto i piedi si toglie dalla spinta: senza, in pendenza si volava lontano
const AIR_PUSH := 5.0              ## m/s2 di controllo in aria, mai oltre il passo o la velocita' dello stacco
const WALL_DRAG := 0.55            ## camminando contro la roccia si rallenta di questa quota invece di scivolarci lungo
const SCREE_DRAG := 1.2            ## attrito strisciando su roccia troppo ripida per starci in piedi
const CLIMB_PULSE := 0.75          ## in parete: 0 = scorri a velocita' costante, 1 = ti fermi a ogni presa
const HEAD_BOB := 1.0              ## movimento della testa: 0 = ferma
const GRAVITY := 11.0

# --- Vita e stamina ---
const FALL_SAFE_SPEED := 9.5       ## sotto questa velocita' d'impatto nessun danno (~4 m)
const FALL_DAMAGE := 8.0           ## danno per ogni m/s oltre la soglia (~22 m = morte)
const STAMINA_REGEN := 17.0
const STAMINA_REGEN_HANG := 11.0   ## recupero appeso a corda o cordino
const FATIGUE_PER_MIN := 0.9       ## stamina massima persa ogni minuto
const FATIGUE_MAX := 60.0
const SPRINT_COST := 7.0
const CARRY_LIMIT := 100.0         ## kg
const LOAD_FREE := 0.5             ## fino a meta' del limite si cammina a passo pieno (0.3 fino alla 0.48)
const SEIZE_TIME := 0.35          ## tenendo premuto E si impugna o si indossa da terra
const LOAD_HARD := 0.85            ## da qui il numero e' rosso e compare l'icona del peso

# --- Arrampicata ---
const CLIMB_SPEED := 1.25
const CLIMB_DOWN_SPEED := 1.6
const CLIMB_COST_MOVE := 5.5       ## stamina/s su parete verticale
const CLIMB_COST_DOWN := 1.0       ## costo di scendere in parete rispetto a salire: con 0.65 i salti si facevano senza picchetti
const CLIMB_COST_HANG := 1.8       ## stamina/s fermo in parete
const CLIMB_OVERHANG_MULT := 2.3   ## moltiplicatore sotto uno strapiombo
const CLIMB_WEIGHT_MULT := 1.0     ## +100% di costo a pieno carico
const CLIMB_LEAP_COST := 14.0
const GRAB_MAX_SPEED := 13.0       ## corda: oltre non riesci piu' ad afferrarla cadendo
const GRAB_REACH := 1.65          ## metri dal petto: fin qui ci si aggrappa
const GRIP_REACH := 2.1           ## metri: in parete la presa si perde solo oltre
const HOLE := Vector2(0.85, 1.0)   ## mezza larghezza e mezza altezza della buca che chi scala ignora: le finestre
const LIP_COST := 7.0              ## stamina per superare una sporgenza di mezzo metro
const GRIP_GRACE := 0.3           ## secondi di margine prima di staccarsi, sugli spigoli
const GRAB_SOFT := 3.0             ## sotto questa velocita' la presa e' immediata e gratuita
const GRAB_BRAKE := 20.0           ## m/s persi al secondo strisciando sulla roccia
const GRAB_FULL_SPEED := 16.0      ## da qui in su la frenata costa meta' della stamina massima
const CRUMBLE_TIME := 2.6          ## secondi prima che un appiglio friabile ceda
## solida, bagnata, friabile, ghiacciata
const ROCK_COST := [1.0, 1.45, 1.1, 1.8]
const ROCK_NAME := ["Roccia solida", "Roccia bagnata", "Roccia friabile", "Ghiaccio"]

# --- Picchetti, corde, scale ---
const CORD_LENGTH := 8.0           ## cordino personale
const ROPE_LENGTH := 40.0
const ROPE_LOOK := 0.35            ## radianti: in corda [W] sale solo guardando piu' in su di cosi'
const ROPE_UP := 1.5
const ROPE_DOWN := 2.6
const ROPE_DOWN_FAST := 6.0
const ROPE_UP_COST := 4.0
const LADDER_MAX := 8.0
const LADDER_SPEED := 1.9
const HAMMER_SPIN := 3.2           ## quanto corre il cursore delle martellate, sempre uguale
const HAMMER_SEEN := 0.13          ## si giudica cio' che si e' visto negli ultimi istanti: schermo e mouse hanno il loro ritardo
const PITON_WEAK_BREAK := 5.0      ## strappo (m/s) da cui un picchetto precario rischia
const PITON_SOLID_BREAK := 19.0

# --- Ristori (sedie di fortuna tra la spazzatura) ---
const REST_PER_LEVEL := Vector2i(5, 8)  ## in tutta la rete: in una discesa se ne incontra circa uno
const REST_RATE := 1.6             ## fatica tolta al secondo da seduti
const REST_TOTAL := 40.0           ## massimo recuperabile da ogni ristoro
const TRASH := 1.0                 ## quantita' di spazzatura (0 = pulito, 2 = discarica)

# --- Ragni: temono la luce, al buio attaccano ---
## Tre taglie: la vita raddoppia ogni volta. Le pistole tolgono da 12 a 27 al corpo, il doppio alla testa.
## "bite" ridotto di circa il 40% nella 0.43 (richiesta del committente: le armi da fuoco sono piu' deboli). Lo sputo vale SPIT_DAMAGE morsi.
const SPIDER_SIZES := [
	{"scale": 0.8, "hp": 50.0, "bite": 4.0, "speed": 5.0},
	{"scale": 1.35, "hp": 100.0, "bite": 7.0, "speed": 4.6},
	{"scale": 2.2, "hp": 200.0, "bite": 12.0, "speed": 4.0},
]
const SPIDER_MIX_TOP := Vector2(0.80, 1.0)     ## soglie piccolo / medio in superficie
const SPIDER_MIX_DEEP := Vector2(0.45, 0.80)   ## e sul fondo
const SPIDER_STAGGER := 0.7        ## secondi di stordimento quando li colpisci
const TUNNEL_NESTS := Vector2(0.25, 0.50)  ## probabilita' di una tana ogni 90 m di galleria: in superficie, sul fondo
const ZONE := 48.0                 ## lato delle zone che i ragni in caccia possono riempire, in metri
const ZONE_STOCK := Vector2(6.0, 14.0)     ## quanti ne nascono in tutto in una zona, poi e' ripulita per sempre
const SPIDER_NESTS := Vector2(0.35, 0.85)  ## probabilita' di una tana per hall: in superficie, sul fondo
const SPIDER_ACTIVE := 24          ## quanti l'host ne simula insieme
const SPIDER_LEAP := 13.0          ## m/s nel balzo
const LEAP_MAX := 28.0             ## metri: da una parete all'altra delle sale grandi, lontano dalla preda
const LEAP_GLOW := 0.15            ## quanto si vede la scia, da 0 a 1
const LEAP_FAR := 14.0             ## "lontano": il balzo lungo atterra almeno a questa distanza da chi lo vede
const LEAP_SEEN := 6.0             ## piu' vicino, con la preda in vista, solo per superare un ostacolo
const LEAP_NEAR := 8.0             ## mai piu' vicino di cosi': l'ultimo tratto e' a piedi...
const LEAP_HOP := 3.5              ## ...salvo un saltello oltre una sporgenza, e mai addosso (LEAP_HOP + 1 m)
const SPIDER_SENSE := 32.0         ## metri a cui si accorgono di te
const SPIDER_LEASH := 40.0         ## oltre questa distanza dalla tana rinunciano
const ROAM_FAR := 26.0             ## chi non ha una preda gira: metri al massimo per una meta
const ROAM_DEN := 45.0             ## oltre questa distanza da dov'e' nato preferisce tornare indietro
const ROAM_PACE := 0.42            ## quota della velocita' di caccia
const ROAM_HEAR := 28.0            ## uno sparo entro questi metri: vengono a vedere
const ANGRY := 14.0                ## secondi in cui chi e' stato colpito sa chi e' stato, anche da lontano e al buio
const ANGRY_SENSE := 90.0
const ANGRY_MATES := 13.0          ## metri: gli altri se ne accorgono, se il primo non muore sul colpo
const SPIDER_LOST := 5.0           ## secondi senza vederti e perdono le tracce
const SPIDER_CHASE := Vector2(18.0, 38.0)  ## inseguono al massimo cosi' a lungo, poi rinunciano (ferirli li rianima)
const SPIDER_REST := 25.0          ## secondi prima che chi ha rinunciato torni a cacciare dalla tana
const ROOM_NESTS := Vector2(0.04, 0.16)    ## probabilita' di una tana nelle sale delle gallerie, da 7,5 m in su

# --- Ragnatele e sputi ---
const WEB_RANGE := Vector2(4.5, 26.0)      ## metri: ragnatela
const SPIT_RANGE := Vector2(5.0, 20.0)     ## metri: sputo
const WEB_EVERY := Vector2(7.0, 13.0)      ## secondi tra una ragnatela e l'altra
const SPIT_EVERY := Vector2(2.8, 5.5)
const SHOT_AIM := 0.6              ## secondi in cui si ferma, si impenna e fa brillare gli occhi: il momento per scansarsi
const SHOT_LOCK := 0.3             ## secondi prima del lancio in cui la mira resta ferma
const WEB_SPEED := 26.0
const WEB_HIT := 0.75
const WEB_TIME := 3.2              ## secondi di trazione
const WEB_PULL := 10.5              ## m/s verso il ragno
const SPIT_SPEED := 14.0
const SPIT_HIT := 0.7
const SPIT_DAMAGE := 0.8           ## in morsi
## Chi tira da lontano (specie BGE e Recluse) scappa sempre (0.51, richiesta del committente): metri a cui si sente al sicuro.
## Piu' vicino corre via, piu' lontano resta dov'e' e tira. Non accorcia mai la distanza e non morde.
const SHY := {1: 14.0, 2: 18.0}
const SHY_RUN := 1.2               ## quanto corre in fuga, rispetto alla sua taglia
const SHY_LEAP := 2.5              ## secondi fra un balzo di fuga e l'altro
const SPIDER_LIGHT := 22.0         ## metri a cui il fascio della torcia li abbaglia
const SPIDER_DAZZLE := 0.9         ## secondi di fuga dal fascio, poi per 4 secondi lo ignorano. I grossi lo ignorano sempre
const SPIDER_EYES := [Color(0.95, 0.58, 0.20), Color(0.24, 0.95, 0.48), Color(0.90, 0.14, 0.09)]   ## piccoli, medi, grossi
const SPIDER_COOL := 1.7           ## secondi tra un morso e l'altro

# --- Vermi: attirati da martellate e da chi resta in parete ---
const WORM_HP := 60.0
const WORM_ZONES := Vector2(0.25, 0.70)    ## probabilita' che un pozzo sia infestato: in alto, sul fondo
const WORM_NOISE := 0.17           ## agitazione per martellata (a 1 attaccano)
const GNAW := 14.0                 ## danno di un morso alla schiuma, per taglia: uno solo ci mette una ventina di secondi a grumo
const GNAW_EVERY := 0.35           ## secondi minimi fra due morsi allo stesso grumo: un'orda non la sfonda di colpo
const FOAM_R := 1.7                ## raggio di un grumo di schiuma indurita
const FOAM_HP := 480.0
const FOAM_LIFE := 150.0           ## secondi, poi si scioglie: un passaggio non resta mai chiuso
const FOAM_REACH := 7.0             ## mirando lontano si accumula a questa distanza, dal pavimento in su
const LAMP_LIFE := 300.0
const LAMP_R := 7.0                ## qui attorno i ragni stanno alla larga
const WORM_CLIMB := 0.022          ## agitazione al secondo per chi e' appeso o arrampicato
const WORM_WARN := 2.3             ## secondi di preavviso, con la roccia che si sbriciola
const WORM_REACH := 1.9            ## metri: piu' lontano di cosi' lo hai schivato
const WORM_DAMAGE := 14.0
const WORM_COOL := 9.0

# --- Armi da fuoco ---
## dmg per pallino; full/far: metri fino a cui il danno e' pieno e oltre cui vale "min"
## Mira: apertura 0 da fermi, 1 camminando, fino a 2 di corsa o in aria. La dispersione vale spread + loose * apertura,
## e il mirino la mostra in scala vera. Ogni colpo la apre di bloom.
const AIM_WALL := 0.35             ## in parete col destro tenuto: si prende la mira
const AIM_CLIMB := 0.6             ## fermi in parete, in corda o su una scala
const AIM_AIR := 1.6
const AIM_CROUCH := 0.6            ## accovacciati ci si muove e si mira piu' fermi
const AIM_MAX := 2.6
const AIM_TIME := Vector2(2.6, 0.40)      ## secondi per stringere la mira col destro: chi non ha mai sparato, chi e' maestro. Ogni colpo ricomincia
const AIM_ZOOM := 15.0             ## gradi di campo visivo in meno mirando
const AIM_SPEED := 0.55            ## passo mirando
const AIM_HAND := Vector2(1.35, 0.75)      ## apertura senza mirare ("hip"): mano inesperta, mano maestra
const AIM_REST := 0.010            ## tremito che resta a un inesperto anche a mira stretta
const AIM_GREEN := 0.035           ## radianti in piu' per chi non ha mai sparato: a 10 metri, mezzo metro. Vedi Hero.SKILL
const RECOIL_KEEP := 0.35          ## quota del rinculo che resta: il resto torna giu' da solo
const WEAPONS := {
	# tre gradini per tipo (0.43, richiesta del committente): "lv" = livello di Armi a distanza per usarla, "xp" = quanto insegna,
	# "hip" = apertura sparando senza mirare col destro (radianti)
	"pistol": {"lv": 0, "xp": 2.0, "hip": 0.17, "ammo": "bullets", "mag": 7, "pellets": 1, "dmg": 12.5, "head": 2.0, "spread": 0.007, "cool": 0.34, "reload": 5.2, "full": 20.0, "far": 60.0, "min": 0.5, "range": 110.0, "kick": 0.055, "loose": 0.026, "bloom": 0.6},
	"pistol2": {"lv": 10, "xp": 1.4, "hip": 0.16, "ammo": "bullets", "mag": 12, "pellets": 1, "dmg": 18.0, "head": 2.0, "spread": 0.006, "cool": 0.30, "reload": 2.8, "full": 26.0, "far": 70.0, "min": 0.55, "range": 110.0, "kick": 0.062, "loose": 0.024, "bloom": 0.55},
	"pistol3": {"lv": 22, "xp": 1.0, "hip": 0.15, "ammo": "bullets", "mag": 15, "pellets": 1, "dmg": 27.0, "head": 2.0, "spread": 0.005, "cool": 0.27, "reload": 1.5, "full": 30.0, "far": 80.0, "min": 0.6, "range": 110.0, "kick": 0.072, "loose": 0.022, "bloom": 0.5},
	"shotgun": {"lv": 5, "xp": 2.0, "hip": 0.20, "ammo": "shells", "mag": 3, "pellets": 9, "dmg": 7.5, "head": 1.5, "spread": 0.062, "cool": 1.15, "reload": 2.0, "full": 3.5, "far": 13.0, "min": 0.08, "range": 45.0, "kick": 0.115, "loose": 0.026, "bloom": 0.8},
	"shotgun2": {"lv": 14, "xp": 1.4, "hip": 0.19, "ammo": "shells", "mag": 5, "pellets": 9, "dmg": 11.0, "head": 1.5, "spread": 0.056, "cool": 0.95, "reload": 1.1, "full": 4.0, "far": 14.0, "min": 0.08, "range": 45.0, "kick": 0.125, "loose": 0.025, "bloom": 0.75},
	"shotgun3": {"lv": 26, "xp": 1.0, "hip": 0.18, "ammo": "shells", "mag": 7, "pellets": 9, "dmg": 16.0, "head": 1.5, "spread": 0.050, "cool": 0.80, "reload": 0.55, "full": 4.5, "far": 16.0, "min": 0.08, "range": 45.0, "kick": 0.140, "loose": 0.024, "bloom": 0.7},
	"foam": {"ammo": "foamcan", "mag": 8, "pellets": 0, "dmg": 0.0, "head": 1.0, "spread": 0.0, "cool": 0.35, "reload": 1.8, "full": 1.0, "far": 2.0, "min": 1.0, "range": 16.0, "kick": 0.008, "loose": 0.0, "bloom": 0.0, "can": true},      ## una bombola = 8 grumi
	# archi e balestre (0.38): "speed" = freccia che vola davvero, "fall" = quanto cade, "pull" = secondi per tendere
	"bow": {"ammo": "arrow", "mag": 0, "pellets": 1, "dmg": 78.0, "head": 2.0, "spread": 0.003, "cool": 0.3, "reload": 0.0, "range": 120.0, "kick": 0.010, "loose": 0.020, "bloom": 0.15, "speed": 54.0, "fall": 7.0, "pull": 0.75},
	"crossbow": {"hip": 0.10, "ammo": "arrow", "mag": 1, "pellets": 1, "dmg": 125.0, "head": 1.8, "spread": 0.002, "cool": 0.35, "reload": 2.3, "range": 140.0, "kick": 0.045, "loose": 0.018, "bloom": 0.3, "speed": 72.0, "fall": 5.0},
}
## Le armi da fuoco di nemici e compagni bot: restano quelle di prima della 0.43, i gradini valgono per chi gioca.
const FOE_GUNS := {
	"pistol": {"pellets": 1, "dmg": 25.0, "spread": 0.006, "full": 30.0, "far": 80.0, "min": 0.6},
	"shotgun": {"pellets": 9, "dmg": 15.0, "spread": 0.085, "full": 4.0, "far": 15.0, "min": 0.08},
}
const NOBODY := 10                 ## chi gioca senza esploratore vale come questo livello
## Tipo di un'arma, senza il gradino: "pistol3" -> "pistol".
## Con questa si colpisce? Il bastone runico para e basta.
static func hits(k: String) -> bool: return MELEE.has(k) and MELEE[k].dmg > 0.0
static func kin(k: String) -> String: return k.left(-1) if k in TIERS else k
## Le armi migliorate, da fuoco e da mischia (0.46). La chiave senza numero e' la prima, la piu' scarsa.
const TIERS := ["pistol2", "pistol3", "shotgun2", "shotgun3", "club2", "club3", "blade2", "blade3", "axe2", "axe3", "maul2", "maul3", "spear2", "spear3"]
const BLADES := ["club", "blade", "axe", "maul", "spear"]      ## famiglie da mischia a tre livelli
## Gradino dell'arma trovata: piu' si scende piu' e' facile che sia migliore. r fra 0 e 1, deep da 0 in cima a 1 in fondo.
static func better(k: String, r: float, level: int, deep: float) -> String:
	var up := minf(0.55, 0.06 + 0.07 * (level - 1) + 0.16 * deep)
	return k + "3" if r < up * 0.25 else (k + "2" if r < up else k)

const TWO := ["shotgun", "shotgun2", "shotgun3", "bow", "crossbow", "axe", "maul", "spear", "axe2", "axe3", "maul2", "maul3", "spear2", "spear3", "slimebag"]      ## vogliono due mani: niente scudo, borsa o parete
const DRAW := {"pistol": 0.2, "pistol2": 0.2, "pistol3": 0.25, "shotgun": 0.45, "shotgun2": 0.45, "shotgun3": 0.5, "foam": 0.3, "bow": 0.35, "crossbow": 0.45}      ## secondi per estrarla
const PULL_MIN := 0.3              ## tesa meno di cosi' la freccia non parte
const PULL_WEAK := 0.35            ## danno di una freccia appena tesa
const PULL_COST := 5.0             ## stamina al secondo ad arco teso
const PULL_SPEED := 0.65           ## passo ad arco teso
const ARROW_LIFE := 5.0
const ARROW_BACK := Vector2(0.60, 0.75)    ## quante si riprendono: finite in un mostro, nella roccia

# --- Segni sulle pareti (tasto Y) ---
const TAG_REST := 40.0             ## secondi fra un segno e l'altro (richiesta del committente)
const TAG_SIZE := 1.0              ## metri
const TAG_TIME := 1.3              ## quanto la mano ci mette a stenderlo
const TAG_REACH := 1.9             ## metri dagli occhi alla parete

# --- Esploratori nemici ---
const RAIDER_GROUPS := Vector2(0.18, 0.40)  ## probabilita' per hall con una tana vicina: in alto, sul fondo
const RAIDER_TORCH := 0.4          ## quota di esploratori con la torcia accesa; gli altri stanno al buio, e al buio vedono meno
const TORCH_PATH_TILT := 0.16      ## quanto la tengono bassa camminando tranquilli, per fare luce sul sentiero (radianti)
const RAIDER_SHARE := 0.60         ## Quota individuale al popolamento del piano.
const RAIDER_WAVE := 0.0           ## Nessuna ondata di esploratori.
const RAIDER_APART := 28.0         ## metri fra un gruppo e l'altro all'inizio
const RAIDER_HP := 100.0
const RAIDER_WAKE := 85.0          ## metri: qui comincia la loro sparatoria coi mutanti
const RAIDER_NEAR := 15.0          ## fin qui sono "vicini"
const RAIDER_HIT := Vector2(0.50, 0.25)     ## precisione: vicino, lontano
const RAIDER_PUMP := 0.6            ## la loro pompa: da vicino toglie quanto prima della 0.42, non di piu'
const RAIDER_DAMAGE := 0.5         ## quota del danno delle nostre armi
## Sciamani fra i razziatori (0.38): lanciano incantesimi che si schivano, e curano i compagni
const SHAMAN := 0.22               ## quota, dalla seconda fascia di sale
const SHAMAN_HP := 80.0
const HEX_REACH := 20.0
const HEX_WIND := 0.9              ## secondi di bagliore prima del lancio: un colpo lo interrompe
const HEX_COOL := Vector2(2.4, 3.6)
const HEX_SPEED := 15.0
const HEX_HIT := 0.75
const HEX_DMG := [26.0, 9.0]       ## brace, maledizione
const HEX_CURSE := 7.0             ## secondi: passo lento, niente mana che torna
const HEX_SLOW := 0.72
const HEX_HEAL := 30.0
const RAIDER_WALK := 2.0
const RAIDER_RUN := 4.4
const RAIDER_MOODS := Vector3(0.30, 0.40, 0.30)  ## finiti i mostri: si accanisce, attacca, scappa

# --- Zombie: lenti a notare, testardi, solo a piedi ---
const ZED_HP := [35.0, 70.0, 110.0]         ## due, tre o cinque colpi di machete, in mani medie
const ZED_HALLS := Vector2(0.38, 0.62)      ## probabilita' per hall, sala, tratto di galleria: in alto, sul fondo
const ZED_ROOMS := Vector2(0.18, 0.32)
const ZED_HOMES := 0.9                      ## probabilita' che una casa sia abitata
# Impostazioni host: variazione locale, ingressi verticali, rami ciechi.
const CAVE_FORM := Vector3i(3,1,1)
# Geografia per settore. Stesso valore su ogni peer. 0 ripristina il generatore 0.60.
const SETTORI := 1
# Probabilità per tratto di sei fasce, senza obbligo di inserirle tutte.
const SETTORI_PESI := {"verticale": 0.66, "piano": 0.69, "lungo": 0.78, "risalita": 0.48, "schema": 0.30}
const SETTORI_TUNNEL := Vector2(150.0, 300.0)
const SETTORI_PIANO := Vector2i(3, 7)
const SETTORI_PASSO := Vector2(0.65, 1.40)
const CAVE_MAX := 2.0                       ## taglia piu' grande, qualunque profondita' scelga l'host: oltre, generarla prende minuti
const BORGHI := Vector4i(45, 15, 20, 100)   ## villaggi: % di hall, % di gallerie, posti letto minimi e massimi
const BORGHI_MAX := -1                      ## quanti per livello, -1 = quanti ne escono, 0 = nessuno
const BORGHI_CASSE := 0.5                   ## probabilita' di una cassa in una stanza qualunque di un villaggio
## Villaggi con uno scopo (0.36), vedi Borghi._segreti e Segreti
const VAULT := 300000              ## indici delle porte sigillate in Net.opened
const TRAP := 400000               ## ...delle trappole
const CLEAR := 500000              ## ...dei villaggi ripuliti
const VAULT_ODDS := 0.8            ## probabilita' che un villaggio abbia una stanza chiusa, se ne ha una adatta
const PICK_TIME := 14.0            ## secondi per scassinare, prima dell'Intraprendenza
const TRAP_TIME := 3.0             ## secondi per disinnescare
const TRAP_WAIT := 0.30            ## fra lo scatto e le punte: correndo ci si salva
const TRAP_DMG := 14.0
const TRAP_BLEED := 16.0
const STASH_ODDS := 0.45           ## probabilita' di scorte in una stanza adatta
const BLEED_RATE := 1.1            ## vita al secondo
const BLEED_MAX := 40.0
const ZED_CUT := 0.22              ## probabilita' che un colpo di zombie faccia sanguinare...
const ZED_BLEED := 9.0             ## ...e quanta vita costa
const CHIEF_HP := 200.0            ## il guardiano: porta la chiave
const CHIEF_DMG := 18.0
const ZED_TUNNELS := Vector2(0.10, 0.20)
const ZED_SAFE := 45.0                      ## metri attorno alla partenza senza zombie
const ZED_SIGHT := Vector2(11.0, 26.0)      ## metri a cui ti notano: al buio, con la torcia accesa
const ZED_HEAR := 45.0                      ## uno sparo entro questa distanza li richiama
const ZED_RUN := Vector2(2.5, 3.9)          ## m/s: camminando se ne semina qualcuno, correndo tutti
const ZED_PACE := 0.9                       ## m/s mentre gira senza preda
const ZED_LOST := 12.0
const ZED_REACH := 1.45
const ZED_WIND := 0.5                       ## secondi con le braccia alzate prima del colpo
const ZED_COOL := 0.9
const ZED_DAMAGE := 11.0
const ZED_STUN := 0.45

# --- Armi da trovare: quota di casse e cadaveri che ne hanno. Le due piu' in alto hanno sempre una pistola ---
const FIND := {"machete": 0.10, "pistol": 0.11, "shotgun": 0.07, "foam": 0.06, "club": 0.09, "blade": 0.09, "bow": 0.07, "crossbow": 0.05, "axe": 0.05, "maul": 0.04, "spear": 0.06}
const PARTS := ["m_scope", "m_barrel", "m_spring", "m_grip", "m_edge", "m_weight", "m_wrap", "m_glyph"]
const FIND_PART := 0.10            ## quota di casse con un pezzo per le armi

# --- Rocce sporgenti e crateri ---
const ROCKS := 2.0                 ## tentativi per metro di raggio della hall
const BOULDER_HALL := 8.5          ## raggio minimo di una sala per avere massi di copertura
const BOULDERS := 0.04             ## quanti per metro quadro di raggio (raggio al quadrato)
const BOULDER_TALL := 0.45         ## quota di quelli che coprono tutta la persona; gli altri arrivano al petto
const BOULDER_WAY := 1.8           ## metri sempre liberi fra un masso e una via
const HALF_COVER := 0.45           ## se dal riparo spunta solo la testa, gli esploratori colpiscono cosi' tanto meno

# --- Colpo di martello ---
const HAMMER_DAMAGE := 20.0
const HAMMER_REACH := 2.5
const BLOW_LAND := 0.13            ## secondi tra il clic e l'arrivo della lama
const BLOW_STOP := 0.075           ## quanto resta piantata nel bersaglio: e' cio' che fa sentire il colpo
const RAIDER_ARMS := {"pistol": 0.32, "shotgun": 0.22, "bow": 0.20, "crossbow": 0.10}      ## chi non ha il bastone; quote
const RAIDER_MAG := {"pistol": 7, "shotgun": 4, "bow": 1, "crossbow": 1}
const RAIDER_LOAD := {"pistol": 1.9, "shotgun": 2.8, "bow": 1.1, "crossbow": 2.6}      ## secondi per ricaricare, al riparo se c'e'
const RAIDER_DRAW := 0.55          ## secondi in cui arco e balestra prendono la mira: si vede
const RAIDER_ARROW := {"bow": 24.0, "crossbow": 36.0}
const RAIDER_ARROW_V := 30.0       ## metri al secondo: ci si puo' scansare
const RAIDER_PATCH := 2.6          ## secondi fermo a fasciarsi: un colpo lo interrompe
const RAIDER_PATCH_HP := 45.0
const RAIDER_HURT := 0.55          ## sotto questa quota di vita pensa a curarsi
const HEX_BARK := 30.0             ## colpi assorbiti dalla scorza di uno sciamano
const HEX_SLIDE := Vector2(6.0, 18.0)  ## frana: portata e danno
const RAIDER_STAGGER := 0.55       ## chi prende un colpo non spara per questo tempo
const HAMMER_COOL := 0.55
const HAMMER_STAMINA := 7.0

# --- Luce ---
const TORCH_PATH := 0.05           ## una batteria sempre accesa dura questa quota del percorso...
const TORCH_MIN := 75.0           ## ...ma mai meno di questi secondi, se no nei livelli corti non serve a niente
const TRAVEL_SPEED := 2.0          ## metri al secondo reali, contando corde, pareti e scontri
const TORCH_ENERGY := 5.0
const TORCH_RANGE := 32.0
const TORCH_ANGLE := 17.0          ## mezza apertura del cono, in gradi
const TRAIL_STEP := 7.0            ## metri tra i ciuffi di funghi blu lungo le discese sicure
const AMBIENT := 0.014             ## luce minima: quasi buio

# --- Incontri: a fasi casuali, anche nei tunnel. Coppie = (vicino alla superficie, sul fondo) ---
## Compagni bot
const MATE_GAP := Vector2(2.5, 15.0)       ## distanza, lungo la strada, a cui ti seguono: cambia di continuo
const MATE_LOST := 80.0                    ## piu' indietro di cosi' ricompaiono piu' avanti, non visti
const MATE_SIGHT := 26.0
const MATE_HIT := Vector2(0.55, 0.30)      ## precisione: vicino, lontano
const MATE_DAMAGE := 0.6                   ## quota del danno delle nostre armi: danno una mano, non fanno tutto
## Rianimare un compagno: il corpo resta li' per tutto il livello, senza scadenza
const REVIVE_TIME := 5.0                   ## secondi con E premuto
const REVIVE_HP := 40.0
const REVIVE_SAFE := 3.0                   ## appena in piedi non si subiscono danni
const REVIVE_REACH := 5.0                  ## quanto puo' essere lontano chi aiuta, controllo dell'host
const MATE_RESCUE := 60.0                  ## un bot che non ti raggiunge in questo tempo rinuncia. Ognuno rialza una volta a livello
const MATE_DOWN := 20.0                    ## secondi a terra prima di rialzarsi

## Quanti mostri rispetto al normale
## 0.56: il vecchio facile (0,7) era gia' difficile. Facile ne ha meta', medio tre quarti; i due di prima restano in fondo.
const MOB_NAMES := ["facile", "medio", "difficile", "brutale", "incubo"]
const MOBS := [0.35, 0.525, 0.7, 1.0, 1.3]
const MOB_FULL := 0.7              ## sotto questa quota si diradano anche insenature, vermi e case abitate, che sopra non cambiano
## La difficolta' scelta si moltiplica per quanti si e' e per quanto si e' cresciuti (decisione del committente, 0.40).
const FOES_EACH := 0.40            ## in piu' per ogni compagno: in due 140%, in quattro 220%, in otto 380%
const FOES_LEVEL := 0.025          ## in piu' per ogni livello medio oltre FOES_FROM
const FOES_FROM := 11              ## con quanti livelli si comincia, al massimo
const FOES_GROWN := 1.0            ## quanto possono aggiungere al massimo i livelli
const FOES_MAX := 4.0              ## tetto a tutto insieme, per il computer dell'host

const MEET_SAFE := 35.0                    ## metri attorno al bivacco iniziale senza incontri
const MEET_CALM := Vector2(120.0, 100.0)   ## durata massima di una fase vuota, in alto e in fondo
const MEET_LULL := Vector2(60.0, 50.0)     ## durata minima, in alto e in fondo, uguale su ogni via (0.57); dopo un'ondata il conto parte solo quando e' finita (0.56)
const MEET_HOLD := 90.0                    ## oltre questi secondi d'attesa il conto parte lo stesso: qualcuno si e' perso per strada
const MEET_TRICKLE := Vector2(8.0, 24.0)   ## stillicidio: secondi tra un arrivo e l'altro (min, max)
const MEET_STEADY := Vector2(4.0, 11.0)    ## fase fitta: idem
const MEET_PACK := [Vector2i(3, 5), Vector2i(6, 10)]   ## branco: da quanti a quanti
## probabilita' della fase dopo un periodo tranquillo; il resto e' altra calma
const MEET_ODDS := {"zombies": Vector2(0.20, 0.20), "trickle": Vector2(0.34, 0.24), "steady": Vector2(0.14, 0.26), "pack": Vector2(0.12, 0.22), "raiders": Vector2(0.08, 0.14)}
const MEET_STEEP := 0.3                    ## nei tratti verticali ne arriva questa quota
const MEET_WALK := 1.6                     ## sulla discesa a piedi (funghi blu), la via lenta, ne arrivano di piu'
const HOLE_FOES := 0.35                    ## tane e vermi nei buchi e nelle sale sotto, rispetto al resto
const MEET_BEHIND := 0.2                   ## quota che arriva alle spalle, sul percorso appena fatto
const FOLD_STEP := Vector2(12.0, 26.0)     ## metri tra una piega e l'altra nei tunnel
const DROP_AMMO := 0.3             ## probabilita' che una bestia morta lasci munizioni
const REMAINS := 0.3               ## probabilita' che lasci una risorsa: sempre una sola (0.63, committente: "qualche risorsa ma molto poca")
const REMAINS_OF := [["fiber", "fiber", "exotic"], ["fiber", "exotic"], ["fiber", "exotic"], ["meat", "fiber"], ["fiber", "rubber"], ["meat", "exotic"], [], [], ["cloth", "exotic"]]      ## per specie (Fauna)
const SLIME_COST := 1.0            ## unita' di borsa per lancio (Sling), su dieci
const SLIME_REGEN := 0.055         ## unita' al secondo, in ogni borsa addosso che contiene melma
const SLIME_LIGHT := 3.0           ## unita' per accendere un braciere
const SLIME_SPEED := 15.0
const SLING_TIME := 0.9            ## secondi di sinistro tenuto, mirando, per il lancio piu' forte
const SLING_PUSH := Vector2(0.35, 1.7)     ## velocita' rispetto al lancio col clic semplice: appena toccato, tutto carico
const SLING_COOL := 0.45
const SLING_EMPTY := 2.0           ## secondi di X per svuotarla
const BOOM_DAMAGE := 85.0          ## sasso esplosivo, al centro: ai bordi un terzo. Solo ai nemici (committente)
const BOOM_R := 4.0
const SLIME_LIFE := 60.0

# --- Dotazione ---
## La dotazione e' fissa (colonna "kit" di ITEMS, piu' quella della professione); "Scorte del campo" ci aggiunge questo.
const SUPPLIES := [{}, {"piton": 6}, {"piton": 6, "ration": 2}, {"piton": 6, "ration": 2, "bandage": 2}, {"piton": 6, "ration": 2, "bandage": 2, "battery": 1}]
const TORCH_STEP := 0.2            ## durata in piu' delle batterie per livello di "Lente e contatti"
## Migliorie permanenti: per livello [crediti, trofeo di quale boss (-1 nessuno)].
const UPGRADES := {
	"points": {"name": "Scorte del campo", "text": "parti con altri picchetti, poi razioni, bende e una batteria", "lv": [[150, -1], [300, -1], [500, -1], [700, 1]]},
	"pockets": {"name": "Tasche cucite", "text": "+3 caselle nelle tasche", "lv": [[250, -1], [600, 0]]},
	"torch": {"name": "Lente e contatti", "text": "batterie: +20% di durata", "lv": [[150, -1], [300, -1], [450, 2]]},
	"stock": {"name": "Cassa dei materiali", "text": "parti con qualche materiale", "lv": [[120, -1], [350, -1]]},
}
const STOCKS := [{}, {"cloth": 3, "wood": 1}, {"cloth": 4, "wood": 2, "metal": 2, "rubber": 1}]
## Ricette da imparare trovando gli schemi. Le altre si sanno gia'.
const SCHEMAS := ["pick", "hook", "armor", "shield", "serum", "battery", "foamcan", "bow", "crossbow"]
const SCHEMA_PER := Vector2i(1, 2)  ## schemi per livello: corto, da mezzo in su
const SCHEMA_PAID := 60            ## crediti se li sai gia' tutti

# --- Boss: uno per livello dal secondo in poi (sempre in sandbox), in una hall che si puo' aggirare ---
const BOSS_NAMES := ["La Matriarca", "Il Colosso", "Il Verme Antico"]
const BOSS_DEEP := 0.75            ## boss garantito dall'host: solo oltre questa quota della discesa
const BOSS_HP := [700.0, 850.0, 600.0]
const BOSS_MORE := 0.6             ## vita in piu' per ogni altro giocatore; un bot conta la meta'
const BOSS_LEASH := 30.0           ## metri oltre la hall: piu' lontano non segue
const BOSS_BITE := 16.0            ## la Matriarca e' un ragno: meno anche lei (0.43)
const BOSS_SLAM := 34.0
const BOSS_SLAM_R := 5.5           ## chi e' in aria o in parete la scampa
const BOSS_RUSH := 30.0
const BOSS_ROCK := 18.0
const BOSS_WORM := 32.0
const BOSS_WORM_R := 3.2
const BOSS_WARN := 1.7             ## secondi di preavviso del verme
const BOSS_STUN := 3.2             ## finita la carica contro la roccia: danni doppi
# --- Bestiole: scorpione, serpente, salamandra, armadillo (e l'asino, solo per la grandezza) ---
const PET_SCALE := [2.0, 1.6, 1.8, 1.5, 1.0]
const PET_HP := [30.0, 34.0, 30.0, 60.0]
const PET_MEAT := [1, 1, 1, 2]
const PET_HALLS := Vector2i(0, 2)  ## quante per hall
const PET_ROOMS := 0.25            ## probabilita' per sala, per tratto di galleria
const PET_TUNNELS := 0.06
const PET_SAFE := 25.0             ## metri attorno alla partenza senza bestie velenose
const PET_WARN := 3.2              ## entro qui avvertono
const PET_PATIENCE := 1.0          ## secondi di avvertimento prima di colpire
const PET_REACH := [1.1, 1.7]
const PET_WIND := 0.4
const PET_COOL := 3.0
const PET_FLEE := 5.0
const PET_VENOM := [14.0, 20.0]    ## vita persa piano: scorpione, serpente
const PET_STING := 3.0             ## vita persa subito
const VENOM_RATE := 1.0            ## al secondo
const VENOM_MAX := 40.0
## Si parte a mani nude (0.39): "fist" c'e' sempre, non pesa e non sta nello zaino. Le armi si trovano, si costruiscono o le da' la professione.
const FIST := {"name": "Mani nude", "kg": 0.0, "text": "Per scavare ci vuole il doppio. Contro i mostri, solo i più piccoli."}
## Cio' che si compra al campo. size = caselle, stack = quanti in una pila.
const ITEMS := {
	"piton": {"name": "Picchetto", "kg": 0.2, "kit": 18, "stack": 48, "text": "Tre martellate nella roccia, poi corda o cordino."},
	"rope": {"name": "Corda 40 m", "kg": 2, "stack": 10, "kit": 1, "size": Vector2i(2, 2), "text": "Si lega a un picchetto: ci sale e scende tutto il gruppo. Si recupera solo da lì."},
	"ladder": {"name": "Scala", "kg": 3.5, "stack": 10, "kit": 0, "size": Vector2i(1, 3), "text": "Si posa dove miri, fino a 8 metri. Resta lì per tutti."},
	"ration": {"name": "Razione", "kg": 0.6, "kit": 0, "stack": 30, "text": ""},
	"bandage": {"name": "Benda", "kg": 0.2, "kit": 1, "stack": 40, "text": "Rimette in sesto: circa 38 di vita, di più in mani esperte. Ferma il veleno."},
	"battery": {"name": "Batteria", "kg": 0.15, "kit": 0, "stack": 30, "text": "Entra da sola nella torcia quando la vecchia muore."},
}
## Cio' che si trova o si costruisce.
const THINGS := {
	"machete": {"name": "Machete", "kg": 0.55, "size": Vector2i(1, 2), "uses": 90, "text": "Per i mostri e per tutto ciò che trovi in terra. Regge una novantina di colpi."},
	"pickaxe": {"name": "Piccone", "kg": 1.1, "size": Vector2i(2, 2), "uses": 60, "text": "Rompe le vene di minerale nella roccia. Regge 60 colpi. Come arma è lento."},
	"pistol": {"name": "Pistola logora", "kg": 0.5, "size": Vector2i(2, 1), "text": "Debole e lentissima da caricare. Una mano sola: va anche in parete."},
	"pistol2": {"name": "Pistola d'ordinanza", "kg": 0.55, "size": Vector2i(2, 1), "text": "Più colpi, e si carica in metà tempo. Una mano sola: va anche in parete."},
	"pistol3": {"name": "Pistola pesante", "kg": 0.7, "size": Vector2i(2, 1), "text": "Potente e svelta, ma scalcia. Una mano sola: va anche in parete."},
	"shotgun": {"name": "Pompa logora", "kg": 1.6, "size": Vector2i(3, 1), "text": "Tre cartucce, lenta da caricare. Serve solo da vicino e vuole due mani."},
	"shotgun2": {"name": "Fucile a pompa", "kg": 1.8, "size": Vector2i(3, 1), "text": "Forte entro 4 metri, oltre 14 fa poco. Vuole due mani."},
	"shotgun3": {"name": "Pompa da guerra", "kg": 2.1, "size": Vector2i(3, 1), "text": "Devastante da vicino, scalcia moltissimo. Vuole due mani."},
	"staff": {"name": "Bastone runico", "kg": 0.7, "size": Vector2i(1, 3), "col": Color(0.44, 0.62, 0.50), "text": "Finché lo porti le rune sono più forti del 20%. In mano para come un'arma e, tenendo premuto, lancia l'ultima runa scelta. Non colpisce."},
	"r_fire": {"name": "Runa della brace", "kg": 0.3, "col": Color(0.80, 0.54, 0.28), "text": "10 mana. Una brace che scoppia dove colpisce."},
	"r_slide": {"name": "Runa della frana", "kg": 0.3, "col": Color(0.80, 0.54, 0.28), "text": "24 mana. Investe tutto ciò che hai davanti, fino a 7 metri."},
	"r_light": {"name": "Runa del lume", "kg": 0.3, "col": Color(0.80, 0.54, 0.28), "text": "12 mana. Un lume resta sospeso dove miri, anche a 24 metri. I ragni lo evitano."},
	"r_heal": {"name": "Runa del soffio", "kg": 0.3, "col": Color(0.44, 0.72, 0.52), "text": "45 mana. Cura te, e un po' meno chi ti sta entro 6 metri. Sulla stessa persona torna a valere dopo un minuto."},
	"r_feather": {"name": "Runa della piuma", "kg": 0.3, "col": Color(0.44, 0.72, 0.52), "text": "26 mana. Per un po' tutti, entro 8 metri, cadono più piano. Da molto in alto ci si fa male lo stesso."},
	"r_bark": {"name": "Runa della scorza", "kg": 0.3, "col": Color(0.44, 0.72, 0.52), "text": "36 mana. Una scorza assorbe i colpi, a te e a chi ti sta entro 6 metri. Sulla stessa persona torna a valere dopo un minuto."},
	"bullets": {"name": "Colpi da pistola", "kg": 0.012, "stack": 256, "text": "Per la pistola."},
	"shells": {"name": "Cartucce", "kg": 0.045, "stack": 120, "text": "Per il fucile a pompa."},
	"foam": {"name": "Sparaschiuma", "kg": 1.3, "size": Vector2i(2, 2), "text": "La schiuma si indurisce e chiude il passaggio dietro di te."},
	"foamcan": {"name": "Bombola di schiuma", "kg": 0.9, "stack": 8, "text": "Otto grumi per lo sparaschiuma."},
	"stone": {"name": "Pietra", "kg": 0.035, "stack": 50, "col": Color(0.62, 0.60, 0.55), "text": "Si lancia dalla borsa porta melma. Fa male, e di solito si riprende da terra."},
	"slime": {"name": "Melma luminosa", "kg": 0.0, "stack": 10, "text": "Illumina e tiene lontani i ragni. Nella borsa si riforma da sola."},
	"slimebag": {"name": "Borsa porta melma", "kg": 0.1, "wear": "sling", "col": Color(0.44, 0.50, 0.36), "text": "Dieci unità di una cosa sola: melma (dalle pozze), pietre o sassi esplosivi. Trascinali qui sopra. [G] la impugni."},
	"boom": {"name": "Sasso esplosivo", "kg": 0.05, "stack": 20, "col": Color(0.66, 0.42, 0.24), "text": "Si lancia dalla borsa porta melma: scoppia al primo urto. Ferisce solo i nemici, ma il botto li chiama."},
	"wood": {"name": "Legno", "kg": 0.05, "stack": 60, "col": Color(0.58, 0.40, 0.23)},
	"rubber": {"name": "Gomma", "kg": 0.04, "stack": 60, "col": Color(0.44, 0.50, 0.50)},
	"parts": {"name": "Parti elettriche", "kg": 0.02, "stack": 60, "col": Color(0.20, 0.58, 0.50)},
	"metal": {"name": "Scarti metallici", "kg": 0.05, "stack": 60, "col": Color(0.56, 0.62, 0.62)},
	"cloth": {"name": "Stoffa", "kg": 0.015, "stack": 80, "col": Color(0.72, 0.62, 0.52)},
	"fiber": {"name": "Fibra", "kg": 0.005, "stack": 100, "col": Color(0.52, 0.52, 0.30), "text": "Sta nell'erba, quasi una volta su tre. Due fanno una stoffa."},
	"powder": {"name": "Polvere da sparo", "kg": 0.01, "stack": 80, "col": Color(0.72, 0.42, 0.24)},
	"exotic": {"name": "Materiale esotico", "kg": 0.02, "stack": 60, "col": Color(0.66, 0.36, 0.34), "text": "Pulsa. Esce dai mostri, ogni tanto."},
	"pick": {"name": "Piccozza", "kg": 0.5, "size": Vector2i(1, 2), "uses": 50, "text": "In mano, si scala senza consumare stamina. Si spezza dopo 50 metri di parete. Clic: tirata rapida."},
	"hook": {"name": "Rampino", "kg": 2.25, "stack": 10, "size": Vector2i(2, 2), "text": "Si aggancia fino a 20 m sopra di te e cala una corda. Un solo utilizzo."},
	"club": {"name": "Mazza chiodata", "kg": 0.9, "size": Vector2i(1, 3), "uses": 18, "text": "Legno e chiodi: picchia forte, dura poco."},
	"club2": {"name": "Mazza ferrata", "kg": 1.15, "size": Vector2i(1, 3), "uses": 32, "text": "Testa di ferro coi denti."},
	"club3": {"name": "Mazza a flange", "kg": 1.4, "size": Vector2i(1, 3), "uses": 55, "text": "Sei alette d'acciaio attorno a un cuore che pulsa."},
	"blade": {"name": "Lama di scarti", "kg": 0.5, "size": Vector2i(1, 2), "uses": 24, "text": "Un ferro affilato e uno straccio. Più svelta della mazza."},
	"blade2": {"name": "Spada corta", "kg": 0.65, "size": Vector2i(1, 2), "uses": 40, "text": "Svelta, ben bilanciata."},
	"blade3": {"name": "Lama d'ossidiana", "kg": 0.75, "size": Vector2i(1, 3), "uses": 65, "text": "Denti di vetro nero. La più svelta di tutte."},
	"bow": {"name": "Arco ricurvo", "kg": 0.6, "size": Vector2i(1, 3), "text": "Tieni premuto per tendere, lascia per scoccare. Destro: rinunci. Non fa rumore."},
	"crossbow": {"name": "Balestra", "kg": 1.7, "size": Vector2i(2, 2), "text": "Una freccia alla volta: lenta da caricare, molto potente. Non fa rumore."},
	"arrow": {"name": "Frecce", "kg": 0.05, "stack": 80, "size": Vector2i(1, 2), "col": Color(0.72, 0.62, 0.52), "text": "Per arco e balestra. Spesso si riprendono da terra."},
	"axe": {"name": "Ascia rozza", "kg": 1.5, "size": Vector2i(2, 3), "uses": 28, "text": "Due mani. Un colpo solo ne prende fino a due."},
	"axe2": {"name": "Ascia da guerra", "kg": 1.7, "size": Vector2i(2, 3), "uses": 45, "text": "Due mani. Un colpo solo ne prende fino a tre."},
	"axe3": {"name": "Ascia bipenne", "kg": 2, "size": Vector2i(2, 3), "uses": 70, "text": "Due mani. Un colpo solo ne prende fino a quattro."},
	"maul": {"name": "Maglio di pietra", "kg": 2.5, "size": Vector2i(2, 3), "uses": 30, "text": "Due mani. Molto lento: chi lo prende resta stordito."},
	"maul2": {"name": "Maglio ferrato", "kg": 2.7, "size": Vector2i(2, 3), "uses": 48, "text": "Due mani. Lento: chi lo prende resta stordito."},
	"maul3": {"name": "Spaccaossa", "kg": 3, "size": Vector2i(2, 3), "uses": 75, "text": "Due mani. Il colpo più pesante che ci sia: stordisce."},
	"spear": {"name": "Lancia rozza", "kg": 0.9, "size": Vector2i(1, 4), "uses": 24, "text": "Due mani. Arriva dove le lame non arrivano."},
	"spear2": {"name": "Lancia ferrata", "kg": 1.1, "size": Vector2i(1, 4), "uses": 40, "text": "Due mani. Punta di ferro e arresto: arriva lontano."},
	"spear3": {"name": "Partigiana", "kg": 1.3, "size": Vector2i(1, 4), "uses": 64, "text": "Due mani. Lama larga con due ali: arriva lontano."},
	# pezzi per le armi: si montano nei posti accanto all'equipaggiamento e valgono per ogni arma di quel tipo
	"m_scope": {"name": "Lente da mira", "kg": 0.2, "stack": 10, "col": Color(0.56, 0.62, 0.62), "wear": "gun", "fx": {"aim": 0.15}},
	"m_barrel": {"name": "Canna rigata", "kg": 0.5, "stack": 10, "col": Color(0.56, 0.62, 0.62), "wear": "gun", "fx": {"gun_dmg": 0.08}},
	"m_spring": {"name": "Molla temprata", "kg": 0.2, "stack": 10, "col": Color(0.70, 0.50, 0.28), "wear": "gun", "fx": {"reload": 0.25, "recoil": 0.15}},
	"m_grip": {"name": "Impugnatura antica", "kg": 0.2, "stack": 10, "col": Color(0.44, 0.80, 0.55), "wear": "gun", "fx": {"draw": 0.60, "crit": 0.04}},
	"m_edge": {"name": "Filo d'ossidiana", "kg": 0.3, "stack": 10, "col": Color(0.56, 0.62, 0.62), "wear": "blade", "fx": {"melee_dmg": 0.12, "crit": 0.03}},
	"m_weight": {"name": "Contrappeso di piombo", "kg": 1.0, "stack": 10, "col": Color(0.56, 0.62, 0.62), "wear": "blade", "fx": {"melee_dmg": 0.16, "atk_speed": -0.10}},
	"m_wrap": {"name": "Fasciatura di cuoio", "kg": 0.1, "stack": 10, "col": Color(0.70, 0.50, 0.28), "wear": "blade", "fx": {"atk_speed": 0.12, "guard": 0.15}},
	"m_glyph": {"name": "Runa sul filo", "kg": 0.2, "stack": 10, "col": Color(0.44, 0.80, 0.55), "wear": "blade", "fx": {"hit_mana": 3.0, "spell_dmg": 0.05}},
	"veil": {"name": "Velo di cenere", "kg": 0.1, "stack": 10, "col": Color(0.44, 0.80, 0.55), "wear": "acc", "fx": {"mres": 0.20}},
	"armor": {"name": "Protezioni di gomma", "kg": 2.0, "size": Vector2i(2, 2), "wear": "body", "uses": 60, "text": "Assorbono gran parte dei colpi finché reggono."},
	"lamp": {"name": "Lampada da campo", "kg": 0.3, "stack": 20, "text": "Posala: illumina cinque minuti e tiene lontani i ragni."},
	"serum": {"name": "Siero", "kg": 0.2, "stack": 30, "col": Color(0.66, 0.36, 0.34), "text": "Ridà 60 di vita e cancella fatica, paura e veleno."},
	"sea_meat": {"name":"Carne degli abissi","kg": 0.032,"stack": 60,"col":Color(.46,.69,.66),"text":"Polpa delle creature marine. Cuocila in padella o in pentola."},
	"ichor": {"name":"Icore abissale","kg": 0.012,"stack": 80,"col":Color(.15,.83,.68),"text":"Secrezione luminescente. Con radice e fiala restituisce mana."},
	"meat": {"name": "Carne di bestia", "kg": 0.025, "stack": 60, "col": Color(0.66, 0.30, 0.25), "text": ""},
	# bisogni e cucina (0.28): cosa fanno da mangiati sta in FOOD
	"flask": {"name": "Borraccia", "kg": 0.3, "uses": 4, "text": "Quattro sorsi. In mano, tieni premuto per bere; si riempie con E dove c'è acqua."},
	"water": {"name": "Sorso d'acqua", "kg": 0.0, "col": Color(0.20, 0.50, 0.52)},
	"fire": {"name": "Falò da campo", "kg": 1.4, "stack": 20, "text": "Posalo: scalda, cuoce, fa luce per quattro minuti."},
	"fungus": {"name": "Fungo di grotta", "kg": 0.01, "stack": 60, "col": Color(0.70, 0.52, 0.34)},
	"root": {"name": "Radice amara", "kg": 0.01, "stack": 60, "col": Color(0.42, 0.60, 0.44)},
	"leg": {"name": "Zampa di ragno", "kg": 0.02, "stack": 60, "col": Color(0.52, 0.30, 0.25)},
	# cucina e liquidi (0.42): cosa c'e' in una pentola piena o in una porzione lo dice `d`, vedi Cook
	"moss": {"name": "Muschio dolce", "kg": 0.005, "stack": 60, "col": Color(0.36, 0.55, 0.30), "text": "Sta nell'erba bassa, ogni tanto."},
	"pot": {"name": "Pentola", "kg": 0.9, "size": Vector2i(2, 2), "col": Color(0.56, 0.62, 0.62), "text": "Al fuoco, [E]: sei ingredienti, quattro porzioni. Per zuppe, stufati e infusi."},
	"pan": {"name": "Padella", "kg": 0.6, "size": Vector2i(2, 1), "col": Color(0.56, 0.62, 0.62), "text": "Al fuoco, [E]: sei ingredienti, quattro porzioni. Per arrosti e saltati."},
	"potful": {"name": "Pentola piena", "kg": 1.7, "size": Vector2i(2, 2), "col": Color(0.70, 0.52, 0.34), "text": "In mano, clic per posarla: chi ha una ciotola vuota si serve."},
	"panful": {"name": "Padella piena", "kg": 1.2, "size": Vector2i(2, 1), "col": Color(0.70, 0.52, 0.34), "text": "In mano, clic per posarla: chi ha una ciotola vuota si serve."},
	"bowl": {"name": "Ciotola vuota", "kg": 0.2, "stack": 40, "col": Color(0.58, 0.40, 0.23), "text": "Contiene una porzione, un quarto di pentola o padella. Dopo aver mangiato resta."},
	"dish": {"name": "Porzione", "kg": 0.5, "stack": 10, "col": Color(0.70, 0.52, 0.34), "text": "Tieni premuto per mangiarla. Vale solo l'ultimo piatto mangiato."},
	"vial": {"name": "Ampolla vuota", "kg": 0.01, "stack": 40, "col": Color(0.56, 0.62, 0.62), "text": "Raccoglie un quarto di pozza. Serve anche per distillare."},
	"l_piss": {"name": "Ampolla di urina", "kg": 0.03, "stack": 40, "col": Color(0.70, 0.56, 0.24), "text": "Se ne cava salnitro."},
	"l_blood": {"name": "Ampolla di sangue", "kg": 0.03, "stack": 40, "col": Color(0.46, 0.14, 0.12), "text": "Non chiederti di chi."},
	"l_oil": {"name": "Ampolla d'olio", "kg": 0.03, "stack": 40, "col": Color(0.36, 0.27, 0.13), "text": "Per la padella, per il fuoco, per le lame."},
	"l_sap": {"name": "Ampolla di linfa", "kg": 0.03, "stack": 40, "col": Color(0.19, 0.69, 0.38), "text": "La perdono i funghi. Luccica."},
	"clothes": {"name": "Vestiti", "kg": 0.09, "stack": 10, "size": Vector2i(2, 2), "col": Color(0.72, 0.62, 0.52), "text": "Da smontare."},
	"oldpack": {"name": "Zaino di un morto", "kg": 1.0, "stack": 10, "size": Vector2i(2, 2), "col": Color(0.42, 0.55, 0.46), "use": "mettilo, o cucilo al tuo", "text": "Se non hai uno zaino te lo metti, altrimenti allarga il tuo. Oppure si smonta."},
	# da indossare: wear = posto (Gear.SLOTS), fx = effetti con i nomi di Hero, quick = slot rapidi in piu'
	"coat": {"name": "Giacca imbottita", "kg": 2.2, "size": Vector2i(2, 2), "wear": "body", "fx": {"tough": 0.08, "hp": 10.0, "cold": 0.35}},
	"buckler": {"name": "Scudo di assi", "kg": 1.5, "size": Vector2i(2, 2), "wear": "shield", "uses": 140, "block": 0.80, "text": "Mano sinistra. Tieni il destro per parare, anche proiettili e sputi."},
	"shield": {"name": "Scudo di lamiera", "kg": 2.75, "size": Vector2i(2, 3), "wear": "shield", "uses": 340, "block": 0.92, "text": "Mano sinistra. Para quasi tutto e dura a lungo, ma pesa."},
	"helmet": {"name": "Casco da minatore", "kg": 1.2, "size": Vector2i(2, 2), "wear": "head", "fx": {"tough": 0.06, "fall": 0.03}},
	"hood": {"name": "Cappuccio di stracci", "kg": 0.3, "wear": "head", "fx": {"fear": 0.20, "venom": 0.10, "cold": 0.15, "mres": 0.10}},
	"bandana": {"name": "Bandana bagnata", "kg": 0.1, "wear": "head", "fx": {"heat": 0.40}},
	"gasmask": {"name": "Maschera antigas", "kg": 0.9, "size": Vector2i(2, 1), "wear": "head", "fx": {"toxic": 0.50}},
	"glove": {"name": "Guanto da scalata", "kg": 0.2, "wear": "hand", "fx": {"climb_cost": 0.05, "climb_speed": 0.03, "cold": 0.05}},
	"knuckle": {"name": "Guanto chiodato", "kg": 0.5, "wear": "hand", "fx": {"melee_dmg": 0.07}},
	"trousers": {"name": "Pantaloni rinforzati", "kg": 1.2, "size": Vector2i(1, 2), "wear": "legs", "fx": {"tough": 0.05, "fall": 0.03, "cold": 0.10}},
	"cargo": {"name": "Pantaloni da lavoro", "kg": 0.8, "size": Vector2i(1, 2), "wear": "legs", "fx": {"carry": 0.15, "interact": 0.10, "heat": 0.10}},
	"boots": {"name": "Scarponi", "kg": 1.4, "size": Vector2i(2, 1), "wear": "feet", "fx": {"speed": 0.04, "fall": 0.04, "cold": 0.10}},
	"crampons": {"name": "Ramponi", "kg": 1.6, "size": Vector2i(2, 1), "wear": "feet", "fx": {"climb_cost": 0.12, "speed": -0.03}},
	"belt0": {"name": "Cintura logora", "kg": 0.3, "wear": "belt", "quick": 1},
	"belt": {"name": "Cintura da attrezzi", "kg": 0.7, "size": Vector2i(2, 1), "wear": "belt", "quick": 3},
	"pouch": {"name": "Marsupio", "kg": 0.4, "size": Vector2i(2, 1), "wear": "belt", "quick": 2},
	"key": {"name": "Chiave antica", "kg": 0.1, "stack": 40, "col": Color(0.70, 0.50, 0.28), "text": "Apre una porta sigillata dei villaggi. Poi si spezza."},
	"charm": {"name": "Ninnolo", "kg": 0.1, "col": Color(0.66, 0.36, 0.34), "text": "In una casella ocra dello zaino apre un angolo rosso."},
	"tooth": {"name": "Dente di ragno", "kg": 0.1, "stack": 10, "col": Color(0.70, 0.50, 0.28), "wear": "acc", "fx": {"atk_speed": 0.06}},
	"eye": {"name": "Occhio di vetro", "kg": 0.1, "stack": 10, "col": Color(0.70, 0.50, 0.28), "wear": "acc", "fx": {"crit": 0.05}},
	"compass": {"name": "Bussola rotta", "kg": 0.1, "stack": 10, "col": Color(0.70, 0.50, 0.28), "wear": "acc", "fx": {"luck": 0.08}},
	"medal": {"name": "Medaglia al merito", "kg": 0.1, "stack": 10, "col": Color(0.70, 0.50, 0.28), "wear": "acc", "fx": {"hp": 8.0}},
	"rune": {"name": "Amuleto runico", "kg": 0.1, "stack": 10, "col": Color(0.70, 0.50, 0.28), "wear": "acc", "fx": {"fear": 0.15, "rest": 0.20, "mres": 0.08}},
	"copper": {"name": "Bracciale di rame", "kg": 0.1, "stack": 10, "col": Color(0.70, 0.50, 0.28), "wear": "acc", "fx": {"stamina": 7.0}},
	"casing": {"name": "Bossolo portafortuna", "kg": 0.1, "stack": 10, "col": Color(0.70, 0.50, 0.28), "wear": "acc", "fx": {"reload": 0.10, "gun_dmg": 0.04}},
	"feather": {"name": "Piuma di corvo", "kg": 0.1, "stack": 10, "col": Color(0.70, 0.50, 0.28), "wear": "acc", "fx": {"fall": 0.05}},
	# pozioni, ampolle e reperti da studiare, canti (0.37)
	"p_life": {"name": "Pozione di vita", "kg": 0.3, "stack": 30, "col": Color(0.66, 0.30, 0.25), "text": "Circa 45 di vita in un sorso, di più se sei pratico di Alchimia. Non chiude le ferite."},
	"p_vigor": {"name": "Pozione di vigore", "kg": 0.3, "stack": 30, "col": Color(0.70, 0.50, 0.28), "text": "Fiato pieno, subito."},
	"p_fury": {"name": "Olio di furia", "kg": 0.3, "stack": 30, "col": Color(0.72, 0.42, 0.24)},
	"p_stone": {"name": "Pelle di pietra", "kg": 0.3, "stack": 30, "col": Color(0.56, 0.62, 0.62)},
	"p_sight": {"name": "Occhio di gatto", "kg": 0.3, "stack": 30, "col": Color(0.44, 0.80, 0.55)},
	"p_mana": {"name": "Infuso di luce", "kg": 0.3, "stack": 30, "col": Color(0.20, 0.58, 0.50), "text": "Ridà circa 60 di mana, di più se sei pratico di Alchimia."},
	"acid": {"name": "Fiala d'acido", "kg": 0.3, "stack": 30, "col": Color(0.42, 0.60, 0.44), "text": "Clic per lanciarla: scoppia e brucia tutto ciò che sta vicino."},
	"odd_brew": {"name": "Ampolla senza nome", "kg": 0.3, "stack": 40, "col": Color(0.42, 0.55, 0.46), "text": "In mano, tieni premuto per studiarla."},
	"odd_relic": {"name": "Reperto incrostato", "kg": 0.6, "stack": 20, "col": Color(0.70, 0.50, 0.28), "text": "In mano, tieni premuto per studiarlo. Con più Intelletto si rovina meno."},
	"lute": {"name": "Liuto da viaggio", "kg": 0.5, "size": Vector2i(1, 2), "col": Color(0.70, 0.50, 0.28), "use": "prendi in mano", "text": "Tre canti: tieni B e scegli. Aiutano te e chi ti resta vicino."},
	"s_march": {"name": "Marcia dei vivi", "kg": 0.0, "col": Color(0.70, 0.50, 0.28), "text": "18 mana. Passo e scalata più svelti."},
	"s_war": {"name": "Canto di rissa", "kg": 0.0, "col": Color(0.70, 0.50, 0.28), "text": "18 mana. Colpi, spari e rune più forti."},
	"s_rest": {"name": "Ninna nanna", "kg": 0.0, "col": Color(0.70, 0.50, 0.28), "text": "22 mana. Le ferite si chiudono pian piano, la paura cala. Non sveglia nessuno."},
	"ring": {"name": "Anello dei senza nome", "kg": 0.1, "stack": 10, "col": Color(0.44, 0.80, 0.55), "wear": "acc", "fx": {"mana": 18.0, "spell_dmg": 0.06}},
	"idol": {"name": "Idolo di basalto", "kg": 0.3, "stack": 10, "col": Color(0.44, 0.80, 0.55), "wear": "acc", "fx": {"tough": 0.05, "hp": 12.0}},
	"claw": {"name": "Artiglio inciso", "kg": 0.1, "stack": 10, "col": Color(0.44, 0.80, 0.55), "wear": "acc", "fx": {"melee_dmg": 0.08, "atk_speed": 0.04}},
	"shell": {"name": "Conchiglia fossile", "kg": 0.1, "stack": 10, "col": Color(0.44, 0.80, 0.55), "wear": "acc", "fx": {"fear": 0.18, "mana_regen": 0.14}},
	"horn": {"name": "Corno d'osso", "kg": 0.2, "stack": 10, "col": Color(0.44, 0.80, 0.55), "wear": "acc", "fx": {"song": 0.25, "stamina": 8.0}},
	"seed": {"name": "Seme di luce", "kg": 0.1, "stack": 10, "col": Color(0.44, 0.80, 0.55), "wear": "acc", "fx": {"luck": 0.12, "dark": 0.30}},
	"nail": {"name": "Chiodo nero", "kg": 0.1, "stack": 10, "col": Color(0.66, 0.36, 0.34), "wear": "acc", "fx": {"melee_dmg": 0.13, "gun_dmg": 0.13, "hp": -20.0}},
	"mask": {"name": "Maschera avida", "kg": 0.2, "stack": 10, "col": Color(0.66, 0.36, 0.34), "wear": "acc", "fx": {"luck": 0.35, "need": -0.50}},
	"sack": {"name": "Borsa", "kg": 0.8, "size": Vector2i(2, 2), "col": Color(0.42, 0.55, 0.46), "use": "prendi in mano", "text": "Sedici caselle in più, ma occupa una mano."},
}
const FIRST_PACK := {"out": "pack", "name": "Zaino", "need": {"cloth": 3, "wood": 1}}      ## si parte con le sole tasche
const RECIPES := [
	{"out": "bandage", "need": {"cloth": 2}},
	{"out": "cloth", "need": {"fiber": 2}},
	{"out": "fire", "need": {"wood": 3, "cloth": 1}},
	{"out": "slimebag", "need": {"cloth": 3, "rubber": 1}},
	{"out": "boom", "n": 2, "need": {"stone": 2, "powder": 1}},
	{"out": "bullets", "n": 12, "need": {"metal": 1, "powder": 1}},
	{"out": "shells", "n": 5, "need": {"metal": 1, "powder": 1, "cloth": 1}},
	{"out": "piton", "n": 2, "need": {"metal": 2}},
	{"out": "rope", "need": {"cloth": 5, "rubber": 1}},
	{"out": "ladder", "need": {"wood": 5, "metal": 1}},
	{"out": "lamp", "need": {"parts": 1, "rubber": 1}},
	{"out": "battery", "need": {"parts": 2, "metal": 1}},
	{"out": "foamcan", "need": {"rubber": 2, "powder": 1}},
	{"out": "club", "need": {"wood": 2, "metal": 1}},
	{"out": "blade", "need": {"metal": 2, "cloth": 1}},
	{"out": "staff", "need": {"wood": 3, "exotic": 1}},
	{"out": "spear", "need": {"wood": 4, "metal": 1}},
	{"out": "axe", "need": {"wood": 3, "metal": 3, "cloth": 1}},
	{"out": "maul", "need": {"wood": 3, "metal": 4, "cloth": 1}},
	# da mischia, un gradino alla volta: si parte dalla precedente, anche consumata
	{"out": "club2", "need": {"club": 1, "metal": 4, "rubber": 1}},
	{"out": "blade2", "need": {"blade": 1, "metal": 4, "cloth": 2}},
	{"out": "spear2", "need": {"spear": 1, "metal": 4, "wood": 1}},
	{"out": "axe2", "need": {"axe": 1, "metal": 6, "cloth": 1}},
	{"out": "maul2", "need": {"maul": 1, "metal": 8, "wood": 1}},
	{"out": "club3", "need": {"club2": 1, "metal": 7, "exotic": 1}},
	{"out": "blade3", "need": {"blade2": 1, "metal": 6, "exotic": 1}},
	{"out": "spear3", "need": {"spear2": 1, "metal": 7, "exotic": 1}},
	{"out": "axe3", "need": {"axe2": 1, "metal": 9, "exotic": 1}},
	{"out": "maul3", "need": {"maul2": 1, "metal": 11, "exotic": 1}},
	{"out": "bow", "need": {"wood": 4, "cloth": 2, "rubber": 1}},
	{"out": "crossbow", "need": {"wood": 3, "metal": 3, "parts": 1, "rubber": 1}},
	{"out": "pistol2", "need": {"pistol": 1, "metal": 4, "parts": 2}},
	{"out": "pistol3", "need": {"pistol2": 1, "metal": 7, "parts": 3, "exotic": 1}},
	{"out": "shotgun2", "need": {"shotgun": 1, "metal": 5, "wood": 2, "parts": 1}},
	{"out": "shotgun3", "need": {"shotgun2": 1, "metal": 9, "parts": 3, "exotic": 1}},
	{"out": "arrow", "n": 6, "need": {"wood": 1, "metal": 1}},
	{"out": "m_scope", "need": {"parts": 2, "metal": 1}},
	{"out": "m_spring", "need": {"metal": 3}},
	{"out": "m_weight", "need": {"metal": 4}},
	{"out": "m_wrap", "need": {"cloth": 3, "rubber": 1}},
	{"out": "m_glyph", "need": {"exotic": 2, "metal": 1}},
	{"out": "pickaxe", "need": {"wood": 2, "metal": 3}},
	{"out": "pick", "need": {"wood": 4, "metal": 8, "rubber": 2}},
	{"out": "hook", "need": {"metal": 3, "cloth": 3}},
	{"out": "buckler", "need": {"wood": 4, "metal": 1}},
	{"out": "shield", "need": {"metal": 7, "rubber": 2}},
	{"out": "armor", "need": {"rubber": 4, "cloth": 2}},
	{"out": "serum", "need": {"exotic": 2, "cloth": 1}},
	{"out": "pack", "name": "Zaino più grande", "need": {"cloth": 6, "rubber": 2}},
	# scheda dei vestiti
	{"out": "belt", "need": {"cloth": 3, "metal": 2}},
	{"out": "pouch", "need": {"cloth": 3, "rubber": 1}},
	{"out": "glove", "need": {"cloth": 2, "rubber": 1}},
	{"out": "knuckle", "need": {"cloth": 1, "metal": 2}},
	{"out": "hood", "need": {"cloth": 3}},
	{"out": "bandana", "need": {"cloth": 2}},
	{"out": "helmet", "need": {"metal": 4, "rubber": 1}},
	{"out": "coat", "need": {"cloth": 7}},
	{"out": "trousers", "need": {"cloth": 4, "rubber": 1}},
	{"out": "cargo", "need": {"cloth": 5}},
	{"out": "boots", "need": {"cloth": 2, "rubber": 3}},
	{"out": "crampons", "need": {"metal": 4, "rubber": 2}},
	{"out": "charm", "need": {"exotic": 1, "metal": 1}},
	# da cucina e da alchimista. "water" sono sorsi della borraccia; i piatti si compongono al fuoco (Cook, CookUi)
	{"out": "bowl", "n": 2, "need": {"wood": 1}},
	{"out": "pan", "need": {"metal": 2, "wood": 1}},
	{"out": "pot", "need": {"metal": 4}},
	{"out": "vial", "n": 2, "need": {"rubber": 1}},
	# coi liquidi delle pozze: l'ampolla resta, se cio' che si fa non e' a sua volta un'ampolla
	{"out": "fire", "n": 2, "need": {"wood": 2, "l_oil": 1}},
	{"out": "powder", "n": 3, "need": {"l_piss": 1, "wood": 1}},
	# alchimia: serve un fuoco vicino
	{"out": "p_life", "need": {"fungus": 2, "root": 1, "l_blood": 1}},
	{"out": "p_vigor", "need": {"root": 2, "meat": 1, "water": 1, "vial": 1}},
	{"out": "p_fury", "need": {"leg": 2, "powder": 1, "l_oil": 1}},
	{"out": "p_stone", "need": {"fungus": 1, "metal": 2, "l_piss": 1}},
	{"out": "p_sight", "need": {"fungus": 1, "leg": 1, "l_sap": 1}},
	{"out": "p_mana", "need": {"root": 1, "exotic": 1, "l_sap": 1}},
	{"out": "p_mana", "need": {"ichor": 1, "root": 1, "vial": 1}},      # la via di chi caccia nell'acqua
	{"out": "acid", "need": {"leg": 1, "powder": 1, "l_piss": 1}},
	{"out": "lute", "need": {"wood": 4, "metal": 1, "cloth": 1}},
]
## Cio' che si mangia o si beve. food, drink, warm: punti ridati; hp vita, rest fatica tolta, venom veleno preso.
## time e fx: pasto cucinato, che per quei secondi da' gli effetti (nomi di Hero). Uno solo per volta: l'ultimo sostituisce.
const FOOD := {
	"ration": {"food": 45.0, "rest": 28.0},
	"dish": {"time": 300.0},      # il resto lo dice Cook.food(d)
	"flask": {"drink": 30.0},
	"sea_meat": {"food":14.0,"venom":8.0},
	"meat": {"food": 12.0, "venom": 10.0},
	"leg": {"food": 8.0, "venom": 10.0},
	"fungus": {"food": 8.0},
	"root": {"food": 5.0, "drink": 6.0},
	"moss": {"food": 3.0, "drink": 3.0},
}
## Pozioni: hp, stamina e mana ridati subito; time e fx: effetti a tempo. Diverse si sommano, due uguali no.
const POTIONS := {
	"p_life": {"hp": 45.0},
	"p_vigor": {"stamina": 200.0, "time": 120.0, "fx": {"stamina": 12.0, "climb_cost": 0.08}},
	"p_fury": {"time": 90.0, "fx": {"melee_dmg": 0.14, "gun_dmg": 0.11, "spell_dmg": 0.11}},
	"p_stone": {"time": 120.0, "fx": {"tough": 0.13, "clot": 0.25}},
	"p_sight": {"time": 180.0, "fx": {"dark": 0.9, "fear": 0.20}},
	"p_mana": {"mana": 60.0},
}
const SIP := 1.2                   ## secondi per berla
const ACID := {"dmg": 55.0, "r": 2.8, "v": 17.0}
const ODD := {"corpse": Vector2(0.14, 0.05), "crate": Vector2(0.10, 0.05), "stash": Vector2.ZERO}      ## ampolle e reperti da studiare, per tipo di cassa
const RELICS := ["ring", "idol", "claw", "shell", "horn", "seed", "nail", "mask", "veil"]
const STUDY := 6.0
const STUDY_LIT := 1.6             ## accanto a un fuoco si studia tanto piu' in fretta
const SHOPS := Vector3(0.3, 2, 10)      ## mercanti per hall, almeno, al massimo
const SHOP_HALL := 16.0            ## raggio delle hall in cui si cerca prima il posto per un mercante...
const SHOP_LEAST := 14.0           ## ...e sotto cui non se ne mette mai
const CAVE_CUT := 0.6              ## quota del valore a cui il mercante nella grotta compra i tesori
const APPRAISE := 40               ## crediti: al campo te lo dice il mercante...
const APPRAISE_WIT := 0.2          ## ...che ne sa cosi'
## Canti: aura attorno a chi canta, lo segue. Il Carisma li rafforza e li allunga.
const SONGS := {
	"s_march": {"mana": 18.0, "fx": {"speed": 0.04, "climb_speed": 0.08, "climb_cost": 0.05}},
	"s_war": {"mana": 18.0, "fx": {"melee_dmg": 0.08, "gun_dmg": 0.08, "spell_dmg": 0.08, "atk_speed": 0.04}},
	"s_rest": {"mana": 22.0, "fx": {"regrow": 0.12, "fear": 0.22, "mana_regen": 0.08}},
}
const SONG_TIME := 45.0
const SONG_R := 14.0
const SONG_HEARD := 18.0           ## fin qui sveglia gli zombie, ninna nanna esclusa
## Bisogni: fame e sete vanno da 100 (a posto) a 0, il calore da -100 (gelo) a 100 (arsura).
const HUNGER := 4.608              ## punti al minuto: quadruplicata nella 0.43, -20% nella 0.46, a tre quinti nella 0.63, richieste del committente
const THIRST := 11.52
const NEED_LOW := 35.0             ## sotto qui si comincia a sentirne il peso
const NEED_HURT := 0.2             ## vita al secondo a zero, o gelati, o arsi...
const NEED_FLOOR := 25.0           ## ...ma da soli non uccidono: sotto questa vita si fermano
const CLIMATE := [0.0, -12.0, -60.0, 60.0]      ## per bioma: gallerie, roccia viva, ghiaccio, viscere
const WET_COLD := 45.0             ## fradici si ha piu' freddo, e meno caldo
const DRY_TIME := 45.0
const TEMP_RATE := 0.5             ## punti al secondo verso il clima del posto
const FIRE_WARM := 5.0             ## idem accanto a un fuoco
const TEMP_LOW := 30.0             ## da qui il freddo e il caldo pesano
const FIRE_R := 6.0                ## scalda fin qui
const COOK_R := 4.5
const FIRE_LIFE := 240.0
const DIRTY := 0.35                ## bere a mani nude: probabilita' di avvelenarsi
const ICON_FAR := 11.0             ## metri entro cui si vede se un gruppo e' ostile: da lontano tradiva dove stava andando (0.63)
const LEG_DROP := 0.35             ## ragni che lasciano una zampa buona
const SHROOMS := 0.14              ## funghi da mangiare e radici, probabilita' per blocco di pavimento
const ROOTS := 0.12
## Vestiti e accessori: quota di cadaveri e di casse che ne hanno (in superficie, sul fondo), e quante volte e' un accessorio.
const WEAR_FIND := {"stash": Vector2.ZERO, "corpse": Vector2(0.45, 0.65), "crate": Vector2(0.12, 0.22)}
const WEAR_ACC := 0.3
const WEAR_COMMON := ["glove", "glove", "knuckle", "hood", "bandana", "helmet", "gasmask", "trousers", "cargo", "boots", "coat", "belt", "pouch", "buckler", "buckler", "shield"]
const WEAR_RARE := ["tooth", "eye", "compass", "medal", "rune", "copper", "casing", "feather", "charm", "charm"]
## Smontare: cosa si ricava.
const SCRAP := {
	"pot": {"metal": 2}, "pan": {"metal": 1}, "l_piss": {"vial": 1}, "l_blood": {"vial": 1}, "l_oil": {"vial": 1}, "l_sap": {"vial": 1}, "dish": {"bowl": 1}, "potful": {"pot": 1}, "panful": {"pan": 1},
	"clothes": {"cloth": 3, "rubber": 1}, "oldpack": {"cloth": 4, "rubber": 1}, "sack": {"cloth": 3},
	"slimebag": {"cloth": 1}, "rope": {"cloth": 3}, "ladder": {"wood": 3, "metal": 1}, "piton": {"metal": 1}, "battery": {"parts": 1},
	"pistol": {"metal": 2, "parts": 1}, "pistol2": {"metal": 4, "parts": 2}, "pistol3": {"metal": 6, "parts": 3}, "shotgun": {"metal": 3, "wood": 1}, "shotgun2": {"metal": 5, "wood": 1, "parts": 1}, "shotgun3": {"metal": 8, "wood": 1, "parts": 2}, "club": {"wood": 1}, "club2": {"wood": 1, "metal": 2}, "club3": {"wood": 1, "metal": 5}, "blade": {"metal": 1}, "blade2": {"metal": 3}, "blade3": {"metal": 5}, "axe2": {"wood": 1, "metal": 4}, "axe3": {"wood": 1, "metal": 8}, "maul2": {"wood": 1, "metal": 6}, "maul3": {"wood": 1, "metal": 10}, "spear2": {"wood": 2, "metal": 2}, "spear3": {"wood": 2, "metal": 5}, "bow": {"wood": 2, "cloth": 1}, "crossbow": {"wood": 1, "metal": 2, "parts": 1}, "axe": {"wood": 1, "metal": 1}, "maul": {"wood": 1, "metal": 2}, "spear": {"wood": 2, "metal": 1}, "pick": {"metal": 1}, "pickaxe": {"metal": 1, "wood": 1}, "machete": {"metal": 1}, "hook": {"metal": 2, "cloth": 1}, "armor": {"rubber": 2},
	"coat": {"cloth": 4}, "helmet": {"metal": 2}, "hood": {"cloth": 1}, "bandana": {"cloth": 1}, "fire": {"wood": 2}, "gasmask": {"rubber": 2, "parts": 1}, "glove": {"cloth": 1}, "knuckle": {"metal": 1}, "trousers": {"cloth": 2}, "cargo": {"cloth": 3}, "boots": {"rubber": 2}, "crampons": {"metal": 2}, "belt": {"cloth": 2, "metal": 1}, "pouch": {"cloth": 2},
	"buckler": {"wood": 2}, "shield": {"metal": 3}, "lamp": {"parts": 1}, "foam": {"metal": 2, "parts": 2, "rubber": 1}, "staff": {"wood": 2}, "L3": {"exotic": 1}, "L5": {"exotic": 1},
}
const MELEE := {
	# tre livelli (0.46): i primi sotto le armi della 0.45, i secondi circa uguali, i terzi poco sopra. Prima le migliori: V prende la prima che c'e'
	"club3": {"dmg": 74.0, "cool": 0.64}, "blade3": {"dmg": 50.0, "cool": 0.39}, "club2": {"dmg": 56.0, "cool": 0.68}, "blade2": {"dmg": 38.0, "cool": 0.42},
	"club": {"dmg": 42.0, "cool": 0.72}, "blade": {"dmg": 28.0, "cool": 0.45}, "machete": {"dmg": 27.0, "cool": 0.55}, "staff": {"dmg": 0.0, "cool": 0.6},      # 0 = non colpisce: para soltanto, e lancia le rune (0.63, committente)
	# a due mani: "land" = quando arriva, "cost" = stamina, "reach" = metri, "arc" = quanti ne prende, "stun" = stordisce
	"axe3": {"dmg": 98.0, "cool": 0.92, "land": 0.20, "cost": 11.0, "reach": 2.8, "arc": 4}, "axe2": {"dmg": 74.0, "cool": 0.98, "land": 0.20, "cost": 11.0, "reach": 2.8, "arc": 3}, "axe": {"dmg": 56.0, "cool": 1.05, "land": 0.20, "cost": 11.0, "reach": 2.8, "arc": 2},
	"maul3": {"dmg": 158.0, "cool": 1.25, "land": 0.27, "cost": 15.0, "reach": 2.7, "stun": true}, "maul2": {"dmg": 118.0, "cool": 1.32, "land": 0.27, "cost": 15.0, "reach": 2.7, "stun": true}, "maul": {"dmg": 88.0, "cool": 1.4, "land": 0.27, "cost": 15.0, "reach": 2.7, "stun": true},
	"spear3": {"dmg": 74.0, "cool": 0.71, "land": 0.14, "cost": 8.0, "reach": 3.7}, "spear2": {"dmg": 56.0, "cool": 0.75, "land": 0.14, "cost": 8.0, "reach": 3.7}, "spear": {"dmg": 42.0, "cool": 0.78, "land": 0.14, "cost": 8.0, "reach": 3.7},
	"pickaxe": {"dmg": 42.0, "cool": 0.85, "land": 0.18, "cost": 9.0}, "fist": {"dmg": 20.0, "cool": 0.42, "cost": 4.0, "reach": 2.2}}      ## con V si usa la prima che hai. Ragni piccoli: 50 di vita
# --- Parata (0.32) ---
const GUARD_ARC := 0.35            ## coseno: si para cio' che arriva da davanti, circa 70 gradi per lato
const GUARD_WEAPON := 0.5          ## quota parata con la sola arma; proiettili e sputi vogliono lo scudo
const GUARD_FIST := 0.25           ## a mani nude si para poco
const GUARD_TWO := 0.65            ## con un'arma a due mani
const GUARD_COST := {"weapon": 1.1, "buckler": 0.7, "shield": 0.5}     ## stamina per ogni danno fermato
const GUARD_SPEED := 0.6           ## passo in guardia
const CLICK := 0.2                 ## secondi: il destro piu' corto afferra o lascia, piu' lungo para o estrae l'arma in parete
const PARRY := 0.22                ## secondi dall'alzata in cui la parata e' perfetta
const PARRY_REST := 0.7            ## fra un'alzata e l'altra, o non vale: niente raffiche di clic
const PARRY_STUN := 1.6            ## chi ha colpito resta scoperto
const RIPOSTE := 0.5               ## danno in piu' del primo colpo dopo una parata perfetta
const GUARD_BROKEN := 1.2          ## senza fiato la guardia cede per un po'
# --- Magia ---
const MANA := 40.0                 ## mana di chiunque; l'Intelletto ne aggiunge 15 a punto (concept)
const MANA_REGEN := STAMINA_REGEN / 20.0      ## al secondo, solo dopo MANA_WAIT secondi senza lanciare: un ventesimo del fiato (0.44). Lo alza lo Spirito
const MANA_WAIT := 5.0
const MANA_REST := 3.0             ## seduti a un fuoco torna tanto piu' in fretta, e subito
const RUNE_REST := 60.0            ## secondi perche' un altro soffio, o un'altra scorza, valga di nuovo per intero sulla stessa persona
const RUNE_STALE := 0.10           ## quota che vale subito dopo
const HEAL_OTHERS := 0.6           ## il soffio cura chi lancia; ai compagni arriva questa quota
const STAFF := 1.2                 ## il bastone fra le proprie cose rinforza le rune
## Rune lanciate prima che la carica sia piena (0.51, richiesta del committente). A 1 tutto; appena sotto CAST_CUT, e da li' giu' fin quasi a niente.
const CAST_CUT := 0.7
const CAST_BEND := 1.6             ## quanto in fretta cala: a meta' carica resta un quarto scarso
const CAST_LEAST := 0.1            ## sotto non parte: un clic scappato non costa mana
## Volo di braci e lumi: a carica piena dritti fino a BOLT_FLAT metri, poi scendono; altrimenti piu' lenti e in caduta da subito.
const BOLT_SPEED := 27.0
const BOLT_SLOW := Vector2(9.0, 23.0)      ## velocita' a carica zero, e appena sotto il pieno
const BOLT_FLAT := 40.0
const BOLT_FALL := 8.0             ## meno di GRAVITY: arco piu' teso di quello dei sassi
const ORBS := 3                    ## lumi accesi per ciascuno
const ORB_R := 12.0
const FEATHER_FALL := 0.75         ## con la piuma si precipita con tre quarti del peso: aiuta, non salva (0.43)
const ALTAR := 200000              ## indici degli altari in Net.opened
const ALTAR_R := 12.0
const ALTARS := Vector3(0.30, 0.06, 4.0)     ## probabilita' per hall, per sala, quanti al massimo. Uno c'e' sempre
## mana, attesa dopo il lancio; cast secondi di carica col mouse premuto, piu' lunghi piu' la runa conta; dmg danno, r raggio o portata, hp vita o scorza, time secondi
const RUNES := {
	"r_fire": {"mana": 10.0, "cool": 0.55, "cast": 0.9, "dmg": 34.0, "r": 2.4},
	"r_slide": {"mana": 24.0, "cool": 0.9, "cast": 1.6, "dmg": 42.0, "r": 7.0},
	"r_light": {"mana": 12.0, "cool": 0.6, "cast": 0.5, "r": 24.0, "time": 90.0},
	"r_heal": {"mana": 45.0, "cool": 1.6, "cast": 1.5, "hp": 17.0, "r": 6.0},
	"r_feather": {"mana": 26.0, "cool": 0.8, "cast": 0.6, "r": 8.0, "time": 14.0},
	"r_bark": {"mana": 36.0, "cool": 1.0, "cast": 1.2, "hp": 18.0, "r": 6.0, "time": 30.0},
}
const CRIT := 0.05                 ## probabilita' di critico di un esploratore, prima di attributi e perk
const CRIT_MULT := 1.75
const XP_HIT := 0.1                ## esperienza per punto di danno
const ARMOR := 60.0                ## punti di protezione di un set nuovo
const ARMOR_SOAK := 0.75           ## quota dei colpi che va sulle protezioni
const SACK_CLIMB := 1.35           ## arrampicarsi con una borsa in mano costa di piu'
const HOOK_REACH := 20.0
const ROPE_UNTIE := 3.2            ## la corda si toglie solo entro questi metri dal picchetto a cui e' legata, mai dal basso
const PICK_PULL := 0.5             ## secondi di trazione a 4.2 m/s
const PILES := Vector3(3.0, 0.6, 0.4)      ## mucchi di rifiuti da frugare: per hall, probabilita' per sala, per galleria
const RARE := 0.12                 ## quota di mucchi con qualcosa di interessante
const DIG := 1 << 40               ## indici della spazzatura scavata in Net.opened, vedi CaveWorld.digs
## Tutto si rompe (vedi Junk: al massimo due colpi), ma solo questa quota contiene qualcosa. I mucchi da frugare sempre. La sceglie l'host nella sandbox.
const LOOTS := [0.12, 0.25, 0.5, 1.0]
const VEINS := 0.18                ## vene di minerale, probabilita' per blocco di pavimento: si aprono solo col piccone
const VEIN_KINDS := {"v_iron": 0.55, "v_salt": 0.30, "v_gem": 0.15}
const PEBBLES := 22.0              ## gruppi di sassi sciolti per blocco di pavimento
const STONES := 0.55               ## probabilita' di una pietra da lancio per blocco di pavimento
const GLADES := 0.05               ## idem per le aiuole di fiori luminosi
const RECESS := Vector3(0.35, 0.16, 0.12)      ## rientranze: due tentativi per hall, uno per sala, uno ogni cinquanta metri di galleria
const HOMES := Vector3(0.4, 0.28, 0.75)       ## case: probabilita' per hall, per sala, per rientranza
const FRONTS := Vector2(0.45, 0.14)            ## facciate scolpite in parete: probabilita' per hall, per sala alta
const STATUES := Vector3(0.85, 0.3, 0.9)     ## statue: probabilita' per hall, per sala larga, che in una hall sia un colosso
const POOLS := Vector2(0.5, 0.12)  ## pozze di melma: per hall, per sala
## Pozze di liquidi (concept, 0.42): fino a quattro quarti, un'ampolla vuota ne prende uno. Quanto spesso capita ciascuno.
const LIQUIDS := {"l_piss": 3.0, "l_blood": 2.5, "l_oil": 2.5, "l_sap": 2.0}
const LIQUID_NAME := {"l_piss": "Pozza di urina", "l_blood": "Pozza di sangue", "l_oil": "Pozza d'olio", "l_sap": "Pozza di linfa"}
const PUDDLES := Vector3(0.9, 0.18, 0.05)      ## tentativi per hall, per sala, per galleria
const LIQ := 700000                ## indici in Net.opened: quattro per pozza, uno per ogni quarto preso
const MOSS := 0.12                 ## quanta erba bassa lascia muschio da mangiare
const POOL_WAIT := 90.0            ## secondi prima di poter riattingere alla stessa pozza
const STONE_SPEED := 19.0
const STONE_DAMAGE := 26.0
const STONE_COOL := 0.45
const HEAP := 100000               ## indici dei mucchi in Net.opened, oltre quelli delle casse
## Pesi di cio' che si trova frugando.
const WOOD := 3                    ## il legno si trova a tre pezzi per volta: il triplo, senza togliere posto agli altri materiali (0.56)
const FIBER := 0.30                ## quanta erba tagliata, mucchietti bassi compresi, lascia una fibra
const JUNK := {"metal": 4.0, "cloth": 3.5, "wood": 3.0, "rubber": 2.5, "parts": 2.0, "powder": 1.8}

## Tutto cio' che si impugna: la rotella li scorre in quest'ordine.
const HAND_ITEMS := ["pistol", "shotgun", "machete", "pick", "rope", "ladder", "ration", "bandage", "foam", "lamp", "hook", "serum", "club", "blade", "piton", "slimebag",
	"flask", "fire", "meat", "leg", "fungus", "root", "staff", "r_fire", "r_slide", "r_light", "r_heal", "r_feather", "r_bark",
	"p_life", "p_vigor", "p_fury", "p_stone", "p_sight", "p_mana", "acid", "odd_brew", "odd_relic", "s_march", "s_war", "s_rest", "bow", "crossbow", "axe", "maul", "spear", "pickaxe", "fist", "moss", "dish", "potful", "panful", "pistol2", "pistol3", "shotgun2", "shotgun3",
	"club2", "club3", "blade2", "blade3", "axe2", "axe3", "maul2", "maul3", "spear2", "spear3", "sea_meat"]
## Tenendo premuto Q o B si apre un ventaglio con questi. G non ne ha: gira fra le borse porta melma (Sling).
const WHEELS := {"piton": ["piton", "rope", "ladder", "pick", "hook"], "rune": ["r_fire", "r_slide", "r_light", "r_heal", "r_feather", "r_bark", "s_march", "s_war", "s_rest"]}
## Slot rapidi 1..8 (concept): li riempie chi gioca, quanti sono lo dice la cintura. Queste cose, in quest'ordine, occupano
## da sole gli slot vuoti; il resto sta gia' nel ventaglio di Q.
const QUICK := ["machete", "club3", "blade3", "axe3", "maul3", "spear3", "club2", "blade2", "axe2", "maul2", "spear2", "club", "blade", "axe", "maul", "spear", "staff", "pistol3", "pistol2", "pistol", "shotgun3", "shotgun2", "shotgun", "bow", "crossbow", "r_fire", "bandage", "ration", "flask", "serum", "lamp", "s_march", "p_life", "pickaxe", "foam", "fire"]
const WHEEL_HOLD := 0.2            ## secondi: sotto e' un tocco

## Si prepara solo accanto a un fuoco.
static func hot(k: String) -> bool: return POTIONS.has(k) or k == "acid"
## Occupa un'ampolla: chi la prepara con un liquido non se la vede tornare.
static func vialed(k: String) -> bool: return hot(k)
## Si lancia o si canta: col clic non e' un colpo in mischia.
static func cast(k: String) -> bool: return RUNES.has(k) or SONGS.has(k) or k == "acid"

## Scheda di un oggetto qualsiasi. I bottini sono "L0", "L1"...
static func info(k: String) -> Dictionary:
	if k == "fist": return FIST
	if ITEMS.has(k): return ITEMS[k]
	if THINGS.has(k): return THINGS[k]
	return LOOT[int(k.substr(1))]

static func list(d: Dictionary) -> String:
	var out := []
	for k in d: out.append(info(k).name + (" ×%d" % d[k] if d[k] > 1 else ""))
	return ", ".join(out)

const LOOT := [
	{"name": "Moneta senza volto", "kg": 0.3, "stack": 10, "val": 25, "size": Vector2i(1, 1), "col": Color(0.70, 0.50, 0.28), "text": "Bottino: vale solo se torni in superficie."},
	{"name": "Idolo runico", "kg": 3.5, "stack": 10, "val": 110, "size": Vector2i(1, 2), "col": Color(0.70, 0.50, 0.28), "text": "Bottino: vale solo se torni in superficie."},
	{"name": "Cristallo nero", "kg": 6.0, "stack": 10, "val": 170, "size": Vector2i(2, 2), "col": Color(0.70, 0.50, 0.28), "text": "Bottino: vale solo se torni in superficie."},
	{"name": "Maschera d'osso", "kg": 1.2, "stack": 10, "val": 80, "size": Vector2i(2, 1), "col": Color(0.70, 0.50, 0.28), "text": "Bottino: vale solo se torni in superficie."},
	{"name": "Cuore di pietra", "kg": 11.0, "stack": 10, "val": 320, "size": Vector2i(2, 2), "col": Color(0.70, 0.50, 0.28), "text": "Bottino: vale solo se torni in superficie."},
	{"name": "Dente di qualcosa", "kg": 2.0, "stack": 10, "val": 65, "size": Vector2i(1, 1), "col": Color(0.70, 0.50, 0.28), "text": "Bottino: vale solo se torni in superficie."},
]

## Nube (0.43, richiesta del committente): "difficile" e' la facile di prima; "facile" parte dopo 40 minuti, quanto e' lungo il livello non conta;
## "medio" sta a meta'. Una volta partita scende sempre alla stessa velocita'.
const CLOUD_NAMES := ["facile", "medio", "difficile", "spenta (per prove)"]
const CLOUD_OFF := 3
const CLOUDS := [1.0, 0.5, 0.0, 1000.0]      ## quanto ci si avvicina ai 40 minuti di attesa
const CLOUD_WAIT := 2400.0
static func _hard_grace(size: float) -> float: return (FOG_GRACE.x + FOG_GRACE.y * size) * 240.0
static func grace_seconds(size: float, cloud := 2) -> float:
	var g := _hard_grace(size)
	return g + maxf(0.0, CLOUD_WAIT - g) * CLOUDS[cloud]
static func level_seconds(size: float, cloud := 2) -> float:
	return grace_seconds(size, cloud) + (LEVEL_MINUTES.x + LEVEL_MINUTES.y * size) * 120.0 - _hard_grace(size)
## La discesa e' una sola: dal primo seme escono tutti quelli sotto.
static func below(s: int) -> int: return hash([s, "sotto"]) % 1000000 + 1
static func size_of_level(_level: int) -> float: return SPAN
