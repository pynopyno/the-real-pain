class_name Sling
extends RefCounted
## Borsa porta melma (concept del committente): fino a tre addosso, dieci unita' l'una, un solo tipo di cose da lancio per volta.
## Il contenuto sta nel numero d dell'oggetto "slimebag": tipo * 100 + unita'. 0 o meno = vuota. Cosi' passa da solo in zaini, deposito, salvataggi e rete.

const K := "slimebag"
const ROOM := 10.0
const KINDS := ["", "slime", "stone", "boom"]                   ## ordine nei salvataggi: solo in fondo
const UNITS := {"slime": 1.0, "stone": 2.0, "boom": 1.0}        ## unita' occupate da un pezzo
const SLOTS := ["sling1", "sling2", "sling3"]
const FULL := 110.0                                             ## piena di melma

static func kind(d: float) -> String:
	return KINDS[clampi(int(d / 100.0), 0, KINDS.size() - 1)] if d > 0.0 else ""

static func units(d: float) -> float:
	return clampf(d - int(d / 100.0) * 100.0, 0.0, ROOM) if d > 0.0 else 0.0

## La melma resta melma anche a zero, perche' si riforma; il resto, finito, lascia la borsa vuota.
static func code(k: String, u: float) -> float:
	return KINDS.find(k) * 100.0 + clampf(u, 0.0, ROOM) if k == "slime" or k != "" and u > 0.01 else 0.0

static func pieces(d: float) -> int:
	return floori(units(d) / UNITS[kind(d)] + 0.001) if kind(d) != "" else 0

static func takes(d: float, k: String) -> bool:
	return k != "slime" and UNITS.has(k) and kind(d) in ["", k]

## Quanti pezzi di k ci entrano ancora.
static func space(d: float, k: String) -> int:
	return floori((ROOM - units(d)) / UNITS[k] + 0.001) if takes(d, k) else 0      # takes: esclude cio' che non si lancia

static func tell(d: float) -> String:
	var k := kind(d)
	if k == "": return "Vuota"
	return "%s, %d%%" % [Bal.info(k).name, roundi(units(d) * 10.0)] if k == "slime" else "%s ×%d, %d unità su 10" % [Bal.info(k).name, pieces(d), roundi(units(d))]

static func label(d: float) -> String:
	return "" if kind(d) == "" else "%d%%" % roundi(units(d) * 10.0) if kind(d) == "slime" else str(pieces(d))

static func tint(k: String) -> Color:
	return {"slime": Hud.SLIME, "stone": Color(0.50, 0.48, 0.43), "boom": Hud.OCHRE}.get(k, Hud.MOSS)

## Piccolo segno del contenuto, in basso a sinistra in un riquadro, e quanto ce n'e' in basso a destra.
static func mark(o: CanvasItem, r: Rect2, d: float, a := 1.0) -> void:
	var k := kind(d)
	if k == "": return
	o.draw_rect(Rect2(r.position + Vector2(3, r.size.y - 6), Vector2(r.size.x - 6, 3)), Color(Hud.NIGHT, a))
	o.draw_rect(Rect2(r.position + Vector2(3, r.size.y - 6), Vector2((r.size.x - 6) * units(d) / ROOM, 3)), Color(tint(k), a))
	if k != "slime": Hud.draw_icon(o, k, r.position + Vector2(r.size.x - 9, 10), Color(Hud.BONE, a), 0.38)

## La dotazione: chi parte ha una borsa di melma piena. Chi ne ha gia' le ritrova riempite, ma non gli si tocca il resto.
static func supply(g: Gear) -> void:
	var some := false
	for s in SLOTS:
		if g.on.has(s) and kind(g.on[s].d) == "slime":
			g.on[s].d = FULL
			some = true
	if some: return
	for s in SLOTS:
		if not g.on.has(s) or kind(g.on[s].d) == "":
			g.on[s] = {"k": K, "d": FULL}
			return

## Il modello: la borsa da reggere nella sinistra, con la bocca in alto.
static func model() -> Node3D:
	var n := ItemModel.make(K)
	n.scale = Vector3.ONE * 1.15
	return n
