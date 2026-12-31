class_name Cook
extends RefCounted
## Cucina a composizione libera (concept, 0.42): fino a sei ingredienti in una pentola o in una padella, quattro porzioni.
## Il piatto non e' un oggetto diverso per ogni ricetta: k e' sempre "potful", "panful" o "dish" e cio' che c'e' dentro sta
## nel numero `d` della pila, che gia' viaggia ovunque (zaini, rete, profilo). Bit: 0-2 porzioni, 3 padella, 4-10 percento
## di foraging, poi sei ingredienti da 5 bit (0 = niente). Fa 41 bit: un float a doppia precisione li tiene esatti.

const SLOTS := 6
const PORTIONS := 4
const TIME := 300.0            ## secondi di effetto di una porzione
const BOIL := 3.0              ## secondi sul fuoco
const LEAST := 2               ## ingredienti per fare una ricetta
const LV_MAX := 100
## in: dove si puo' usare. of: come si chiama nel nome del piatto. food, drink, hp: cio' che porta a ogni porzione. fx: il suo bonus.
## L'ORDINE E' NEI SALVATAGGI: si aggiunge solo in fondo.
const ING := {
	"meat": {"in": ["pot", "pan"], "of": "carne", "food": 9.0, "hp": 3.0, "fx": {"hp": 4.0}},
	"leg": {"in": ["pan"], "of": "zampe", "food": 7.0, "hp": 1.0, "fx": {"crit": 0.02}},
	"fungus": {"in": ["pot", "pan"], "of": "funghi", "food": 5.0, "hp": 1.0, "fx": {"regrow": 0.04}},
	"root": {"in": ["pot"], "of": "radici", "food": 3.0, "drink": 3.0, "fx": {"stamina": 5.0}},
	"moss": {"in": ["pot", "pan"], "of": "muschio", "food": 2.0, "drink": 1.0, "fx": {"climb_speed": 0.03}},
	"water": {"in": ["pot"], "of": "", "drink": 12.0, "fx": {"need": 0.04}},
	"l_blood": {"in": ["pot"], "of": "sangue", "food": 6.0, "drink": 3.0, "hp": 2.0, "fx": {"melee_dmg": 0.03}},
	"l_oil": {"in": ["pan"], "of": "", "food": 5.0, "fx": {"atk_speed": 0.025}},
	"l_sap": {"in": ["pot"], "of": "linfa", "drink": 6.0, "fx": {"mana_regen": 0.05}},
	"sea_meat": {"in": ["pot", "pan"], "of": "carne degli abissi", "food": 12.0, "hp": 4.0, "fx": {"hp": 5.0}},
}
const FULL := {"pot": "potful", "pan": "panful"}
const EMPTY := {"potful": "pot", "panful": "pan", "dish": "bowl"}
## Piatti a ricetta fissa fino alla 0.41: diventano una porzione che gli somiglia.
const OLD := {
	"roast": ["pan", ["meat", "meat", "meat", "l_oil"]], "grill": ["pan", ["leg", "leg", "leg", "l_oil"]], "skewer": ["pan", ["meat", "leg", "fungus", "l_oil"]],
	"soup": ["pot", ["fungus", "fungus", "fungus", "moss", "water"]], "stew": ["pot", ["meat", "meat", "meat", "fungus", "root", "water"]], "tea": ["pot", ["root", "root", "l_sap", "water"]],
}

static func pack(v: String, list: Array, lv: int, portions := PORTIONS) -> float:
	var x := portions | (8 if v == "pan" else 0) | (clampi(lv, 0, LV_MAX) << 4)
	for i in mini(list.size(), SLOTS): x |= (ING.keys().find(list[i]) + 1) << (11 + i * 5)
	return float(x)

static func portions(d: float) -> int: return int(d) & 7 if d > 0.0 else 0
static func level(d: float) -> int: return (int(d) >> 4) & 127 if d > 0.0 else 0
static func vessel(d: float) -> String: return "pan" if d > 0.0 and int(d) & 8 else "pot"
static func leave(d: float, n: int) -> float: return float((int(d) & ~7) | n)

static func list(d: float) -> Array:
	var out := []
	if d <= 0.0: return out
	for i in SLOTS:
		var j := (int(d) >> (11 + i * 5)) & 31
		if j > 0 and j <= ING.size(): out.append(ING.keys()[j - 1])
	return out

## Quanti di ogni ingrediente, dal piu' abbondante.
static func tally(l: Array) -> Dictionary:
	var n := {}
	for k in l: n[k] = n.get(k, 0) + 1
	var ks := n.keys()
	ks.sort_custom(func(a, b): return n[a] > n[b] if n[a] != n[b] else ING.keys().find(a) < ING.keys().find(b))
	var out := {}
	for k in ks: out[k] = n[k]
	return out

static func fits(k: String, v: String) -> bool:
	return ING.has(k) and (v == "" or v in ING[k].in)

## Somma di tutti gli ingredienti, piu' l'uno per cento per ogni livello di foraging di chi li ha trovati. Stessa forma di Bal.FOOD.
static func food(d: float) -> Dictionary:
	var more := 1.0 + level(d) / 100.0
	var out := {"food": 0.0, "drink": 0.0, "hp": 0.0, "rest": 15.0, "warm": 50.0 if vessel(d) == "pot" else 25.0, "time": TIME, "fx": {}}
	for k in list(d):
		for q in ["food", "drink", "hp"]: out[q] += ING[k].get(q, 0.0) * more
		for e in ING[k].fx: out.fx[e] = out.fx.get(e, 0.0) + ING[k].fx[e] * more
	return out

static func title(d: float) -> String:
	var n := tally(list(d))
	var who := n.keys().filter(func(k): return ING[k].of != "").map(func(k): return ING[k].of)
	var base := "Zuppa"
	if vessel(d) == "pan": base = "Arrosto" if who.all(func(w): return w in ["carne", "zampe", "carne degli abissi"]) else "Saltato"
	elif n.has("meat") or n.has("sea_meat"): base = "Stufato"
	elif not n.has("fungus") and not n.has("l_blood"): base = "Infuso"
	if who.is_empty(): return "Acqua calda" if vessel(d) == "pot" else "Olio fritto"
	return "%s di %s" % [base, " e ".join(who.slice(0, 2))]

## Nome di una pila qualsiasi: i piatti dicono cosa c'e' dentro.
static func name_of(k: String, d: float) -> String:
	return title(d) if EMPTY.has(k) and d > 0.0 else Bal.info(k).name

## Bonus scritti: more = quanto rende a chi mangia (maestria Cucina).
static func bonus(fx: Dictionary, more := 1.0) -> Array:
	var out := []
	for e: String in fx:
		var v: float = fx[e] * more
		if e == "regrow": out.append("+%s vita al minuto" % String.num(v * 60.0, 1))
		elif e == "hp": out.append("+%s vita massima" % String.num(v, 0 if v >= 10.0 else 1))
		elif e == "stamina": out.append("+%s stamina" % String.num(v, 0 if v >= 10.0 else 1))
		else:
			var n := String.num(absf(v) * 100.0, 0 if absf(v) >= 0.1 else 1)
			out.append(Gear.FX[e].replace("%+d", "+%d").replace("%d", n).replace("%%", "%"))
	return out

## Oggetti di versioni vecchie: [nome, usi] di adesso.
static func modern(k: String, d: float) -> Array:
	return ["dish", pack(OLD[k][0], OLD[k][1], 0, 1)] if OLD.has(k) else [k, d]
