class_name Hero
extends RefCounted
## L'esploratore: professione, attributi, maestrie e perk (concept, 0.26). I dati stanno in `d`, che e' profile.hero:
## {name, job, at {attributo: punti}, m {maestria: [livello, esperienza]}, perks [id], ban [id], pend [{m, ep, cards}], down, best, runs}
## Con `d` vuoto (nessun esploratore, o prove) tutto vale come prima: attributi a BASE, niente esperienza.
## Vive solo sul PC di chi gioca: in rete non viaggia nulla, il danno mandato all'host e' gia' quello finale.

const BASE := 5
const TOP := 12                ## massimo di un attributo alla creazione
const STEP := 5                ## una scelta di carte ogni tanti livelli
const BIG := 50                ## a questi livelli una carta epica e' garantita
const BOOST := 0.5             ## esperienza in piu' per ogni punto iniziale nella maestria...
const BOOST_MAX := 2.0         ## ...fino a +200%

## Attributi: [nome, cosa fa, {effetto: quanto per punto oltre BASE}]
const ATTR := {
	"forza": ["Forza", "Danno in mischia, peso trasportabile, colpi parati", {"melee_dmg": 0.06, "carry": 0.06, "block": 0.5}],
	"agilita": ["Agilità", "Passo, scalata, danno a distanza", {"speed": 0.012, "climb_speed": 0.02, "climb_cost": 0.025, "gun_dmg": 0.04}],
	"costituzione": ["Costituzione", "Vita, stamina, resistenza a colpi, veleno, sangue perso, fame, freddo e caldo", {"hp": 6.0, "stamina": 3.0, "tough": 0.02, "venom": 0.06, "clot": 0.06, "need": 0.05, "cold": 0.04, "heat": 0.04}],
	"destrezza": ["Destrezza", "Velocità d'attacco, critici, estrazione, ricarica e tiro con l'arco, cadute, lanci", {"draw": 0.06, "atk_speed": 0.03, "crit": 0.02, "reload": 0.05, "fall": 0.05, "throw": 0.06}],
	"intelletto": ["Intelletto", "Mana, forza delle rune. Canti più forti. Studi meglio i reperti, impari più in fretta, sprechi meno", {"song": 0.03, "mana": 15.0, "lore": 0.06, "spell_dmg": 0.04, "spell_crit": 0.01, "xp": 0.04, "save": 0.02}],
	"spirito": ["Spirito", "Mana che ritorna, altari e teletrasporto più rapidi, cure ricevute, riposo, sangue freddo, resistenza alla magia, canti più forti", {"song": 0.03, "mres": 0.04, "mana_regen": 0.08, "touch": 0.06, "heal": 0.05, "rest": 0.08, "fear": 0.06}],
	"carisma": ["Carisma", "Fortuna: carte rare e bottino. Prezzi migliori, effetti che durano di più", {"rare": 0.04, "luck": 0.02, "buff": 0.06, "price": 0.03}],
	"intraprendenza": ["Intraprendenza", "Velocità di ogni gesto: cure, serrature, trappole, soccorso", {"interact": 0.06}],
}
## Maestrie: [nome, come si allena, {effetto: quanto per livello}]
const MAST := {
	"melee": ["Armi in mischia", "colpendo i mostri con le lame", {"melee_dmg": 0.01}],
	"fuoco": ["Armi a distanza", "sparando e tirando frecce ai mostri", {"gun_dmg": 0.01}],
	"rune": ["Rune", "lanciando rune, cantando e toccando gli altari", {"spell_dmg": 0.01, "song": 0.01}],
	"medicina": ["Medicina", "curandoti e rianimando", {"heal": 0.01}],
	"foraging": ["Foraging", "frugando casse, mucchi e piante", {"luck": 0.01}],
	"mining": ["Mining", "aprendo vene di minerale col piccone", {"dig_luck": 0.01}],
	"cucina": ["Cucina", "cucinando e mangiando", {"food": 0.02}],
	"alchimia": ["Alchimia", "con pozioni, siero e melma", {"slime": 0.01, "brew": 0.01}],
	"crafting": ["Crafting", "costruendo e smontando", {"save": 0.008}],
}
## Quanto conta la mano (0.41): ogni voce va dal valore di chi non ha mai provato a quello di un maestro, seguendo grade().
## Si moltiplica per il resto. Senza esploratore vale 1.
const SKILL := {
	"melee_dmg": ["melee", 0.75, 1.40], "atk": ["melee", 0.90, 1.20],
	"gun_dmg": ["fuoco", 0.80, 1.35], "spread": ["fuoco", 2.40, 0.65], "kick": ["fuoco", 2.60, 0.65], "reload": ["fuoco", 0.75, 1.30],
	"spell_dmg": ["rune", 0.55, 1.55], "mana_regen": ["rune", 0.35, 1.70], "mana_wait": ["rune", 1.60, 0.70], "song": ["rune", 0.60, 1.50], "last": ["rune", 0.60, 1.30],
	"heal": ["medicina", 0.70, 1.35], "care": ["medicina", 0.80, 1.50],
	"food": ["cucina", 0.75, 1.35], "brew": ["alchimia", 0.75, 1.35],
}
const LEARN := 14.0            ## livelli per imparare i due terzi del mestiere
## Attributi delle professioni fino alla 0.40: servono a riportare gli esploratori gia' creati (vedi _retune).
const JOBS_OLD := {
	"guerriero": {"forza": 3, "costituzione": 3, "destrezza": 1, "agilita": 1}, "veterano": {"agilita": 3, "destrezza": 3, "costituzione": 1, "intraprendenza": 1},
	"sciamano": {"intelletto": 4, "spirito": 3, "carisma": 1}, "bardo": {"intelletto": 3, "spirito": 3, "destrezza": 1, "carisma": 1},
	"medico": {"spirito": 3, "intelletto": 2, "intraprendenza": 2, "costituzione": 1}, "cuoco": {"carisma": 3, "costituzione": 2, "intraprendenza": 2, "forza": 1},
}
const BARD := {"intelletto": 3, "spirito": 3, "destrezza": 1, "carisma": 1}
const BARD_OLD := {"destrezza": 3, "carisma": 3, "agilita": 1, "spirito": 1}      ## fino alla 0.37
## Professioni: attributi in piu', livelli iniziali, perk di partenza e cosa si porta (oltre alla borraccia; le mani nude ci sono sempre).
const JOBS := {
	"guerriero": {"name": "Guerriero", "text": "Attaccante in mischia. Parte con una mazza chiodata.", "at": {"forza": 4, "costituzione": 4, "destrezza": 1, "agilita": 1, "intelletto": -1, "spirito": -1}, "m": {"melee": 8, "mining": 3}, "perk": "pelle", "kit": {"club": 1}},
	"veterano": {"name": "Veterano", "text": "Attaccante con armi da fuoco. Parte con una pistola e pochi colpi.", "at": {"agilita": 4, "destrezza": 4, "costituzione": 1, "intraprendenza": 1, "intelletto": -1, "spirito": -1}, "m": {"fuoco": 8, "crafting": 3}, "perk": "freddo", "kit": {"pistol": 1, "bullets": 16}},
	"sciamano": {"name": "Sciamano", "text": "Attaccante magico. Parte con un bastone e la runa della brace.", "at": {"intelletto": 5, "spirito": 4, "carisma": 1, "forza": -1, "costituzione": -1}, "m": {"rune": 8, "alchimia": 3}, "perk": "vena", "kit": {"staff": 1, "r_fire": 1}},
	"bardo": {"name": "Bardo", "text": "Rune, cure e bivacchi. Coi suoi canti il gruppo vale di più. Parte con lama e liuto.", "at": {"intelletto": 3, "spirito": 3, "carisma": 3, "destrezza": 1, "forza": -1, "agilita": -1}, "m": {"rune": 6, "medicina": 5}, "perk": "bivacco", "kit": {"blade": 1, "fire": 1, "lute": 1}},
	"medico": {"name": "Medico", "text": "Pronto soccorso e alchimia. Parte con bende, un siero e una pozione.", "at": {"spirito": 4, "intelletto": 2, "intraprendenza": 3, "costituzione": 1, "forza": -1, "agilita": -1}, "m": {"medicina": 8, "alchimia": 3}, "perk": "mani", "kit": {"bandage": 2, "serum": 1, "p_life": 1}},
	"cuoco": {"name": "Cuoco", "text": "I suoi pasti danno più forza. Parte con carne da cucinare.", "at": {"carisma": 3, "costituzione": 3, "intraprendenza": 3, "forza": 1, "agilita": -1, "intelletto": -1}, "m": {"cucina": 8, "foraging": 3}, "perk": "porzioni", "kit": {"meat": 6}},
}
## Razze (concept, 0.31): sempre un dono, un'abilita' unica e un peso. "fx" si somma agli attributi; "body" serve anche agli altri
## (numero della razza in Body, statura, pelle), "eye" e' l'altezza degli occhi. Il corpo che urta la roccia e' uguale per tutti.
const RACES := {
	"umano": {"name": "Umano", "gift": "Adattabile: impara il 15% più in fretta.", "good": "", "bad": "Nessun dono, nessun peso.", "fx": {"xp": 0.15}, "eye": 1.62, "size": 1.0},
	"goblino": {"name": "Goblino", "gift": "Furtivo: gli zombie lo notano da metà distanza.", "good": "Svelto a piedi e in parete, fortunato, veleno dimezzato, digerisce la carne cruda.", "bad": "-20 vita, porta il 20% in meno, si spaventa facilmente.",
		"fx": {"quiet": 0.5, "raw": 1.0, "speed": 0.06, "climb_speed": 0.10, "luck": 0.10, "venom": 0.50, "hp": -20.0, "carry": -0.20, "fear": -0.40}, "eye": 1.42, "size": 0.84, "hide": Color(0.62, 0.56, 0.20)},
	"troll": {"name": "Troll", "gift": "Carne viva: le ferite si chiudono da sole. I colpi non lo staccano dalla parete.", "good": "+40 vita, +15% in mischia, porta il 30% in più, sente poco il freddo.", "bad": "Scalare gli costa il 25% in più, ha più fame e sete, patisce il caldo.",
		"fx": {"regrow": 0.30, "firm": 1.0, "hp": 40.0, "melee_dmg": 0.15, "carry": 0.30, "cold": 0.40, "speed": -0.05, "climb_cost": -0.25, "need": -0.50, "heat": -0.50}, "eye": 1.66, "size": 1.13, "hide": Color(0.27, 0.36, 0.32)},
	"talpa": {"name": "Uomo talpa", "gift": "Sente la terra: da fermo avverte i mostri entro 22 m, anche oltre la roccia.", "good": "Vede meglio al buio, rompe tutto con un colpo, scalare gli costa il 10% in meno, non teme quasi nulla.", "bad": "Miopia: -15% danno a distanza e mira più larga.",
		"fx": {"sense": 22.0, "dark": 0.9, "dig": 1.0, "dig_luck": 0.15, "climb_cost": 0.10, "fear": 0.60, "cold": 0.20, "gun_dmg": -0.15, "aim": -0.35}, "eye": 1.52, "size": 0.93, "hide": Color(0.50, 0.27, 0.20)},
}
const RARITY := ["Comune", "Raro", "Epico"]
const RAR_COL := [Color(0.66, 0.62, 0.56), Color(0.44, 0.80, 0.55), Color(0.80, 0.54, 0.28)]
## Perk: maestria, rarita', effetti. Ognuno si prende una volta sola.
const PERKS := {
	"filo": ["melee", 0, "Filo tenuto bene", "+12% danno in mischia", {"melee_dmg": 0.12}],
	"polso": ["melee", 0, "Polso sciolto", "+10% velocità d'attacco", {"atk_speed": 0.10}],
	"pelle": ["melee", 0, "Pelle dura", "-10% danni subiti dai mostri", {"tough": 0.10}],
	"braccio": ["melee", 0, "Braccio fermo", "Parare costa il 35% di stamina in meno", {"guard": 0.35}],
	"risposta": ["melee", 1, "Risposta", "Dopo una parata perfetta il colpo fa un altro +50%", {"riposte": 0.50}],
	"vitale": ["melee", 1, "Punti vitali", "+10% probabilità di critico in mischia e a distanza", {"crit": 0.10}],
	"slancio": ["melee", 1, "Slancio", "Ogni colpo a segno ridà 4 di stamina", {"hit_sta": 4.0}],
	"sete": ["melee", 2, "Sete di sangue", "Ogni colpo a segno in mischia ridà 2 di vita", {"hit_hp": 2.0}],
	"carnefice": ["melee", 2, "Carnefice", "+30% danno in mischia", {"melee_dmg": 0.30}],
	"canna": ["fuoco", 0, "Canna pulita", "+10% danno a distanza", {"gun_dmg": 0.10}],
	"mano": ["fuoco", 0, "Mano lesta", "+25% velocità di ricarica", {"reload": 0.25}],
	"freddo": ["fuoco", 0, "Sangue freddo", "Mira più stretta del 25%", {"aim": 0.25}],
	"testa": ["fuoco", 1, "Alla testa", "+35% danno alla testa", {"head": 0.35}],
	"spalla": ["fuoco", 1, "Spalla ferma", "Rinculo ridotto del 40%", {"recoil": 0.40}],
	"falco": ["fuoco", 2, "Occhio di falco", "+25% danno a distanza e +10% critici", {"gun_dmg": 0.25, "crit": 0.10}],
	"vena": ["rune", 0, "Vena profonda", "+25 al mana massimo", {"mana": 25.0}],
	"respiro": ["rune", 0, "Respiro lento", "Il mana ritorna il 35% più in fretta", {"mana_regen": 0.35}],
	"segno": ["rune", 0, "Segno sicuro", "+12% forza delle rune", {"spell_dmg": 0.12}],
	"eco": ["rune", 1, "Eco", "Una runa su sei non consuma mana", {"free": 0.17}],
	"radici": ["rune", 1, "Radici", "Lumi, piume e scorze durano il 40% in più", {"last": 0.40}],
	"fonte": ["rune", 2, "Fonte", "Il mana ritorna sempre, anche mentre lanci", {"flow": 1.0}],
	"bende": ["medicina", 0, "Bende strette", "+20% alle cure ricevute", {"heal": 0.20}],
	"mani": ["medicina", 0, "Mani ferme", "Curi te stesso il 40% più in fretta", {"heal_speed": 0.40}],
	"antidoto": ["medicina", 0, "Antidoto", "Veleno dimezzato", {"venom": 0.50}],
	"soccorso": ["medicina", 1, "Pronto soccorso", "Rianimi in metà tempo", {"revive": 1.0}],
	"robusto": ["medicina", 1, "Fisico robusto", "+15 alla vita massima", {"hp": 15.0}],
	"rigenera": ["medicina", 2, "Rigenerazione", "La vita risale piano da sola, fino a metà", {"regen": 0.25}],
	"occhio": ["foraging", 0, "Occhio attento", "+10% di trovare materiale in più", {"luck": 0.10}],
	"bivacco": ["foraging", 0, "Bivaccatore", "Riposi al doppio della velocità e recuperi vita", {"rest": 1.0, "rest_hp": 1.2}],
	"passo": ["foraging", 0, "Passo leggero", "+4% velocità a piedi", {"speed": 0.04}],
	"gatto": ["foraging", 1, "Come un gatto", "-30% danni da caduta", {"fall": 0.30}],
	"ragno": ["foraging", 1, "Dita di ragno", "+10% velocità di scalata", {"climb_speed": 0.10}],
	"fiuto": ["foraging", 2, "Fiuto", "+30% di trovare materiale in più", {"luck": 0.30}],
	"braccia": ["mining", 0, "Braccia forti", "+15% peso trasportabile", {"carry": 0.15}],
	"setaccio": ["mining", 0, "Setaccio", "+12% di ricavare di più da vene e spazzatura", {"dig_luck": 0.12}],
	"presa": ["mining", 0, "Presa salda", "Scalare costa il 10% in meno", {"climb_cost": 0.10}],
	"colpo": ["mining", 1, "Un colpo solo", "Rompi qualunque oggetto con un colpo", {"dig": 1.0}],
	"polmoni": ["mining", 1, "Polmoni di miniera", "+15 alla stamina massima", {"stamina": 15.0}],
	"minatore": ["mining", 2, "Nato in miniera", "Scalare costa il 20% in meno, +10 alla vita", {"climb_cost": 0.20, "hp": 10.0}],
	"porzioni": ["cucina", 0, "Porzioni abbondanti", "I pasti danno il 40% in più", {"food": 0.40}],
	"piatto": ["cucina", 0, "Piatto caldo", "Mangiare ridà altri 15 di vita", {"food_hp": 15.0}],
	"dispensa": ["cucina", 0, "Dispensa", "Il pasto fa effetto per un minuto in più", {"food_time": 60.0}],
	"spezie": ["cucina", 1, "Spezie", "A stomaco pieno: +8% velocità a piedi e in parete", {"food_speed": 0.08}],
	"banchetto": ["cucina", 2, "Banchetto", "A stomaco pieno: +25% danni", {"food_dmg": 0.25}],
	"densa": ["alchimia", 0, "Melma densa", "Lanciare melma ne consuma il 30% in meno", {"slime": 0.30}],
	"coltura": ["alchimia", 0, "Coltura viva", "La borsa di melma si riempie al doppio della velocità", {"slime_regen": 1.0}],
	"calma": ["alchimia", 0, "Calmante", "La paura cresce il 30% più piano", {"fear": 0.30}],
	"siero": ["alchimia", 1, "Siero concentrato", "Il siero ridà altri 40 di vita", {"serum": 40.0}],
	"mutazione": ["alchimia", 2, "Mutazione", "+25 vita, +15 stamina", {"hp": 25.0, "stamina": 15.0}],
	"dosi": ["alchimia", 0, "Dosi precise", "Le pozioni durano il 40% in più", {"brew_time": 0.40}],
	"doppia": ["alchimia", 1, "Doppia distillazione", "Una preparazione su tre dà una pozione in più", {"twin": 0.34}],
	"misura": ["crafting", 0, "Prendi le misure", "+10% di risparmiare un materiale costruendo", {"save": 0.10}],
	"attrezzi": ["crafting", 0, "Attrezzi in ordine", "+15% velocità di ogni gesto", {"interact": 0.15}],
	"fionda": ["crafting", 0, "Braccio da lancio", "+30% danno delle pietre", {"throw": 0.30}],
	"manuale": ["crafting", 1, "Manuale consunto", "+20% esperienza in ogni maestria", {"xp": 0.20}],
	"butta": ["crafting", 2, "Non si butta niente", "+30% di risparmiare un materiale costruendo", {"save": 0.30}],
}
## Limiti: nessun effetto deve poter azzerare un costo.
const CAPS := {"climb_cost": 0.6, "tough": 0.6, "fall": 0.8, "aim": 0.6, "recoil": 0.8, "save": 0.7, "slime": 0.7, "fear": 0.8, "venom": 0.8, "clot": 0.8, "luck": 0.8, "dig_luck": 0.6, "speed": 0.2, "crit": 0.6, "mres": 0.75, "guard": 0.8, "climb_speed": 0.6, "toxic": 0.8, "need": 0.6, "cold": 0.85, "heat": 0.85, "price": 0.4}

var d := {}
var _v := {}
var _b := {}                   ## effetti del pasto in corso, vedi eat()
var _p := {}                   ## pozioni e canti in corso, vedi drug()
var _g := {}                   ## effetti di cio' che si indossa, vedi wear()

func _init(data := {}) -> void:
	d = data
	if exists():      # esploratori creati prima di una maestria nuova
		for k in MAST:
			if not d.m.has(k): d.m[k] = [0, 0.0]
		if d.m.has("canto"): _no_song()
		if not d.has("tune"): _retune()
	at_camp()
	refresh()

## La maestria del canto della 0.37 non c'e' piu': cio' che valeva passa alle rune, le sue carte si scelgono di nuovo li'.
func _no_song() -> void:
	if int(d.m.canto[0]) > int(d.m.rune[0]): d.m.rune = d.m.canto
	d.m.erase("canto")
	for id in d.perks.duplicate():
		if PERKS.has(id): continue
		d.perks.erase(id)
		d.pend.append({"m": "rune", "ep": false, "cards": []})
	for P in d.pend:
		if P.m == "canto": P.merge({"m": "rune", "cards": []}, true)
	if d.job == "bardo":
		for k in ATTR: d.at[k] = maxi(0, int(d.at.get(k, BASE)) + int(BARD.get(k, 0)) - int(BARD_OLD.get(k, 0)))

## Le professioni della 0.41 sono piu' lontane fra loro: chi c'era gia' le raggiunge senza perdere niente di cio' che ha imparato.
func _retune() -> void:
	d.tune = 1
	for k in ATTR: d.at[k] = maxi(0, int(d.at.get(k, BASE)) + int(JOBS[d.job].at.get(k, 0)) - int(JOBS_OLD[d.job].get(k, 0)))
	for k in JOBS[d.job].m:
		if int(d.m[k][0]) < int(JOBS[d.job].m[k]): d.m[k] = [int(JOBS[d.job].m[k]), 0.0]

func exists() -> bool:
	return d.has("job") and JOBS.has(d.job)

## Dati della razza; gli esploratori di prima sono umani.
func race() -> Dictionary:
	return RACES.get(d.get("race", "umano"), RACES.umano)

## La razza numero i, come viaggia in rete dentro l'indice del corpo.
static func race_at(i: int) -> Dictionary:
	return RACES.values()[clampi(i, 0, RACES.size() - 1)]

## Stessa razza e professione, stesso esploratore: da li' in poi si cresce solo giocando.
static func create(name: String, job: String, kin := "umano") -> Dictionary:
	var at := {}
	for k in ATTR: at[k] = BASE + int(JOBS[job].at.get(k, 0))
	var m := {}
	for k in MAST: m[k] = [int(JOBS[job].m.get(k, 0)), 0.0]
	return {"name": name, "race": kin, "job": job, "at": at, "m": m, "perks": [JOBS[job].perk], "ban": [], "pend": [], "down": false, "best": 0, "runs": 0, "tune": 1}

## Somma tutti gli effetti. Da richiamare quando cambiano attributi, livelli o perk.
func refresh() -> void:
	_v = {}
	if not exists(): return
	_sum(race().fx, 1.0)
	for k in ATTR: _sum(ATTR[k][2], at(k) - BASE)
	for k in MAST: _sum(MAST[k][2], level(k))
	for id in d.perks:
		if PERKS.has(id): _sum(PERKS[id][4], 1.0)

func _sum(what: Dictionary, n: float) -> void:
	for k in what: _v[k] = _v.get(k, 0.0) + what[k] * n

## Quanto vale un effetto, 0 se non c'e'.
func v(k: String) -> float:
	return minf(_v.get(k, 0.0) + _g.get(k, 0.0) + _b.get(k, 0.0) + _p.get(k, 0.0), CAPS.get(k, INF))

## Effetti dell'equipaggiamento addosso (Gear.fx).
func wear(fx: Dictionary) -> void:
	_g = fx

## Effetti del pasto, {} quando finisce.
func eat(fx: Dictionary) -> void:
	_b = fx

## Somma di pozioni e canti in corso.
func drug(fx: Dictionary) -> void:
	_p = fx

## Quale maestria allena chi costruisce questa cosa.
static func craft_of(k: String) -> String:
	if Bal.FOOD.has(k): return "cucina"
	if Bal.POTIONS.has(k) or k in ["serum", "acid"]: return "alchimia"
	return "medicina" if k == "bandage" else "crafting"

## Al campo indossa cio' che ha riportato dall'ultima spedizione.
func gear() -> Gear:
	return Gear.new(d.get("gear", Gear.START))

func at_camp() -> void:
	_b = {}
	_p = {}
	wear(gear().fx())

func at(k: String) -> int:
	return int(d.at.get(k, BASE)) if exists() else BASE

func level(m: String) -> int:
	return int(d.m[m][0]) if exists() and d.m.has(m) else 0

## Padronanza di una maestria: 0 chi non l'ha mai usata, verso 1 salendo. I primi livelli contano piu' degli ultimi.
func grade(m: String) -> float:
	return 1.0 - exp(-level(m) / LEARN)

## Moltiplicatore di SKILL per la mano che ho adesso.
func skill(k: String) -> float:
	return lerpf(SKILL[k][1], SKILL[k][2], grade(SKILL[k][0])) if exists() else 1.0

## Livello dell'esploratore: la somma di quanto ha imparato.
func total() -> int:
	var n := 0
	for k in MAST: n += level(k)
	return n

static func need(lv: int) -> float:
	return 10.0 + 2.0 * lv

func boost(m: String) -> float:
	return minf(BOOST_MAX, BOOST * int(JOBS[d.job].m.get(m, 0))) if exists() else 0.0

## Quota verso il livello dopo.
func part(m: String) -> float:
	return clampf(float(d.m[m][1]) / need(level(m)), 0.0, 1.0) if exists() else 0.0

## Esperienza. Restituisce quanti livelli si sono guadagnati.
func gain(m: String, xp: float) -> int:
	if not exists() or xp <= 0.0 or d.down: return 0
	var e: Array = d.m[m]
	e[1] = float(e[1]) + xp * (1.0 + boost(m) + v("xp"))
	var up := 0
	while e[1] >= need(int(e[0])):
		e[1] -= need(int(e[0]))
		e[0] = int(e[0]) + 1
		up += 1
		if int(e[0]) % STEP == 0: d.pend.append({"m": m, "ep": int(e[0]) % BIG == 0, "cards": []})
	if up > 0: refresh()
	return up

## Le tre carte della prima scelta in attesa. Una volta pescate restano quelle, anche chiudendo la scheda.
func cards() -> Array:
	if not exists() or d.pend.is_empty(): return []
	var P: Dictionary = d.pend[0]
	while P.cards.size() < 3: P.cards.append(_draw(P))
	return P.cards

func _draw(P: Dictionary) -> String:
	var r := randf()
	var luck := v("rare")
	var want := 2 if r < 0.05 + luck * 0.4 else (1 if r < 0.30 + luck else 0)
	if P.ep and not P.cards.any(func(c): return rarity(c) == 2): want = 2
	for q: int in [want, 1, 0, 2]:
		var pool := PERKS.keys().filter(func(id): return PERKS[id][0] == P.m and PERKS[id][1] == q and not id in d.perks and not id in d.ban and not id in P.cards)
		# una comune su tre e' un punto di attributo; finiti i perk restano solo quelli
		if q == 0 and (pool.is_empty() or randf() < 0.34): break
		if not pool.is_empty(): return pool[randi() % pool.size()]
		if q == 2 and P.ep: break      # epiche finite: tre punti di attributo
	var left := ATTR.keys().filter(func(k): return not ("+" + k) in P.cards and not ("*" + k) in P.cards)
	return ("*" if want == 2 else "+") + left[randi() % left.size()]

## "+forza" vale un punto, "*forza" (epica) tre; il resto sono perk.
static func rarity(c: String) -> int:
	return 0 if c[0] == "+" else (2 if c[0] == "*" else int(PERKS[c][1]))

static func title(c: String) -> String:
	return ATTR[c.substr(1)][0] if c[0] in "+*" else PERKS[c][2]

static func text(c: String) -> String:
	return "+%d %s. %s." % [3 if c[0] == "*" else 1, ATTR[c.substr(1)][0], ATTR[c.substr(1)][1]] if c[0] in "+*" else PERKS[c][3] + "."

func pick(i: int) -> void:
	var c: String = cards()[i]
	if c[0] in "+*": d.at[c.substr(1)] = at(c.substr(1)) + (3 if c[0] == "*" else 1)
	else: d.perks.append(c)
	d.pend.pop_front()
	refresh()

## Non esce piu', e al suo posto se ne pesca un'altra. I punti di attributo non si bandiscono.
func can_ban(i: int) -> bool:
	return not cards()[i][0] in "+*"

func ban(i: int) -> void:
	if not can_ban(i): return
	var P: Dictionary = d.pend[0]
	d.ban.append(P.cards[i])
	var keep: Array = P.cards.duplicate()
	keep.remove_at(i)
	P.cards = keep
	P.cards.insert(i, _draw(P))

## Righe della scheda: [nome, valore].
func sheet() -> Array:
	var pc := func(k: String, s := "+"):
		var n := roundi(v(k) * 100.0)
		return "%s%d%%" % [s if n >= 0 else ("-" if s == "+" else "+"), absi(n)]
	# effetto e padronanza insieme: cio' che succede davvero
	var both := func(k: String, by: String, up := 1.0):
		var n := roundi(((1.0 + v(k)) * skill(by) * up - 1.0) * 100.0)
		return "%s%d%%" % ["+" if n >= 0 else "-", absi(n)]
	return [
		["Vita massima", str(int(100 + v("hp")))], ["Stamina massima", str(int(100 + v("stamina")))], ["Peso trasportabile", "%d kg" % int(Bal.CARRY_LIMIT * (1.0 + v("carry")))],
		["Danno in mischia", both.call("melee_dmg", "melee_dmg")], ["Danno a distanza", both.call("gun_dmg", "gun_dmg")], ["Probabilità critico", "%d%%" % roundi((Bal.CRIT * float(exists()) + v("crit")) * 100.0)],
		["Velocità d'attacco", both.call("atk_speed", "atk")], ["Ricarica", both.call("reload", "reload")], ["Danni subiti", pc.call("tough", "-")],
		["Cure ricevute", pc.call("heal")], ["Velocità interazione", pc.call("interact")], ["Velocità di scalata", pc.call("climb_speed")],
		["Costo della scalata", pc.call("climb_cost", "-")], ["Danno parato in più", "%.1f" % v("block")], ["Danni da caduta", pc.call("fall", "-")], ["Veleno", pc.call("venom", "-")], ["Sanguinamento", pc.call("clot", "-")], ["Fortuna", pc.call("luck")],
		["Mana massimo", str(int(Bal.MANA + v("mana")))], ["Forza delle rune", both.call("spell_dmg", "spell_dmg")], ["Forza dei canti", both.call("song", "song")], ["Resistenza magica", pc.call("mres")], ["Estrazione", pc.call("draw")],
		["Mana al secondo", "%.1f" % (Bal.MANA_REGEN * (1.0 + v("mana_regen")) * skill("mana_regen"))], ["Ampiezza della mira", "%d%%" % roundi((1.0 - v("aim")) * skill("spread") * 100.0)],
	]
