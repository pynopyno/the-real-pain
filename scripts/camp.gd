class_name Camp
extends RefCounted
## Campo base (concept, 0.29): deposito, banco, mercante, contratti e storia. Solo regole: le schermate stanno in CampUi.
## Tutto sta nel profilo di ciascuno e sopravvive alla morte dell'esploratore. La roba nel deposito e' [oggetto, quanti, usura].

const SLOTS := 48                  ## pile nel deposito. Bottino e ricompense entrano sempre
const JOBS_MAX := 3
const BOARD := 5                   ## contratti nuovi a ogni spedizione conclusa
const SELL := 0.25                 ## quota del prezzo che il mercante paga per la roba; i tesori li paga per intero
const PRICE := {
	"metal": 8, "cloth": 7, "wood": 7, "rubber": 9, "parts": 11, "powder": 9, "exotic": 90, "fiber": 3, "bullets": 1, "shells": 3, "foamcan": 60,
	"meat": 10, "fungus": 6, "root": 8, "leg": 8, "ration": 24, "moss": 6, "pot": 60, "pan": 45, "bowl": 5, "vial": 6, "l_piss": 14, "l_blood": 16, "l_oil": 18, "l_sap": 22, "sea_meat": 14, "ichor": 32,
	"bandage": 20, "battery": 30, "serum": 95, "flask": 25, "fire": 32, "lamp": 32, "rope": 45, "ladder": 45, "hook": 90, "pick": 130, "machete": 60, "pickaxe": 55, "club": 30, "club2": 95, "club3": 260, "blade": 30, "blade2": 95, "blade3": 260, "axe2": 170, "axe3": 390, "maul2": 190, "maul3": 430, "spear2": 125, "spear3": 310,
	"pistol": 90, "pistol2": 230, "pistol3": 520, "shotgun": 140, "shotgun2": 330, "shotgun3": 700, "foam": 300, "armor": 110, "oldpack": 120, "sack": 40, "clothes": 20, "schema": 220,
	"buckler": 60, "shield": 150, "glove": 50, "knuckle": 55, "hood": 40, "bandana": 30, "helmet": 75, "gasmask": 110, "trousers": 65, "cargo": 65, "boots": 75, "coat": 85, "belt": 60, "pouch": 60, "crampons": 120,
	"tooth": 140, "eye": 140, "compass": 140, "medal": 140, "rune": 140, "copper": 140, "casing": 140, "feather": 140, "charm": 160, "key": 30,
	"staff": 150, "r_fire": 160, "r_slide": 200, "r_light": 150, "r_heal": 220, "r_feather": 180, "r_bark": 200,
	"p_life": 45, "p_vigor": 40, "p_fury": 50, "p_stone": 50, "p_sight": 40, "p_mana": 90, "slimebag": 30, "boom": 8, "acid": 45, "lute": 90, "bow": 150, "crossbow": 230, "arrow": 3, "axe": 85, "maul": 95, "spear": 55, "veil": 240,
	"m_scope": 110, "m_barrel": 170, "m_spring": 90, "m_grip": 220, "m_edge": 150, "m_weight": 120, "m_wrap": 110, "m_glyph": 220, "odd_brew": 40, "odd_relic": 160,
	"ring": 240, "idol": 240, "claw": 240, "shell": 240, "horn": 240, "seed": 240, "nail": 200, "mask": 200,
}
const COUNTER := [["metal", 3], ["cloth", 3], ["wood", 3], ["rubber", 3], ["parts", 3], ["powder", 3], ["meat", 3], ["fungus", 3], ["bandage", 1], ["battery", 1], ["bullets", 12], ["shells", 5], ["arrow", 8], ["flask", 1], ["vial", 2], ["bowl", 2], ["pan", 1], ["pot", 1]]
const OFFERS := 5
const OFFERED := ["schema", "schema", "oldpack", "shotgun", "pistol", "shotgun2", "pistol2", "foam", "foamcan", "serum", "hook", "pick", "machete", "pickaxe", "armor", "buckler", "shield", "exotic", "lamp", "fire", "glove", "helmet", "gasmask", "coat", "trousers", "cargo", "boots", "belt", "pouch", "crampons",
	"tooth", "eye", "compass", "medal", "rune", "copper", "casing", "feather", "charm", "staff", "r_slide", "r_light", "r_heal", "r_feather", "r_bark",
	"p_life", "p_vigor", "p_fury", "p_stone", "p_sight", "p_mana", "acid", "lute", "odd_relic", "bow", "crossbow", "axe", "maul", "spear", "club2", "blade2", "axe2", "maul2", "spear2", "veil", "m_scope", "m_barrel", "m_spring", "m_grip", "m_edge", "m_weight", "m_wrap", "m_glyph"]
const SCRAPS := ["metal", "cloth", "fiber", "wood", "rubber", "parts", "powder", "exotic", "meat", "fungus", "root", "leg", "moss", "l_piss", "l_blood", "l_oil", "l_sap", "clothes", "sea_meat", "ichor"]

## Cosa si chiede: nome al singolare e al plurale.
const PREY := {"spider": ["ragno", "ragni"], "zombie": ["zombie", "zombie"], "raider": ["razziatore", "razziatori"], "critter": ["bestia", "bestie"], "boss": ["boss", "boss"]}
const CLIENTS := ["Casa Vermeil", "Fondazione Alta Quota", "Donna Ilse Karr", "Banco dei Debiti", "Collezione Moravel", "Ottavo Piano", "Il Notaio", "Casa Tenebris"]
const TALK := {
	"bring": ["Serve entro sera. Non chiedere a cosa.", "Lassù è un capriccio, quaggiù è una giornata.", "Paghiamo a peso. Il tuo non conta.", "Lo vogliono pulito. Il sangue si detrae."],
	"kill": ["Disturbano gli scavi. Gli scavi rendono.", "Contiamo i corpi, non i racconti.", "Il committente sente rumori sotto il giardino.", "È già il terzo gruppo che mandiamo."],
	"level": ["Vogliamo sapere se si scende ancora.", "Chi c'era prima ha smesso di rispondere."],
	"lit": ["Il committente vuole vedere una luce dal suo balcone.", "Chi li accendeva è morto da millenni. Tocca a te."],
	"village": ["Vogliono comprare. Prima però qualcuno deve svuotare.", "Gli inquilini di adesso non pagano l'affitto."],
	"vault": ["Chi ha chiuso quella porta aveva paura di noi. Giusto.", "Il contenuto è nostro. Il rischio è tuo."],
	"cache": ["Le casse sono nostre. Anche quelle che non lo sono.", "Apri tutto. Poi dimentica."],
}
## La storia: un compito alla volta, sempre lo stesso ordine.
const STORY := [
	{"name": "Il debito", "text": "Anno 300.000. In alto vivono i superricchi, sotto tutti gli altri. Hai ereditato un debito che nessuno ricorda di aver fatto. Si paga in un modo solo: scendendo. Per cominciare, torna vivo.", "kind": "home", "n": 1, "cr": 60, "gift": {"bandage": 2}},
	{"name": "Il campo cade a pezzi", "text": "Chi scendeva prima di te ha lasciato tende marce e un fuoco. Se vuoi un posto dove tornare, te lo devi ricucire.", "kind": "bring", "what": "cloth", "n": 6, "cr": 80, "gift": {"oldpack": 1}},
	{"name": "Quello che si muove", "text": "I committenti hanno chiesto cosa vive laggiù. Hai risposto. Hanno chiesto quanto costa farlo smettere.", "kind": "kill", "what": "spider", "n": 15, "cr": 120, "gift": {"serum": 1}},
	{"name": "Un volto per la signora", "text": "Casa Vermeil colleziona volti. Le manca una maschera d'osso. Non ha chiesto di chi fosse.", "kind": "bring", "what": "L3", "n": 1, "cr": 200, "gift": {"schema": 1}},
	{"name": "Gli altri debitori", "text": "Quelli che ti sparano hanno il tuo stesso debito e un altro padrone. Vi pagano perché restiate nemici. Funziona.", "kind": "kill", "what": "raider", "n": 4, "cr": 220, "gift": {"bullets": 40, "shells": 15}},
	{"name": "Le luci di prima", "text": "I bracieri sono più vecchi dei palazzi. Qualcuno li teneva accesi perché una cosa non salisse. Poi ha smesso di essere pagato.", "kind": "lit", "n": 3, "cr": 250, "gift": {"rune": 1}},
	{"name": "Dove finisce la mappa", "text": "Il debito non cala mai: ogni volta che scendi lo rivendono, e chi lo compra ti vuole più in basso.", "kind": "level", "n": 4, "cr": 350, "gift": {"charm": 1}},
	{"name": "Il cuore", "text": "Ogni palazzo lassù sta in piedi su un cuore preso quaggiù. Te ne chiedono uno. Adesso sai cosa succede quando finiscono.", "kind": "bring", "what": "L4", "n": 1, "cr": 500, "gift": {"exotic": 3}},
	{"name": "Il dolore vero", "text": "La terra ha dei custodi, e hanno più ragione di te. Ma il debito si estingue in due modi, e l'altro è morire.", "kind": "kill", "what": "boss", "n": 3, "cr": 900, "gift": {"charm": 1, "exotic": 4}},
]
const STORY_END := "Il debito risulta pagato. In alto hanno già aperto un altro fascicolo, con il tuo nome scritto meglio. Sotto, la terra ha ancora piani che nessuno ha contato."

var main: Node

static var _here: Camp

## Un contratto preso o la storia chiede questo oggetto: va segnato con la moneta ovunque lo si veda.
static func asked(k: String) -> bool:
	return _here != null and is_instance_valid(_here.main) and _here._wanted(k) > 0

func _init(m: Node) -> void:
	main = m
	_here = self
	if int(P().salt) == 0: P().salt = randi() % 1000000 + 1

func P() -> Dictionary:
	return main.profile

# ------------------------------------------------------------------ deposito

func count(k: String) -> int:
	var n := 0
	for s in P().stash:
		if s[0] == k: n += int(s[1])
	return n

func full() -> bool:
	return P().stash.size() >= SLOTS

## Mette quanto entra e restituisce quanto resta fuori. force: bottino, ricompense e acquisti gia' pagati.
func put(k: String, n: int, d := -1.0, force := false) -> int:
	var I := Bal.info(k)
	var most: int = I.get("stack", 1)
	if d < 0.0: d = float(I.get("uses", -1))
	for s in P().stash:
		if n > 0 and s[0] == k and int(s[1]) < most and Bag.same(k, float(s[2]), d):
			var m := mini(n, most - int(s[1]))
			s[1] = int(s[1]) + m; n -= m
	while n > 0 and (force or not full()):
		var m := mini(n, most)
		P().stash.append([k, m, d]); n -= m
	return n

func take(k: String, n: int) -> void:
	for i in range(P().stash.size() - 1, -1, -1):
		var s: Array = P().stash[i]
		if n <= 0: return
		if s[0] != k: continue
		var m := mini(n, int(s[1]))
		s[1] = int(s[1]) - m; n -= m
		if s[1] <= 0: P().stash.remove_at(i)

func sort() -> void:
	var old: Array = P().stash
	var order := SCRAPS + Bal.HAND_ITEMS + Bal.THINGS.keys()
	P().stash = []
	old = old.duplicate()
	old.sort_custom(func(a, b): return (order.find(a[0]) if a[0] != b[0] else 0) < (order.find(b[0]) if a[0] != b[0] else 0))
	for s in old: put(s[0], int(s[1]), float(s[2]), true)

## Lo zaino o la borsa di chi sta per partire. null se non c'e'.
func bag(w := "bag") -> Bag:
	var h: Hero = main.hero
	if not h.exists() or (w == "sack" and not h.d.has("sack")): return null
	if w == "sack": return Bag.from(h.d.sack)
	var b := Bag.from(h.d.bag) if h.d.has("bag") else Bag.new(0)
	b.gird(h.gear().belts())
	return b

## Pila i dello zaino (o borsa) nel deposito. Restituisce perche' no, o "".
func store(w: String, i: int) -> String:
	var b := bag(w)
	var s: Dictionary = b.st[i]
	if s.k == "charm" and b.charm_stuck(): return "Prima svuota le caselle dei ninnoli."
	var left := put(s.k, s.n, s.d)
	if left == s.n: return "Il deposito è pieno: %d pile." % SLOTS
	if left > 0: s.n = left
	else: b.st.remove_at(i)
	main.hero.d[w] = b.data()
	main.save()
	return ""

## Materiali, ingredienti e bottino in un colpo solo.
func store_scraps() -> void:
	for w in ["bag", "sack"]:
		var b := bag(w)
		if b == null: continue
		for i in range(b.st.size() - 1, -1, -1):
			if b.st[i].k in SCRAPS or Bal.info(b.st[i].k).has("val"): store(w, i); b = bag(w)

## Pila i del deposito nello zaino.
func pack(i: int) -> String:
	var b := bag()
	if b == null: return "Prima crea un esploratore."
	var s: Array = P().stash[i]
	var left := b.add(s[0], int(s[1]), float(s[2]))
	if left > 0 and b.sort(): left = b.add(s[0], left, float(s[2]))
	if left == int(s[1]): return "Non c'è posto nello zaino."
	if left > 0: s[1] = left
	else: P().stash.remove_at(i)
	main.hero.d.bag = b.data()
	main.save()
	return ""

## Cio' che si puo' indossare, in un posto o in tutti (""): [da dove, indice della pila, oggetto, quanti, usi], come junk().
func wardrobe(slot := "") -> Array:
	var out := []
	for i in P().stash.size():
		var s: Array = P().stash[i]
		if _fits_on(slot, s[0]): out.append(["", i, s[0], int(s[1]), float(s[2])])
	for w: String in ["bag", "sack"]:
		var b := bag(w)
		if b == null: continue
		for i in b.st.size():
			if _fits_on(slot, b.st[i].k): out.append([w, i, b.st[i].k, b.st[i].n, b.st[i].d])
	return out

func _fits_on(slot: String, k: String) -> bool:
	return Bal.info(k).has("wear") and (slot == "" or Gear.takes(slot, k))

## Indossa dal deposito, o dallo zaino (w). Cio' che c'era torna nel deposito. slot: il posto scelto, se no il primo adatto.
func dress(i: int, w := "", slot := "") -> String:
	if not main.hero.exists(): return "Prima crea un esploratore."
	var b: Bag = bag(w) if w != "" else null
	var s: Array = [b.st[i].k, b.st[i].n, b.st[i].d] if b else P().stash[i]
	var g: Gear = main.hero.gear()
	var to := g.place(s[0])
	if to == "": return "Ne porta già uno uguale."
	if slot != "" and Gear.takes(slot, s[0]): to = slot
	if b:
		if s[0] == "charm" and b.charm_stuck(): return "Prima svuota le caselle dei ninnoli."
		b.st[i].n -= 1
		if b.st[i].n <= 0: b.st.remove_at(i)
		main.hero.d[w] = b.data()
	elif int(s[1]) > 1: s[1] = int(s[1]) - 1
	else: P().stash.remove_at(i)
	if g.on.has(to): put(g.on[to].k, 1, g.on[to].d, true)
	g.on[to] = {"k": s[0], "d": float(s[2])}
	_worn(g)
	return ""

func undress(slot: String) -> void:
	var g: Gear = main.hero.gear()
	put(g.on[slot].k, 1, g.on[slot].d, true)
	g.on.erase(slot)
	_worn(g)

func _worn(g: Gear) -> void:
	var h: Hero = main.hero
	var b := bag()
	h.d.gear = g.on
	for s in b.gird(g.belts()): put(s.k, s.n, s.d, true)      # senza cintura cio' che vi pendeva resta al campo
	if h.d.has("bag"): h.d.bag = b.data()
	h.at_camp()
	main.save()

## Il bottino di una spedizione finita bene.
func unload(b: Bag) -> void:
	for s in b.st:
		if Bal.info(s.k).has("val"): put(s.k, s.n, s.d, true)
	b.st = b.st.filter(func(s): return not Bal.info(s.k).has("val"))

# --------------------------------------------------------------------- banco

## Le stesse ricette, coi materiali del deposito. Al campo il fuoco e l'acqua ci sono sempre; lo zaino esce come oggetto.
func recipe(i: int) -> Dictionary:
	var r: Dictionary = Bal.RECIPES[i]
	return {"out": "oldpack", "name": "Zaino", "need": r.need} if r.out == "pack" else r

func can_make(i: int) -> bool:
	var r := recipe(i)
	if not main.knows(r.out) or full(): return false
	for k in r.need:
		if k != "water" and count(k) < r.need[k]: return false
	return true

func make(i: int) -> void:
	if not can_make(i): return
	var r := recipe(i)
	var xp := 0.0
	for k in r.need:
		xp += r.need[k] * 2.0
		if k != "water": take(k, r.need[k])
		if k.begins_with("l_") and not Bal.vialed(r.out): put("vial", r.need[k], -1.0, true)
	put(r.out, r.get("n", 1) + int(Bal.POTIONS.has(r.out) and randf() < main.hero.v("twin")), -1.0, true)
	main.hero.gain(Hero.craft_of(r.out), xp)
	main.save()

# ------------------------------------------------------------------ mercante

## Il carisma migliora i prezzi, da tutte e due le parti.
func deal() -> float:
	return main.hero.v("price")

func cost(k: String, n := 1) -> int:
	return maxi(1, ceili(PRICE[k] * n * (1.0 - deal())))

## Quanto paga per una pila. 0 = non la vuole: cio' che il campo regala non si rivende.
func worth(k: String, n := 1) -> int:
	var v := int(Bal.info(k).get("val", 0))
	if v > 0: return floori(v * n * (1.0 + deal()))
	if Bal.ITEMS.has(k) or k in ["flask", "belt0", "slimebag"] or Hero.JOBS.values().any(func(j): return j.kit.has(k)): return 0
	return floori(PRICE.get(k, 0) * n * SELL * (1.0 + deal()))

## Il mercante nella grotta paga meno i tesori: chi li porta fuori guadagna di piu'.
func cave_worth(k: String, n := 1) -> int:
	return floori(worth(k, n) * (Bal.CAVE_CUT if Bal.info(k).has("val") else 1.0))

func _rng(what: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(P().salt), int(P().day), what])
	return r

## Gli arrivi del giorno: cambiano quando finisce una spedizione.
func offers(where := "merce") -> Array:
	var r := _rng(where)
	var out := []
	while out.size() < OFFERS:
		var k: String = OFFERED[r.randi() % OFFERED.size()]
		if not k in out: out.append(k)
	return out

func buy(k: String, n := 1) -> String:
	var c := cost(k, n)
	if int(P().credits) < c: return "Non hai abbastanza crediti."
	if k != "schema" and full(): return "Il deposito è pieno: %d pile." % SLOTS
	P().credits = int(P().credits) - c
	var say := ""
	if k == "schema": say = main.learn(randi())
	else: put(k, n, -1.0, true)
	main.save()
	return say

func buy_offer(i: int) -> String:
	if i in _sold(): return ""
	var had := int(P().credits)
	var say := buy(offers()[i])
	if int(P().credits) != had or say.begins_with("Schema") or say.begins_with("Uno schema"):
		P().sold.append(i)
		main.save()
	return say

func _sold() -> Array:
	return P().sold.map(func(x): return int(x))      # dal profilo salvato tornano con la virgola

## Il mercante guarda un'ampolla o un reperto e dice cos'e'.
func appraise(i: int) -> String:
	var k: String = P().stash[i][0]
	var c := ask_price()
	if int(P().credits) < c: return "Servono %d crediti." % c
	P().credits = int(P().credits) - c
	take(k, 1)
	var it := Lore.reveal(k, maxf(Bal.APPRAISE_WIT, main.hero.v("lore")))
	for x in it: put(x, it[x], -1.0, true)
	main.save()
	return "È: %s." % Bal.list(it)

func ask_price() -> int:
	return ceili(Bal.APPRAISE * (1.0 - deal()))

func sell(i: int) -> void:
	var s: Array = P().stash[i]
	var w := worth(s[0], int(s[1]))
	if w <= 0: return
	P().credits = int(P().credits) + w
	P().stash.remove_at(i)
	main.save()

## Tesori che nessun contratto aspetta: [quanti, crediti].
func spare_loot() -> Array:
	var n := 0
	var cr := 0
	for i in Bal.LOOT.size():
		var m := maxi(0, count("L%d" % i) - _wanted("L%d" % i))
		n += m; cr += worth("L%d" % i, m)
	return [n, cr]

func sell_loot() -> void:
	P().credits = int(P().credits) + spare_loot()[1]
	for i in Bal.LOOT.size(): take("L%d" % i, maxi(0, count("L%d" % i) - _wanted("L%d" % i)))
	main.save()

func _wanted(k: String) -> int:
	var n := 0
	for j in P().jobs + [tale()]:
		if j.get("kind", "") == "bring" and j.what == k: n += int(j.n)
	return n

# ----------------------------------------------------------- contratti e storia

## Il compito della storia, {} quando e' finita.
func tale() -> Dictionary:
	var i := int(P().story)
	if i >= STORY.size(): return {}
	var j: Dictionary = STORY[i].duplicate(true)
	j.have = int(P().tale)
	return j

## La bacheca: uguale finche' non finisce una spedizione. Piu' si e' scesi, piu' chiede e paga.
func board() -> Array:
	var r := _rng("bacheca")
	var hard := clampi(int(P().best) / 700, 0, 4)
	var out := []
	var had := []
	while out.size() < BOARD:
		var kind: String = ["bring", "bring", "bring", "kill", "kill", "level", "lit", "cache", "village", "vault"][r.randi() % 10]
		var what := ""
		var n := 1
		var cr := 0
		match kind:
			"bring":
				var x := r.randf()
				if x < 0.45:
					what = SCRAPS[r.randi() % 6]
					n = r.randi_range(5, 8) + hard * 2
				elif x < 0.7:
					what = ["meat", "fungus", "root", "leg"][r.randi() % 4]
					n = r.randi_range(3, 5) + hard
				else:
					what = "L%d" % ([0, 5, 3, 1, 2, 4][r.randi() % (3 + mini(hard, 3))])
					n = r.randi_range(2, 3) if what == "L0" else 1
				cr = 25 + int((Bal.info(what).val if what[0] == "L" else PRICE[what]) * n * 1.5)
			"kill":
				what = ["spider", "spider", "zombie", "raider", "critter", "boss"][r.randi() % (5 + mini(hard, 1))]
				n = {"spider": 10 + hard * 5, "zombie": 4 + hard * 2, "raider": 2 + hard, "critter": 3 + hard, "boss": 1}[what]
				cr = 20 + n * {"spider": 5, "zombie": 13, "raider": 28, "critter": 14, "boss": 330}[what]
			"level":
				n = 2 + hard
				cr = 70 * n
			"lit":
				n = r.randi_range(1, 2) + hard / 2
				cr = 20 + 50 * n
			"cache":
				n = 5 + hard * 2
				cr = 20 + 10 * n
			"village":
				n = 1 + hard / 2
				cr = 130 * n
			"vault":
				n = 1 + hard / 2
				cr = 90 * n
		if kind + what in had: continue
		had.append(kind + what)
		var j := {"id": "%d-%d" % [int(P().day), out.size()], "who": CLIENTS[r.randi() % CLIENTS.size()], "text": TALK[kind][r.randi() % TALK[kind].size()], "kind": kind, "what": what, "n": n, "have": 0, "cr": roundi(cr / 5.0) * 5, "gift": {}}
		if r.randf() < 0.3: j.gift = [{"serum": 1}, {"exotic": 1}, {"schema": 1}, {"charm": 1}, {"lamp": 2}, {"bullets": 24}][r.randi() % 6]
		out.append(j)
	return out.filter(func(j): return not j.id in P().taken)

func accept(j: Dictionary) -> bool:
	if P().jobs.size() >= JOBS_MAX: return false
	P().jobs.append(j.duplicate(true))
	P().taken.append(j.id)
	main.save()
	return true

func drop(i: int) -> void:
	P().jobs.remove_at(i)
	main.save()

static func ask(j: Dictionary) -> String:
	var n := int(j.n)
	match j.kind:
		"bring": return "Consegna %d %s" % [n, Bal.info(j.what).name]
		"kill": return "Uccidi %d %s" % [n, PREY[j.what][int(n > 1)]]
		"level": return "Raggiungi la %dª caverna" % n
		"lit": return "Accendi %d %s" % [n, "braciere" if n == 1 else "bracieri"]
		"cache": return "Apri %d casse" % n
		"village": return "Ripulisci %d %s" % [n, "villaggio" if n == 1 else "villaggi"]
		"vault": return "Apri %d %s" % [n, "porta sigillata" if n == 1 else "porte sigillate"]
	return "Torna al campo col teletrasporto"

static func pay(j: Dictionary) -> String:
	var out: Array[String] = ["%d crediti" % int(j.cr)]
	for k in j.gift: out.append("uno schema" if k == "schema" else "%d %s" % [int(j.gift[k]), Bal.info(k).name])
	return ", ".join(out)

func got(j: Dictionary) -> int:
	return mini(int(j.n), count(j.what) if j.kind == "bring" else int(j.have))

func ready(j: Dictionary) -> bool:
	return not j.is_empty() and got(j) >= int(j.n)

func ready_n() -> int:
	return (P().jobs + [tale()]).filter(ready).size()

## i = -1: la storia. Restituisce cosa si e' avuto.
func deliver(i: int) -> String:
	var j: Dictionary = tale() if i < 0 else P().jobs[i]
	if not ready(j): return ""
	if j.kind == "bring": take(j.what, int(j.n))
	P().credits = int(P().credits) + int(j.cr)
	var more := ""
	for k in j.gift:
		if k == "schema": more = "  " + main.learn(randi())
		else: put(k, int(j.gift[k]), -1.0, true)
	if i < 0:
		P().story = int(P().story) + 1
		P().tale = 0
	else: P().jobs.remove_at(i)
	main.save()
	return "Hai avuto: %s.%s" % [pay(j), more]

## Succede qualcosa nella caverna: conta per tutto il gruppo, chiunque l'abbia fatto. Restituisce gli avvisi.
func event(kind: String, what := "", n := 1) -> Array:
	var out := []
	var t := tale()
	for j in P().jobs + ([t] if not t.is_empty() else []):
		if j.kind != kind or j.get("what", "") != what or int(j.have) >= int(j.n): continue
		j.have = mini(int(j.n), maxi(int(j.have), n) if kind == "level" else int(j.have) + n)
		if int(j.have) >= int(j.n): out.append("Compito finito: %s. La paga è al campo." % ask(j).to_lower())
	if not t.is_empty(): P().tale = int(t.have)
	return out

## Fine di una spedizione, comunque sia andata: arrivi e bacheca nuovi.
func next_day() -> void:
	P().day = int(P().day) + 1
	P().sold = []
	P().taken = []
	main.save()

## Cio' che si puo' smontare: [da dove ("" = deposito, "bag", "sack"), indice della pila, oggetto, quanti, usi].
func junk() -> Array:
	var out := []
	for i in P().stash.size():
		var s: Array = P().stash[i]
		if Bal.SCRAP.has(s[0]): out.append(["", i, s[0], int(s[1]), float(s[2])])
	for w: String in ["bag", "sack"]:
		var b := bag(w)
		if b == null: continue
		for i in b.st.size():
			if Bal.SCRAP.has(b.st[i].k): out.append([w, i, b.st[i].k, b.st[i].n, b.st[i].d])
	return out

## Smonta n pezzi di una pila, come il tasto X nello zaino. I materiali vanno nel deposito, anche se e' pieno. Restituisce cosa ha dato.
func scrap(w: String, i: int, n: int) -> String:
	var b: Bag = bag(w) if w != "" else null
	var k: String = b.st[i].k if b else P().stash[i][0]
	n = mini(n, b.st[i].n if b else int(P().stash[i][1]))
	if n <= 0 or not Bal.SCRAP.has(k): return ""
	if b:
		if k == "charm" and b.charm_stuck(): return "Prima svuota le caselle dei ninnoli."
		b.st[i].n -= n
		if b.st[i].n <= 0: b.st.remove_at(i)
		main.hero.d[w] = b.data()
	else:
		P().stash[i][1] = int(P().stash[i][1]) - n
		if P().stash[i][1] <= 0: P().stash.remove_at(i)
	var got := {}
	for q in Bal.SCRAP[k]:
		got[q] = Bal.SCRAP[k][q] * n
		put(q, got[q], -1.0, true)
	if main.hero.exists(): main.hero.gain("crafting", 1.5 * n)
	main.save()
	return "Ricavi: %s." % Bal.list(got)
