class_name Gear
extends RefCounted
## Cio' che si indossa (concept, 0.27): on = {posto: {k, d}}. Lo zaino non e' qui: e' Bag.kind.
## Gli effetti hanno gli stessi nomi di quelli di Hero e si sommano li' (Hero.wear).

## Posto -> [tipo di oggetto che accetta (Bal.info(k).wear), nome]
const SLOTS := {
	"head": ["head", "Testa"], "body": ["body", "Corpo"], "handl": ["hand", "Mano sx: guanto o scudo"], "handr": ["hand", "Guanto dx"],
	"belt1": ["belt", "Cintura"], "belt2": ["belt", "Marsupio"], "legs": ["legs", "Pantaloni"], "feet": ["feet", "Scarpe"],
	"acc1": ["acc", "Accessorio"], "acc2": ["acc", "Accessorio"], "acc3": ["acc", "Accessorio"], "acc4": ["acc", "Accessorio"], "acc5": ["acc", "Accessorio"], "acc6": ["acc", "Accessorio"],
	"gun1": ["gun", "Pezzo per armi a distanza"], "gun2": ["gun", "Pezzo per armi a distanza"], "blade1": ["blade", "Pezzo per armi da mischia"], "blade2": ["blade", "Pezzo per armi da mischia"],
	"sling1": ["sling", "Borsa porta melma"], "sling2": ["sling", "Borsa porta melma"], "sling3": ["sling", "Borsa porta melma"],
}
const START := {"belt1": {"k": "belt0", "d": -1}, "sling1": {"k": "slimebag", "d": Sling.FULL}}
const QUICK := 3               ## slot rapidi senza cintura
const QUICK_MAX := 8

## Nomi degli effetti per le schede; le cose che si riducono sono scritte col meno.
const FX := {
	"tough": "-%d%% danni subiti", "fall": "-%d%% danni da caduta", "fear": "-%d%% paura", "venom": "-%d%% veleno", "toxic": "-%d%% danni della nube",
	"climb_cost": "-%d%% costo della scalata", "climb_speed": "+%d%% velocità di scalata", "melee_dmg": "+%d%% danno in mischia", "gun_dmg": "+%d%% danno a distanza", "carry": "+%d%% peso trasportabile",
	"interact": "+%d%% velocità dei gesti", "speed": "%+d%% velocità a piedi", "atk_speed": "%+d%% velocità d'attacco", "luck": "+%d%% fortuna", "rest": "+%d%% riposo", "crit": "+%d%% critici", "reload": "+%d%% ricarica",
	"spell_dmg": "+%d%% forza delle rune", "mana_regen": "+%d%% mana che torna", "song": "+%d%% forza dei canti", "clot": "-%d%% sangue perso", "dark": "+%d%% vista al buio", "need": "-%d%% fame e sete", "regrow": "le ferite si chiudono da sole",
	"aim": "mira più stretta del %d%%", "recoil": "-%d%% rinculo", "draw": "+%d%% velocità di estrazione", "guard": "-%d%% stamina per parare", "hit_mana": "+%d mana a ogni colpo in mischia", "mres": "+%d%% resistenza magica",
	"cold": "-%d%% freddo", "heat": "-%d%% caldo", "heal": "+%d%% cure ricevute",
}

var on := {}

func _init(d := START) -> void:
	for s in d:
		if SLOTS.has(s) and Bal.THINGS.has(d[s].k): on[s] = {"k": d[s].k, "d": float(d[s].d)}

static func takes(slot: String, k: String) -> bool:
	var w: String = Bal.info(k).get("wear", "")
	return w == SLOTS[slot][0] or w == "shield" and slot == "handl"

func worn(k: String) -> bool:
	return on.values().any(func(x): return x.k == k)

## Dove andrebbe: il primo posto libero, altrimenti il primo giusto. "" se non si indossa, o se quell'accessorio c'e' gia'.
func place(k: String) -> String:
	var first := ""
	for s in SLOTS:
		if not takes(s, k): continue
		if SLOTS[s][0] in ["acc", "belt", "gun", "blade"] and worn(k): return ""
		if not on.has(s): return s
		if first == "": first = s
	return first

func fx() -> Dictionary:
	var v := {}
	for s in on:
		var f: Dictionary = Bal.info(on[s].k).get("fx", {})
		for k in f: v[k] = v.get(k, 0.0) + f[k]
	return v

func weight() -> float:
	var w := 0.0
	for s in on: w += float(Bal.info(on[s].k).kg)
	return w

## Quali caselle grigie apre: 1 a sinistra, 2 a destra.
func belts() -> int:
	return int(on.has("belt1")) + 2 * int(on.has("belt2"))

func quick() -> int:
	var n := QUICK
	for s in on: n += int(Bal.info(on[s].k).get("quick", 0))
	return mini(n, QUICK_MAX)

static func tell(k: String) -> String:
	var out := []
	var I := Bal.info(k)
	var f: Dictionary = I.get("fx", {})
	var F: Dictionary = Bal.FOOD.get(k, {})
	if not F.is_empty():
		for x: Array in [["food", "sazia %d"], ["drink", "disseta %d"], ["warm", "scalda"], ["hp", "+%d di vita subito"], ["venom", "cruda avvelena"]]:
			if F.has(x[0]): out.append(x[1] % F[x[0]] if x[1].contains("%") else x[1])
		f = F.get("fx", {})
		if F.has("time"): out.append("per %d minuti" % int(F.time / 60.0))
	var P: Dictionary = Bal.POTIONS.get(k, Bal.SONGS.get(k, {}))
	if not P.is_empty():
		f = P.get("fx", {})
		if P.has("stamina"): out.append("fiato pieno")
		if P.has("time"): out.append("per %d secondi" % int(P.time))
	for e in f:
		if e == "hp": out.append("%+d vita" % f[e])
		elif e == "hit_mana": out.append(FX[e] % int(f[e]))
		elif e == "mana": out.append("+%d mana" % f[e])
		elif not FX[e].contains("%") if FX.has(e) else false: out.append(FX[e])
		elif FX.has(e) and f[e] < 0.0 and FX[e].begins_with("-"): out.append(("+" + FX[e].substr(1)) % roundi(-f[e] * 100.0))
		elif e == "stamina": out.append("+%d stamina" % f[e])
		else: out.append(FX[e] % roundi(f[e] * 100.0))
	if I.get("wear", "") == "belt": out.append("4 caselle per armi e attrezzi")
	if I.has("quick"): out.append("%d slot rapidi" % I.quick if I.quick > 1 else "uno slot rapido")
	return ", ".join(out)
