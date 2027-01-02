class_name Player
extends CharacterBody3D
## Esploratore locale: cammino, arrampicata, corde a pendolo, picchetti, scale.

enum M { WALK, CLIMB, LADDER, MANTLE }

var game: Game
var gen: CaveGen
var cam: Camera3D
var cap := CapsuleShape3D.new()
var col := CollisionShape3D.new()

var mode := M.WALK
var hp := 100.0
var stamina := 100.0
var fatigue := 0.0
var fear := 0.0
var alive := true
var frozen := true
var hugged_by:=-1
var hug_time:=0.
func embrace(id:int) -> void:
	if not alive or hug_time>0.:return
	hugged_by=id
	hug_time=8.
	velocity=Vector3.ZERO
	_swing.clear()
	hammer.clear()
	_guard_on=false
	guarding=false
	aiming=false
	pull=0.
	charge=0.
	_charge_off=true

func let_go(id:int) -> void:
	if hugged_by==id:
		hugged_by=-1
		hug_time=0.


var bag := Bag.new(0)
var sack: Bag                  # borsa nella sinistra, o null
var gear := Gear.new()         # cio' che indosso
## Punti rimasti alle protezioni di gomma, se le indosso.
var armor: float:
	get: return maxf(0.0, gear.on.body.d) if gear.on.has("body") and gear.on.body.k == "armor" else 0.0
	set(v):
		if v > 0.0: gear.on["body"] = {"k": "armor", "d": v}
		elif armor > 0.0: gear.on.erase("body")
var _pick_t := 0.0             # trazione della piccozza
var _pick_m := 0.0             # metri di parete non ancora scalati dalla sua durata
var _pick_at := Vector3.ZERO
var hand := 0
var torch_on := false          # torcia elettrica al petto
var torch_max := 100.0         # secondi con una batteria: il 5% del percorso, vedi _ready
var torch_fuel := -1.0
var sling := "sling1"      ## la borsa porta melma che G ha in mano
var heave := 0.0            ## potenza del lancio mentre si mira, 0..1
## Percento di melma nella borsa piu' piena; scriverlo riempie o vuota la prima che ne contiene.
var slime: float:
	get:
		var v := 0.0
		for s in Sling.SLOTS:
			if gear.on.has(s) and Sling.kind(gear.on[s].d) == "slime": v = maxf(v, Sling.units(gear.on[s].d) * 10.0)
		return v
	set(v):
		for s in Sling.SLOTS:
			if gear.on.has(s) and Sling.kind(gear.on[s].d) in ["slime", ""]:
				gear.on[s].d = Sling.code("slime", v / 10.0)
				return

var yaw := 0.0
var pitch := 0.0
var crouched := false
var prone := false             ## sdraiato (Ctrl): si striscia; resta crouched
var lie_yaw := 0.0             ## sdraiati: verso del corpo, dai piedi al petto; lo sguardo gli gira attorno
var _firm: Array[Vector3] = []   ## ultimi appoggi buoni, per uscire da un incastro
var _wedge := 0.0
var _lie := false              ## lo si vuole: ci si rialza appena sopra c'e' posto
var _eye := 1.62

# legame: {kind: "rope"/"cord", id, piv: PackedVector3Array, len, max}
var tie := {}
var _taut := false
var line_motion := preload("res://scripts/rope_motion.gd").new()
var _line_step := false
var _release_time := 0.
var _end_cue := false

var wall_n := Vector3.BACK
var rock := 0
var _grip_pos := Vector3.ZERO
var _grip_t := 0.0
var _slip := 0.0
var _regen_delay := 0.0
var _air_speed := 0.0
var _coyote := 0.0
var water := Vector4.ZERO      ## x: profondita' sopra i piedi, yzw: corrente
var _told_river := false
var _step := 0.0
var _ab_wet := 0
var _ab_swim := 0.0
var _ab_contact := 0
var _ab_prev_speed := 0.0

func _ab_green() -> bool:
	return CaveWorld.green(gen,global_position) > 0.55 or (game.world != null and not game.world.grass_near(global_position,0.65).is_empty())

func _ab_scrape(stone:bool) -> void:
	var now:=Time.get_ticks_msec()
	if now<_ab_contact: return
	_ab_contact=now+420
	var key:="striscia_roccia" if stone else "striscia_erba"
	Sfx.at(key,global_position,-15.0,randf_range(.92,1.05),23.0)

var _gait := 0.0          # 0 fermo, 1 al passo: sfuma il movimento della testa
var _dip := 0.0
var _dip_v := 0.0
var _climb_step := 0.0
var _loose := 0.0             ## da quanto le mani non trovano roccia
var _snag := 0.0              ## da quanto il corpo spinge in parete senza avanzare
var _snag_n := Vector3.ZERO
var _snag_t := 0.0
var _brake := 0.0             ## velocita' che resta da smaltire dopo essersi aggrappati cadendo
var _brake_cost := 0.0        ## stamina al secondo, mentre si frena
var _mantle := {}
var _right_wall := Vector3.RIGHT
var _exit_axis := Vector3.ZERO
var _exit_key := 0.
var _rope_climb := false      ## [W] sta salendo: si guarda in su

## Riferimento solidale alla roccia. Sul soffitto trasporta l'asse
## della parete precedente invece di ricavarlo dal movimento della testa.
func wall_axis(normal:Vector3) -> Vector3:
	var side := Vector3.UP.cross(normal)
	if side.length_squared() < .12:
		side = _right_wall.slide(normal)
		if side.length_squared()<.001: side = Vector3.RIGHT.slide(normal)
	_right_wall = side.normalized()
	return _right_wall

func _walk_basis(x:float) -> Basis:
	if x==0. or x!=_exit_key: _exit_key=0.
	if _exit_key!=0.:
		return Basis(_exit_axis,Vector3.UP,_exit_axis.cross(Vector3.UP))
	return Basis(Vector3.UP,yaw)
var _lip := {}                ## sporgenza che si sta superando: vedi _try_lip
var _no_lip := 0.0
var in_hole := false          ## davanti alle mani c'e' una finestra o una buca stretta: si tira dritto
var _ladder := {}
var _no_grab := 0.0
var _no_mantle := 0.0
var _air_t := 0.0
var moving := 0.0
var sitting := false
var _rest_id := 0
var _rested := {}

var mags := {"pistol": 7, "pistol2": 12, "pistol3": 15, "shotgun": 3, "shotgun2": 5, "shotgun3": 7, "foam": 8, "crossbow": 0}   # colpi in canna
var _gun_t := 0.0
var pull := 0.0                ## arco teso, da 0 a 1
var _pull_off := false         ## rinunciato: si ricomincia ripremendo
var curse := 0.0               ## secondi di maledizione: passo lento, il mana non torna
var reloading := 0.0           # secondi che mancano
var hit_t := 0.0               # segno di colpo a segno
var hit_head := false
var spell_t := 0.0             # lo stesso per la magia, da 1 a 0, col suo colore
var spell_col := Color.WHITE
var _back := -1                # arma da riprendere dopo una martellata
var _blow_t := 0.0
var hammer := {}               # minigioco del picchetto
var hold := {"what": "", "t": 0.0, "need": 1.0}
var target := {}
var shake := 0.0
var _safe := 0.0              ## secondi senza danni, appena rianimato
var aim_open := 0.0            ## quanto e' largo il mirino: movimento
var aiming := false            ## destro tenuto con un'arma da fuoco o la balestra: si mira
var focus := 0.0               ## quanto si e' stretta la mira, da 0 a 1. Ogni colpo la azzera
var zoom := 0.0
var _bloom := 0.0              ## e colpi appena sparati
var _rc := Vector2.ZERO        ## rinculo: alzata e scarto della vista, torna a zero da solo
var _rc_to := Vector2.ZERO
var hurt_fx := 0.0
var _tgt := 0.0
var bot := {}                  # input simulato nei test
var _torch: SpotLight3D
var _bounce: SpotLight3D
var _beam := Basis()
var _vm: ViewModel

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.35
	cap.radius = 0.34
	cap.height = 1.75
	col.shape = cap
	col.position.y = 0.875
	add_child(col)
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 0.05
	cam.far = 260
	cam.position.y = _eye
	add_child(cam)
	cam.make_current()
	_torch = chest_lamp()
	_torch.light_cull_mask = 1
	_torch.shadow_enabled = true
	_torch.shadow_bias = 0.05
	_torch.light_volumetric_fog_energy = 1.6
	torch_max = maxf(Bal.TORCH_MIN, gen.length_of(gen.path) * Bal.TORCH_PATH / Bal.TRAVEL_SPEED) * (1.0 + Bal.TORCH_STEP * game.main.up("torch"))
	if torch_fuel < 0.0: torch_fuel = torch_max
	cam.add_child(_torch)
	# Luce diffusa attorno al fascio. Solo per la vista locale, senza toccare
	# portata, consumo, rilevamento o luce degli altri esploratori.
	_bounce=SpotLight3D.new()
	_bounce.light_color=Color(.89,.92,.87)
	_bounce.spot_angle=68.0
	_bounce.spot_angle_attenuation=1.36
	_bounce.spot_range=8.5
	_bounce.light_cull_mask=1
	_bounce.light_volumetric_fog_energy=.0
	_bounce.light_energy=0.
	_torch.add_child(_bounce)
	_vm = ViewModel.new()
	_vm.player = self
	cam.add_child(_vm)

# ------------------------------------------------------------------ utilita'

func chest() -> Vector3:
	return global_position + Vector3.UP * (cap.height * 0.62)

## L'esploratore che sta giocando: attributi, maestrie, perk.
var hero: Hero:
	get: return game.main.hero

## A stomaco pieno, secondi rimasti.
var fed := 0.0                 ## secondi che restano del pasto cucinato
var meal_d := -1.0             ## che piatto e' (Cook)
var meal := ""                 ## quale, e con che effetti
var meal_fx := {}
var hunger := 100.0            ## 100 sazio, 0 a digiuno
var thirst := 100.0            ## 100 dissetato, 0 a secco
var temp := 0.0                ## sotto zero freddo, sopra caldo
var wet := 0.0

func max_hp() -> float:
	return 100.0 + hero.v("hp")

func top_stamina() -> float:
	return 100.0 + hero.v("stamina")

func max_stamina() -> float:
	return clampf(top_stamina() - fatigue - 25.0 * short(hunger) - maxf(0.0, 60.0 - hp) * 0.35, 20.0, top_stamina())

func carry_limit() -> float:
	return Bal.CARRY_LIMIT * (1.0 + hero.v("carry"))

## Esperienza in una maestria, con l'avviso se si sale di livello.
func learn(m: String, xp: float) -> void:
	var had: int = hero.d.get("pend", []).size()
	if hero.gain(m, xp) == 0: return
	game.main.save()
	game.hud.say("%s %d" % [Hero.MAST[m][0], hero.level(m)], "up")
	if hero.d.pend.size() > had:
		game.hud.say("Perk: [K]", "medal")
		Sfx.play("piton_ok", 0.0, 1.6)

## Danno finale di un mio colpo: critico, stomaco pieno. what: "melee_dmg", "gun_dmg", "throw", "spell_dmg".
func power(what: String) -> float:
	var k := 1.0 + hero.v(what) + (hero.v("food_dmg") if fed > 0.0 else 0.0)
	if Hero.SKILL.has(what): k *= hero.skill(what)
	return k * (Bal.CRIT_MULT if hero.exists() and randf() < Bal.CRIT + hero.v("crit") + (hero.v("spell_crit") if what == "spell_dmg" else 0.0) else 1.0)

func heal(v: float) -> void:
	hp = minf(max_hp(), hp + v * (1.0 + hero.v("heal")))

## Solo cio' che si porta: dalla 0.49 niente piu' 4 kg fissi, che a zaino vuoto non si spiegavano.
func weight() -> float:
	var w := bag.weight() + gear.weight()
	if sack: w += sack.weight()
	return w

func load_f() -> float:
	return weight() / carry_limit()

## Quanto il carico rallenta il passo e la scalata: 1 = per niente. Sotto Bal.LOAD_FREE si cammina a passo pieno.
func load_walk() -> float:
	return lerpf(1.0, 0.55, clampf((load_f() - Bal.LOAD_FREE) / (1.0 - Bal.LOAD_FREE), 0, 1)) * (0.4 if load_f() > 1.0 else 1.0)
func load_climb() -> float:
	return lerpf(1.0, 0.65, clampf(load_f(), 0, 1))

func loot_value() -> int:
	return bag.value() + (sack.value() if sack else 0)

func item() -> String:
	return Bal.HAND_ITEMS[hand]

func count(k: String) -> int:
	if k == "fist": return 1      # le mani ci sono sempre
	if k == Sling.K: return slings().size()      # solo quelle addosso: nello zaino non si impugnano
	if Bal.SONGS.has(k): return mini(1, bag.count("lute"))      # chi ha il liuto sa i canti
	return bag.count(k)

## Quanti ne ho in tutto, borsa compresa.
func have(k: String) -> int:
	if k == "water": return sips()
	return bag.count(k) + (sack.count(k) if sack else 0)

## Nello zaino, poi nella borsa; cio' che non entra finisce a terra.
func add_item(k: String, n: int, d := -1.0) -> void:
	if d < 0.0 and Cook.ING.has(k): d = float(hero.level("foraging"))      # l'ingrediente vale quanto l'occhio di chi lo trova
	n = bag.add(k, n, d)
	if n > 0 and sack: n = sack.add(k, n, d)
	if n > 0 and bag.sort(): n = bag.add(k, n, d)      # prima di lasciarlo a terra prova a riordinare
	if n > 0: n = _slot_in(k, n, d)
	if k in Bal.QUICK: fill_quick()
	if n == 1 and Bal.info(k).has("wear"):      # nelle tasche non entra, ma se il posto addosso e' libero si indossa
		var to := gear.place(k)
		if to != "" and not gear.on.has(to):
			equip(to, k, d if d >= 0.0 else float(Bal.info(k).get("uses", -1)))
			game.hud.say("Indossato", k)
			return
	if n > 0:
		toss(k, n, d)
		game.hud.left(k, n)
		game.hud.say("Zaino pieno: [Tab]", "pack", true)

## Zaino pieno, ma c'e' uno slot rapido libero: ci si infila una pila. Restituisce quanto resta fuori.
func _slot_in(k: String, n: int, d: float) -> int:
	if not k in Bal.HAND_ITEMS or k in ["fist", Sling.K] or bag.slotted().any(func(s): return s.k == k): return n
	var i := quicks.find(k)
	if i < 0 or i >= gear.quick():
		i = -1
		for j in gear.quick():
			if quicks[j] == "" or count(quicks[j]) <= 0: i = j; break
		if i < 0: return n
		if k in quicks: quicks[quicks.find(k)] = ""
		quicks[i] = k
	var m := mini(n, int(Bal.info(k).get("stack", 1)))
	bag.st.append({"k": k, "n": m, "x": Bag.SLOT, "y": 0, "r": false, "d": d if d >= 0.0 else float(Bal.info(k).get("uses", -1))})
	return n - m

## Chi stava in uno slot che non e' piu' suo: nello zaino se c'e' posto, se no a terra.
func _unslot() -> void:
	bag.settle()
	for s in bag.slotted():
		if quicks.find(s.k) in range(gear.quick()): continue
		bag.st = bag.st.filter(func(q): return not is_same(q, s))
		toss(s.k, s.n, s.d)
		game.hud.left(s.k, s.n)

## Cosa si puo' impugnare, indossare o mettere in spalla da terra senza raccoglierlo (0.50): [oggetto, verbo], [] se niente.
func grasp(ob: Dictionary) -> Array:
	if ob.kind == "bag": return ["pack", "in spalla, lasci il tuo"] if bag.kind > 0 and int(ob.data.bag[0]) in range(1, Bag.MAX_PACK + 1) else []
	if ob.kind != "drop": return []
	var ks: Array = ob.data.items.keys()
	for k: String in ks.filter(func(q): return Bal.MELEE.has(q) or Bal.WEAPONS.has(q)) + ks:
		if k == "oldpack":
			if bag.kind < Bag.MAX_PACK: return [k, "in spalla"]
		elif k == "sack":
			if sack == null: return [k, "prendila in mano"]
		elif Bal.info(k).has("wear"):
			if gear.place(k) != "": return [k, "indossa"]
		elif k in Bal.HAND_ITEMS: return [k, "impugna"]
	return []

var _press := {}      ## E premuto su qualcosa che si puo' anche impugnare: si decide al rilascio
var _wish := {}       ## {k, t}: cio' che arriva dall'host va in mano o addosso, non nello zaino

func _seize(id: int) -> void:
	if not Net.objs.has(id): return
	var what := grasp(Net.objs[id])
	if what.is_empty(): return
	if what[0] == "pack": doff()      # il mio resta qui, con dentro le sue cose
	else: _wish = {"k": what[0], "t": Time.get_ticks_msec()}
	Net.take(id)

## Vero se cio' che e' arrivato era da impugnare o indossare, e l'ho fatto.
func wished(k: String, n: int, d: float) -> bool:
	if _wish.get("k", "") != k or Time.get_ticks_msec() - int(_wish.t) > 3000: return false
	_wish = {}
	if k == "oldpack" and bag.kind < Bag.MAX_PACK: bag.grow(bag.kind + 1)
	elif k == "sack" and sack == null: sack = Bag.new(10)
	elif Bal.info(k).has("wear") and gear.place(k) != "": equip(gear.place(k), k, d if d >= 0.0 else float(Bal.info(k).get("uses", -1)))
	elif k in Bal.HAND_ITEMS:
		_put_away()
		var most: int = Bal.info(k).get("stack", 1)
		bag.hold(k, mini(n, most), d)
		if n > most: add_item(k, n - most, d)
		if k in Bal.QUICK: fill_quick()
		if item() == k: _vm.swap()
		_select(Bal.HAND_ITEMS.find(k))
		return true
	else: return false
	if n > 1: add_item(k, n - 1, d)
	Sfx.play("rope", -6.0, 1.0)
	return true

## Si passa ad altro: cio' che si impugnava va nello zaino, o a terra se non c'e' posto. Appesi lo si tiene.
func _put_away() -> void:
	var h := bag.held()
	if h.is_empty() or bag.stow() or not is_on_floor(): return
	bag.st = bag.st.filter(func(s): return not is_same(s, h))
	toss(h.k, h.n, h.d)
	game.hud.left(h.k, h.n)
	game.hud.say("Lasciato a terra: non c'è posto", h.k, true)

func toss(k: String, n: int, d := -1.0) -> void:
	var a := randf() * TAU
	Net.place("drop", {"pos": gen.drop(global_position + Vector3(cos(a) * 0.5, 0.8, sin(a) * 0.5), 60.0) + Vector3.UP * 0.03, "items": {k: n}, "dur": {k: d}})

## Senza zaino la ricetta e' quella, facile, del primo.
func recipe(i: int) -> Dictionary:
	return Bal.FIRST_PACK if Bal.RECIPES[i].out == "pack" and bag.kind == 0 else Bal.RECIPES[i]

func can_craft(i: int) -> bool:
	var r := recipe(i)
	if not game.main.knows(r.out): return false
	if r.out == "pack" and bag.kind >= Bag.MAX_PACK: return false
	if Bal.hot(r.out) and not can_cook(): return false
	for k in r.need:
		if have(k) < r.need[k]: return false
	return true

func craft(i: int) -> void:
	var r := recipe(i)
	if not can_craft(i):
		Sfx.play("empty", -10.0)
		if Bal.hot(r.out) and not can_cook(): game.hud.say("Serve un fuoco vicino", "fire", true)
		return
	var xp := 0.0
	for k in r.need:
		var n: int = r.need[k]
		xp += n * 2.0
		if k == "water":
			sip(n)
			continue
		if n > 1 and randf() < hero.v("save"):      # un pezzo avanza
			n -= 1
			game.hud.say("Risparmiato 1", k)
		var left := bag.remove(k, n)
		if left > 0: sack.remove(k, left)
		if k.begins_with("l_") and not Bal.vialed(r.out): add_item("vial", r.need[k])
	Sfx.play("ladder" if r.need.has("metal") else "rope", -6.0, 1.2)
	if r.out == "pack": bag.grow(bag.kind + 1)
	elif r.out == Sling.K and gear.place(Sling.K) != "" and not gear.on.has(gear.place(Sling.K)): equip(gear.place(Sling.K), Sling.K, 0.0)      # c'e' posto: subito addosso
	else: add_item(r.out, r.get("n", 1) + int(Bal.POTIONS.has(r.out) and randf() < hero.v("twin")))
	learn(Hero.craft_of(r.out), xp * (2.5 if r.out == "serum" or Bal.hot(r.out) else 1.0))

## Smonta un pezzo della pila.
## Dopo ogni cambio di vestiti: effetti, caselle della cintura, e cio' che non ci sta piu' trova un altro posto.
func geared() -> void:
	hero.wear(gear.fx())
	hp = minf(hp, max_hp())
	for s in bag.gird(gear.belts()): add_item(s.k, s.n, s.d)
	_unslot()
	fill_quick()

## Indossa un oggetto gia' tolto dallo zaino. Cio' che c'era torna fra le mie cose.
func equip(slot: String, k: String, d: float) -> void:
	var old: Dictionary = gear.on.get(slot, {})
	gear.on[slot] = {"k": k, "d": d}
	geared()
	if not old.is_empty(): add_item(old.k, 1, old.d)
	Sfx.play("rope", -6.0, 0.9)

func unequip(slot: String) -> Dictionary:
	var x: Dictionary = gear.on.get(slot, {})
	if x.is_empty(): return x
	gear.on.erase(slot)
	geared()
	Sfx.play("rope", -8.0, 1.2)
	return x

func scrap(b: Bag, s: Dictionary) -> void:
	if not Bal.SCRAP.has(s.k): return
	_one(b, s)
	if s.k == Sling.K and not Sling.kind(s.d) in ["", "slime"]: add_item(Sling.kind(s.d), Sling.pieces(s.d))      # cio' che c'era dentro
	for k in Bal.SCRAP[s.k]: add_item(k, Bal.SCRAP[s.k][k])
	learn("crafting", 1.5)
	Sfx.play("rope", -6.0, 1.5)

func _one(b: Bag, s: Dictionary) -> void:
	s.n -= 1
	if s.n <= 0: b.st = b.st.filter(func(x): return not is_same(x, s))

func use_from(b: Bag, s: Dictionary, ui: BagUi) -> void:
	match s.k:
		"oldpack":
			if bag.kind >= Bag.MAX_PACK: game.hud.say("Zaino già al massimo   [X] smonta", "pack")
			else:
				_one(b, s)
				bag.grow(bag.kind + 1)
				Sfx.play("rope", -6.0, 1.1)
		"lute":
			if not is_same(b, bag) and bag.add("lute", 1) == 0: _one(b, s)
			if count("s_march") > 0:
				_select(Bal.HAND_ITEMS.find("s_march"))
				ui.close()
			else: game.hud.say("Fai posto", "pack", true)
		"sack":
			if sack: game.hud.say("Mani occupate", "sack", true)
			else:
				_one(b, s)
				sack = Bag.new(10)
				Sfx.play("rope", -6.0, 0.9)
		_:
			if Bal.info(s.k).has("wear"):
				var to := gear.place(s.k)
				if to == "": game.hud.say("Già indossato", s.k, true)
				else:
					_one(b, s)
					equip(to, s.k, s.d)
			elif Sling.UNITS.has(s.k):      # nella prima borsa addosso che li accetta
				var l := slings().filter(func(x): return Sling.space(gear.on[x].d, s.k) > 0)
				if l.is_empty(): game.hud.say("Nessuna borsa libera: svuotane una", Sling.K, true)
				else: fill_sling(gear.on[l[0]], b, s, s.n)
			elif s.k in ["pot", "pan"]:
				if can_cook():
					ui.close()
					game.hud.cook.open(s.k)
				else: game.hud.say("Serve un fuoco vicino", "fire", true)
			elif s.k in Bal.HAND_ITEMS:
				if not is_same(b, bag):      # dalla borsa alla cintura
					b.st = b.st.filter(func(x): return not is_same(x, s))
					s.n = bag.add(s.k, s.n, s.d)
					if s.n > 0: b.st.append(s)
				if count(s.k) > 0:
					bag.lead(s)      # fra piu' piatti, proprio questo
					_select(Bal.HAND_ITEMS.find(s.k))
					ui.close()
				else: game.hud.say("Fai posto", "pack", true)

## Da una pila dello zaino a una borsa porta melma (to = posto addosso o pila nello zaino: conta solo il suo d).
func fill_sling(to: Dictionary, b: Bag, s: Dictionary, n: int) -> int:
	var r := stuff(float(to.d), s.k, mini(n, s.n))
	to.d = r[0]
	for i in r[1]: _one(b, s)
	if r[1] > 0: Sfx.play("break_stone", -16.0, 1.5)
	return r[1]

## In spalla: cio' che avevo in tasca resta dov'era.
func wear(pk: Bag) -> void:
	var old := bag.st
	pk.gird(gear.belts())
	bag = pk
	for s in old:
		if bag.fits(s.k, s.x, s.y, s.r): bag.st.append(s)
		else: add_item(s.k, s.n, s.d)
	Sfx.play("rope", -6.0, 1.1)

## Si toglie lo zaino e lo lascia a terra: le tasche restano.
func doff() -> void:
	if not bag.is_pack(): return
	Net.place("bag", {"pos": gen.drop(global_position + Vector3.UP * 0.8, 60.0) + Vector3.UP * 0.02, "bag": bag.split().data(), "name": "Zaino di " + Net.my_name})
	Sfx.play("rope", -6.0, 0.8)

## Lascia a terra la borsa, con tutto dentro.
func put_down() -> void:
	if sack == null: return
	Net.place("bag", {"pos": gen.drop(global_position + Vector3.UP * 0.8, 60.0) + Vector3.UP * 0.02, "bag": sack.data(), "name": ("Zaino" if sack.is_pack() else "Borsa di " + Net.my_name)})
	sack = null
	Sfx.play("rope", -6.0, 0.8)

func ray(a: Vector3, b: Vector3, mask := 1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask)
	return get_world_3d().direct_space_state.intersect_ray(q)

func key(a: String) -> bool:
	if not bot.is_empty():
		return bot.get(a, false)
	return Input.is_action_pressed(a) and game.input_ok()

func tapped(a: String) -> bool:
	if not bot.is_empty():
		if bot.get("tap_" + a, false):
			bot.erase("tap_" + a)
			return true
		return false
	return Input.is_action_just_pressed(a) and game.input_ok()

func spend(v: float) -> void:
	stamina = maxf(0.0, stamina - v)
	_regen_delay = 0.7

func damage(v: float, why := "") -> void:
	if not alive or v <= 0.0 or _safe > 0.0:
		return
	hp -= v
	sitting = false
	hurt_fx = clampf(hurt_fx + v / 35.0, 0.15, 1.0)
	if v > 3.0:
		shake = minf(1.0, shake + v / 40.0)
		Sfx.play("ferita" if hp>0. else "ultimo_fiato",-6.,randf_range(.97,1.03))
	if hp <= 0.0:
		hp = 0.0
		alive = false
		game.main.camp_ui.leave()
		untie()
		game.on_death(why)

var mana := Bal.MANA
var _mana_wait := 0.0
var feather := 0.0             ## secondi di caduta lenta (runa della piuma)
var ward := 0.0                ## colpi che la scorza assorbe ancora
var ward_t := 0.0
var soothed := 0.0             ## secondi prima che un'altra cura runica valga per intero, da chiunque arrivi
var barked := 0.0              ## idem per la scorza

## Quota di una runa di sostegno che attecchisce, se ne ho appena ricevuta una uguale.
static func fresh(left: float) -> float:
	return lerpf(1.0, Bal.RUNE_STALE, clampf(left / Bal.RUNE_REST, 0.0, 1.0))

func top_mana() -> float: return maxf(10.0, Bal.MANA + hero.v("mana"))

## Il mana torna dopo qualche secondo senza lanciare, e molto prima seduti a riposare.
func _arcane(dt: float) -> void:
	_mana_wait -= dt
	curse = maxf(0.0, curse - dt)
	feather = maxf(0.0, feather - dt)
	soothed = maxf(0.0, soothed - dt)
	barked = maxf(0.0, barked - dt)
	ward_t -= dt
	_brew(dt)
	if ward_t <= 0.0: ward = 0.0
	if curse <= 0.0 and (_mana_wait <= 0.0 or sitting or hero.v("flow") > 0.0):
		mana += Bal.MANA_REGEN * (1.0 + hero.v("mana_regen")) * (Bal.MANA_REST if sitting else 1.0) * dt
	mana = clampf(mana, 0.0, top_mana())

var brews := {}                ## pozioni in corso: {quale: {t, fx}}
var songs := {}                ## canti che sento: {quale: {s, t}}

func drink(k: String) -> void:
	var P: Dictionary = Bal.POTIONS[k]
	if bag.remove(k) > 0: return
	var more := (1.0 + hero.v("brew")) * hero.skill("brew")
	if P.has("time"):
		var fx := {}
		for e in P.fx: fx[e] = P.fx[e] * more
		brews[k] = {"t": P.time * (1.0 + hero.v("brew_time") + hero.v("buff")), "fx": fx}
		_mix()
	if P.has("hp"): heal(P.hp * more)
	if P.has("mana"): mana = minf(top_mana(), mana + P.mana * more)
	if P.has("stamina"): stamina = max_stamina()
	learn("alchimia", 6.0)
	add_item("vial", 1)
	if count(k) <= 0: _back = Bal.HAND_ITEMS.find(melee())
	Sfx.play("splat", -14.0, 1.6)

func _brew(dt: float) -> void:
	var over := false
	for k in brews.keys():
		brews[k].t -= dt
		if brews[k].t <= 0.0:
			brews.erase(k)
			over = true
	var now := game.magic.heard(self)
	for k in now: over = over or not songs.has(k) or songs[k].s != now[k].s
	over = over or now.size() != songs.size()
	songs = now
	if over: _mix()

## Pozioni e canti insieme, dentro gli effetti dell'esploratore.
func _mix() -> void:
	var sum := {}
	for k in brews:
		for e in brews[k].fx: sum[e] = sum.get(e, 0.0) + brews[k].fx[e]
	for k in songs:
		for e in Bal.SONGS[k].fx: sum[e] = sum.get(e, 0.0) + Bal.SONGS[k].fx[e] * songs[k].s
	hero.drug(sum)
	hp = minf(hp, max_hp())
	stamina = minf(stamina, max_stamina())
	game.sight()

## Ha guardato bene l'ampolla o il reperto che aveva in mano.
func study(k: String) -> void:
	if bag.remove(k) > 0: return
	var it := Lore.reveal(k, hero.v("lore"))
	learn("alchimia" if k == "odd_brew" else "foraging", 10.0)
	game.hud.got(it)
	for x in it: add_item(x, it[x])
	if count(k) <= 0: _back = Bal.HAND_ITEMS.find(melee())
	Sfx.play("piton_ok", -8.0, 1.5)

var venom := 0.0               ## vita che il veleno deve ancora togliere

var bleed := 0.0               ## vita che la ferita aperta deve ancora togliere
func wound(v: float) -> void:
	if not alive or _safe > 0.0: return
	if bleed <= 0.0: game.hud.say("Ferita aperta: benda", "blood")
	bleed = minf(Bal.BLEED_MAX, bleed + v * (1.0 - hero.v("clot")))

## Toglie un pezzo da dove c'e'.
func drop_one(k: String) -> void:
	if bag.remove(k, 1) > 0 and sack: sack.remove(k, 1)

func poison(v: float) -> void:
	if not alive or _safe > 0.0: return
	if venom <= 0.0: game.hud.say("Benda o siero", "venom")
	venom = minf(Bal.VENOM_MAX, venom + v * (1.0 - hero.v("venom")))

## Rianimato da un compagno, dove giaceva il corpo.
func rise(pos: Vector3, bags: Dictionary) -> void:
	if bags.has(0): wear(Bag.from(bags[0]))      # le tasche erano rimaste a lui
	sack = Bag.from(bags[1]) if bags.has(1) else null
	global_position = pos + Vector3.UP * 0.15
	velocity = Vector3.ZERO
	mode = M.WALK
	wheel = {}; hammer = {}; untie(); _release_time = 0.; _exit_key=0.; target = {}; _mantle = {}; _ladder = {}
	hold = {"what": "", "t": 0.0, "need": 1.0}
	reloading = 0.0; charge = 0.0; _air_speed = 0.0; _air_t = 0.0; _brake = 0.0
	sitting = false
	prone = false; _lie = false; cap.radius = 0.34
	crouched = true      # si rialza da solo se sopra c'e' posto
	cap.height = 1.0
	if gen.sdf(pos + Vector3.UP * 1.0) > -0.08:      # morto in un'insenatura: ci si riprende sdraiati
		prone = true; _lie = true; lie_yaw = yaw
		cap.height = Bal.PRONE_H; cap.radius = 0.27
	col.position.y = cap.height * 0.5
	_eye = 0.4
	_rc = Vector2.ZERO; _rc_to = Vector2.ZERO
	hp = Bal.REVIVE_HP
	mana = maxf(mana, top_mana() * 0.3); feather = 0.0; ward = 0.0
	hunger = maxf(hunger, 40.0); thirst = maxf(thirst, 40.0); temp *= 0.4
	venom = 0.0
	bleed = 0.0
	curse = 0.0
	brews = {}; _mix()
	stamina = max_stamina() * 0.5
	_safe = Bal.REVIVE_SAFE
	visible = true
	col.disabled = false
	alive = true
	cam.make_current()
	Sfx.play("ferita",-8.0,.95)

## Colpito da una creatura: danno, spinta e, se drop, presa persa. Corda e cordino tengono comunque.
## guard: 0 non si para, 1 si para con tutto, 2 solo con lo scudo. Vero se qualcosa e' passato.
func struck(v: float, from: Vector3, push: float, drop: bool, why: String, guard := 0) -> bool:
	var held_up := false      # la guardia ha retto: passa poco danno, senza spinta
	if guard > 0:
		var left := _parried(v, from, guard)
		if left <= 0.0: return false
		held_up = left < v
		v = left
	if held_up: push = 0.0
	var away := (chest() - from).normalized()
	if is_instance_valid(_vm) and not held_up and _safe<=0. and alive:
		_vm.ricevi_urto(cam.global_basis.inverse()*away,v/27.)
	var firm := hero.v("firm") > 0.0      # il troll non si stacca
	if firm: push *= 0.4
	if mode == M.CLIMB and drop and not firm:
		mode = M.WALK
		_no_grab = 0.35
		_fix_len()
	if mode == M.LADDER and drop and not firm:
		mode = M.WALK
	if mode == M.WALK: velocity += away * push
	hammer = {}
	if not held_up: spend(12.0 if drop and not firm else 6.0)
	v *= 1.0 - hero.v("mres" if guard == 3 else "tough")      # 3 = magia
	var held := minf(ward, v)
	ward -= held
	v -= held
	if held > 0.0 and ward <= 0.0:
		game.hud.say("Scorza spezzata", "r_bark", true)
		Sfx.play("break_wood", -4.0, 0.8)
	var soak := minf(armor, v * Bal.ARMOR_SOAK)
	armor -= soak
	if soak > 0.0 and armor <= 0.0:
		game.hud.say("In pezzi", "armor", true)
		Sfx.play("corazza",-5.,1.)
	elif v>0.0 and not held_up and _safe<=0.0:
		Sfx.play("guscio" if soak>0. else ("taglio" if guard==1 else "proiettile"),-7.,1.)
	damage(v - soak, why)
	return not held_up

# ----------------------------------------------------------------- parata

const FOV := 78.0
var guarding := false
var guard_fx := 0.0        ## lampo della parata perfetta, da 1 a 0
var riposte := 0.0         ## secondi in cui il prossimo colpo fa piu' male
var _guard_t := 0.0        ## da quanto e' alzata
var _guard_ok := false     ## l'alzata vale per la parata perfetta
var _guard_on := false     ## il destro e' stato premuto per parare
var _guard_was := false
var _guard_rest := 0.0
var _broken := 0.0

## Lo scudo al braccio, "" se manca o se la sinistra serve ad altro.
func shield() -> String:
	var k: String = gear.on.handl.k if gear.on.has("handl") else ""
	return k if Bal.info(k if k != "" else "glove").has("block") and sack == null and gun() != "foam" and not two() else ""

## Con cosa si para: scudo, arma da mischia, o niente.
func guard_with() -> String:
	var k := shield()
	if k == "" and gun() != "" and Bal.WEAPONS[gun()].has("hip"): return ""      # con un'arma da tiro in pugno il destro mira; con lo scudo fa tutt'e due
	return k if k != "" else ("weapon" if Bal.MELEE.has(item()) and count(item()) > 0 else "")

func _can_guard() -> bool:
	return mode == M.WALK and not (hang() and (key("fwd") or key("back"))) and not sitting and not prone and _broken <= 0.0 and hammer.is_empty() and reloading <= 0.0 and hold.what == "" and not wheel_open() and guard_with() != ""

## Il tasto destro: clic breve = afferra o lascia, tenuto = guardia, o arma in pugno se si e' in parete.
var _rmb := -1.0           ## da quanto e' premuto, -1 se non lo e'
var _rmb_was := false
var _rmb_used := false     ## questa pressione ha gia' afferrato: tenerla non fa altro
var clicked := false       ## clic breve, vero per un solo passo
var held := false          ## tenuto oltre Bal.CLICK
var drawn := false         ## in parete: arma nella destra, ci si regge con la sinistra
var _draw_t := 0.0
var _draw_from := -1       ## cio' che si aveva in mano prima di estrarre

func _right(dt: float) -> void:
	var down := key("grab")
	var start := tapped("grab") or (down and not _rmb_was)
	_rmb_was = down
	clicked = false
	if start:
		_rmb = 0.0
		_rmb_used = false
		if mode == M.WALK and _air_t > 0.1 and not hang():      # in aria ogni istante conta: si afferra subito
			clicked = true
			_rmb_used = true
	elif _rmb >= 0.0:
		if down: _rmb += dt
		else:
			clicked = _rmb < Bal.CLICK and not _rmb_used and (game.input_ok() or not bot.is_empty())
			_rmb = -1.0
	held = down and _rmb >= Bal.CLICK and not _rmb_used

## In mano c'e' un'arma a due mani.
func two() -> bool:
	return item() in Bal.TWO and count(item()) > 0

## Una mano regge gia' qualcosa: la parete, la scala o la borsa.
func _one_free() -> bool:
	return mode in [M.CLIMB, M.LADDER] or sack != null

func _armed() -> bool:
	return gun() != "" or (Bal.MELEE.has(item()) and count(item()) > 0)

## Arma in parete: esce col destro tenuto o sparando, resta fuori da fermi, sparisce quando si riprende a salire.
func _draw(iv: Vector2, dt: float) -> void:
	_draw_t = maxf(0.0, _draw_t - dt)
	var on := mode == M.CLIMB and hammer.is_empty()
	if on and held and not drawn:
		if not _armed() or two():      # in parete serve un'arma da una mano
			_draw_from = hand
			_select(Bal.HAND_ITEMS.find(sidearm()))
		if _armed():
			drawn = true
			Sfx.at("rope", chest(), -16.0, 1.5)
	elif on and (_draw_t > 0.0 or reloading > 0.0 or _blow_t > 0.0) and _armed(): drawn = true
	elif drawn and (not on or (not held and iv.length() > 0.1)):
		drawn = false
		if _draw_from >= 0 and _armed(): _select(_draw_from)
		_draw_from = -1

## La destra e' occupata: in parete ci si regge con la sola sinistra.
func one_hand() -> bool:
	return mark_t > 0.0 or drawn or not hammer.is_empty() or _blow_t > 0.0

## Segno sulla parete (Y): la mano ci striscia sopra e lascia il simbolo della propria gente.
var mark_t := 0.0          ## quanto manca alla fine del gesto
var mark := {}             ## {pos, n}
var _mark_next := 0.0
func _marking(dt: float) -> void:
	if mark_t > 0.0:
		mark_t -= dt
		if cam.global_position.distance_to(mark.pos) > Bal.TAG_REACH + 0.5: mark_t = 0.0
	if not tapped("tag") or mark_t > 0.0: return
	var left := _mark_next - Net.elapsed()
	if left > 0.0 and left <= Bal.TAG_REST:
		game.hud.say("Ancora %d s" % ceili(left), "fist", true)
		return
	var hit := ray(cam.global_position, cam.global_position - cam.global_basis.z * Bal.TAG_REACH)
	if hit.is_empty() or absf(hit.normal.y) > 0.65:
		game.hud.say("Serve una parete vicina", "fist", true)
		return
	# la roccia e' a facce: il verso giusto e' quello medio di tutto lo spazio che il segno copre
	var n: Vector3 = hit.normal
	var b := Segni.frame(n)
	var mid: Vector3 = n
	for o: Vector3 in [b.x, -b.x, b.z, -b.z]:
		var q: Vector3 = hit.position + o * Bal.TAG_SIZE * 0.36
		var h := ray(q + n * 0.5, q - n * 0.5)
		if not h.is_empty() and h.normal.dot(n) > 0.2: mid += h.normal
	mid = mid.normalized()
	if absf(mid.y) > 0.75: mid = n
	mark = {"pos": hit.position, "n": mid}
	mark_t = Bal.TAG_TIME
	_mark_next = Net.elapsed() + Bal.TAG_REST
	Net.place("tag", {"pos": hit.position, "n": mid, "job": str(hero.d.get("job", "guerriero"))})

func _guard(dt: float) -> void:
	_broken = maxf(0.0, _broken - dt)
	_guard_rest = maxf(0.0, _guard_rest - dt)
	riposte = maxf(0.0, riposte - dt)
	guard_fx = maxf(0.0, guard_fx - dt * 2.5)
	var down := held
	if down and not _guard_was and mode == M.WALK and _no_grab <= 0.0:
		_guard_on = true
		_guard_ok = _guard_rest <= 0.0
		_guard_t = 0.0
		_guard_rest = Bal.PARRY_REST
	_guard_was = down
	if not down or mode != M.WALK: _guard_on = false
	var up := _guard_on and _can_guard() and _swing.is_empty() and _blow_t <= 0.1
	if up and not guarding: Sfx.at("rope", chest(), -16.0, 1.5)
	if guarding and not up: _guard_ok = false      # rialzata dopo un colpo: non e' piu' perfetta
	guarding = up
	if up: _guard_t += dt

## Quanto danno passa la guardia. Uguale a v se non c'era, o se il colpo arriva di lato o alle spalle.
func _parried(v: float, from: Vector3, guard: int) -> float:
	var by := guard_with()
	if not guarding or by == "" or (guard >= 2 and by == "weapon"): return v
	var to := from - chest()
	var look := -cam.global_basis.z
	if Vector2(to.x, to.z).length() > 0.3:      # conta il giro, non l'altezza: un ragno arriva da terra
		to.y = 0.0
		look.y = 0.0
	if look.normalized().dot(to.normalized()) < Bal.GUARD_ARC: return v
	var at := chest() + to.normalized() * 0.5
	var snd: String = {"weapon": "clank", "buckler": "break_wood", "shield": "clank"}[by]
	if _guard_ok and _guard_t <= Bal.PARRY:
		_guard_rest = 0.0      # chi para bene puo' ripetersi subito
		guard_fx = 1.0
		riposte = Bal.PARRY_STUN
		shake = maxf(shake, 0.3)
		_vm.jolt()
		Net.send_effect("parry", [at, to.normalized(), true, "clank", Net.me()])
		learn("melee", 6.0)
		if guard == 1:
			var f: Dictionary = game.enemies.aimed(cam.global_position, (from - cam.global_position).normalized(), 4.0)
			if not f.is_empty():
				if f.kind=="raider": Net.send_effect("esito_mischia",[f.id,"parata"])
				Net.parry(f.kind, f.id, chest())
		return 0.0
	var share: float = (Bal.GUARD_TWO if two() else Bal.GUARD_FIST if item() == "fist" else Bal.GUARD_WEAPON) if by == "weapon" else float(Bal.info(by).block)
	var held := minf(v, v * share + hero.v("block"))
	var cost: float = held * Bal.GUARD_COST[by] * (1.0 - hero.v("guard"))
	_vm.jolt()
	shake = maxf(shake, 0.35)
	Net.send_effect("parry", [at, to.normalized(), false, snd, Net.me()])
	if cost > stamina:      # guardia sfondata: ferma solo quanto il fiato permette
		held *= stamina / cost
		_broken = Bal.GUARD_BROKEN
		guarding = false
		game.hud.say("La guardia cede", "lungs", true)
	spend(cost)
	learn("melee", held * 0.3)
	if by == "weapon":
		var k := item()
		if Bal.info(k).has("uses") and bag.wear(k):
			game.hud.say("In pezzi", k, true)
			Sfx.play("snap", -2.0)
	else:
		gear.on.handl.d -= held
		if gear.on.handl.d <= 0.0:
			gear.on.erase("handl")
			geared()
			guarding = false
			game.hud.say("In pezzi", "shield", true)
			Sfx.play("break_wood" if by == "buckler" else "break_metal", -2.0, 0.8)
	return v - held

## Tirato da una ragnatela. In parete, su scala o appeso ci si regge: costa fiato, ma non si cade.
func reel(to: Vector3, dt: float) -> void:
	if hug_time>0.:return
	if mode != M.WALK or hang() or crouched and is_on_floor() and stamina > 5.0:
		spend(14.0 * dt)
		return
	var d := to - chest()
	var f := Vector3(d.x, 0, d.z)
	if f.length() < 0.6: return
	f = f.normalized()
	# mai trascinare nel vuoto: sarebbe una morte senza colpa
	var ahead := global_position + f * 1.1 + Vector3.UP * 0.8
	if gen.sdf(ahead) < 0.0 and gen.drop(ahead, 6.0).distance_to(ahead) > 4.0: return
	velocity = velocity.lerp(Vector3(f.x * Bal.WEB_PULL, velocity.y, f.z * Bal.WEB_PULL), 1.0 - exp(-dt * 14.0))

func look(rel: Vector2) -> void:
	if wheel_open():
		_point(rel)
		return
	var k: float = 0.0022 * game.sens * cam.fov / FOV      # mirando, la mano e' piu' fine quanto lo zoom
	yaw = wrapf(yaw - rel.x * k, -PI, PI)
	if prone: yaw = _neck(yaw)
	pitch = clampf(pitch - rel.y * k, -1.5, 1.5)

# ----------------------------------------------------------------- principale

func _physics_process(dt: float) -> void:
	if not alive:
		return
	rotation = Vector3.ZERO
	cam.rotation = Vector3(clampf(pitch + _rc.x, -1.55, 1.55), yaw + _rc.y, 0)
	if hug_time>0.:
		hug_time-=dt
		velocity=Vector3.ZERO
		if hug_time<=.00001:let_go(hugged_by)
		if not frozen:_vitals(dt)
		return
	if frozen or not (game.world.area_loaded(global_position) or game.in_passage(global_position)):
		velocity = Vector3.ZERO if frozen else velocity
		return
	_safe -= dt
	_no_grab -= dt
	_no_mantle -= dt
	_no_lip -= dt
	if mode != M.CLIMB: _lip = {}
	_right(dt)
	_air_t = 0.0 if is_on_floor() else _air_t + dt
	_slip -= dt
	var iv := Vector2(float(key("right")) - float(key("left")), float(key("fwd")) - float(key("back")))
	if not hammer.is_empty() and mode == M.WALK:
		iv = Vector2.ZERO
	if sitting:
		if iv.length() > 0.1 or tapped("jump"): sitting = false
		iv = Vector2.ZERO
	_draw(iv, dt)
	motion_mode = MOTION_MODE_FLOATING if mode == M.CLIMB else MOTION_MODE_GROUNDED
	match mode:
		M.WALK: _walk(iv, dt)
		M.CLIMB: _climb(iv, dt)
		M.LADDER: _on_ladder(iv, dt)
		M.MANTLE: _do_mantle(dt)
	_wrap()
	_vitals(dt)
	_stay_out()

var _good := Vector3.INF      ## ultimo posto col petto all'aria

## Il corpo non resta mai dentro la roccia: da dentro le facce non fermano piu' nulla e si precipiterebbe.
func _stay_out() -> void:
	var c := chest()
	if gen.bare(c) < -0.6 or not _inside(c):
		_good = c
		return
	if _good.distance_to(c) < 3.0: global_position += _good - c
	else: global_position += gen.normal(c, 1.0) * 0.4
	velocity = Vector3.ZERO
	if mode == M.MANTLE:      # bordo troppo stretto: si resta aggrappati dov'eravamo
		mode = M.CLIMB if _mantle.climb else M.WALK
		_no_mantle = 0.6

## Guardando verso l'aria, da dentro la prima faccia che si incontra e' vista da dietro.
func _inside(c: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(c, c + gen.normal(c, 0.4) * 3.0, 1)
	var sp := get_world_3d().direct_space_state
	var back := sp.intersect_ray(q)
	if back.is_empty() or gen.bare(c) > 0.8: return gen.bare(c) > 0.8
	q.hit_back_faces = false
	var front := sp.intersect_ray(q)
	return front.is_empty() or front.position.distance_to(c) > back.position.distance_to(c) + 0.01

func _process(dt: float) -> void:
	if not alive:
		return
	var h: float = hero.race().eye
	if crouched: h = 0.95
	if prone: h = 0.38
	if sitting: h = 1.12
	if mode == M.CLIMB: h = 1.5
	_eye = lerpf(_eye, h, 1.0 - exp(-dt * 12.0))
	shake = maxf(0.0, shake - dt * 1.8)
	hurt_fx = maxf(0.0, hurt_fx - dt * 0.8)
	var s := shake * shake
	if mode == M.CLIMB and stamina < 18.0:
		s = maxf(s, 0.10 * (1.0 - stamina / 18.0))
	# testa: su e giu' a ogni passo, di lato ogni due, e un cedimento delle gambe quando si atterra
	_gait = lerpf(_gait, clampf(moving / Bal.WALK, 0.0, 1.5) if mode == M.WALK and is_on_floor() else 0.0, 1.0 - exp(-dt * 8.0))
	_dip_v += (-_dip * 160.0 - _dip_v * 20.0) * dt
	_dip = clampf(_dip + _dip_v * dt, -0.25, 0.1)
	var grip := absf(sin(_climb_step * PI)) if mode == M.CLIMB else 0.0
	var bob := (-absf(cos(_step * PI)) * 0.045 * _gait + grip * 0.05) * Bal.HEAD_BOB + _dip
	var sway := (sin(_step * PI) * 0.022 * _gait) * Bal.HEAD_BOB
	if hang():
		bob += sin(line_motion.distance*TAU/.74)*.018*clampf(-line_motion.rate,0.,1.)*Bal.HEAD_BOB
	cam.position = Vector3(randf_range(-1, 1) * s * 0.06, _eye + bob + randf_range(-1, 1) * s * 0.06, 0) + Basis(Vector3.UP, yaw) * Vector3(sway, 0, 0)
	_lag = _lag.limit_length(0.9) * exp(-dt * 13.0)
	cam.position += _lag
	if mode == M.CLIMB:
		cam.position += wall_n * (0.12 + 0.16 * lean()) + Vector3.DOWN * 0.05 * lean()
	zoom = move_toward(zoom, float(aiming), dt * 6.0)
	cam.fov = FOV - Bal.AIM_ZOOM * smoothstep(0.0, 1.0, zoom)
	_rc = _rc.lerp(_rc_to, 1.0 - exp(-dt * 38.0))
	_rc_to = _rc_to.lerp(Vector2.ZERO, 1.0 - exp(-dt * 8.0))
	cam.rotation = Vector3(clampf(pitch + _rc.x, -1.55, 1.55), yaw + _rc.y, (sin(_climb_step * PI) * 0.022 + 0.05 * lean() * sin(float(_lip.get("t", 0.0)) * 7.0) if mode == M.CLIMB else -sin(_step * PI) * 0.005 * _gait) * Bal.HEAD_BOB)
	# torcia al petto: segue lo sguardo con un attimo di ritardo
	if torch_on:
		torch_fuel -= dt
		if torch_fuel <= 0.0:
			if count("battery") > 0:
				_new_battery()
			else:
				torch_fuel = 0.0
				torch_on = false
				Sfx.play("empty", -4.0, 0.7)
				game.hud.say("Scarica: segui i funghi", "battery", true)
	_beam = _beam.slerp(cam.global_basis.orthonormalized(), 1.0 - exp(-dt * 11.0)).orthonormalized()
	var at := cam.global_position + Vector3.DOWN * clampf(_eye - 0.33, 0.0, 0.42) + _beam.x * 0.09      # da sdraiati il petto e' a terra
	if mode == M.CLIMB: at += wall_n * 0.45
	_torch.global_transform = Transform3D(_beam, at)
	_torch.light_energy = Bal.TORCH_ENERGY * flicker(Time.get_ticks_msec() * 0.001, 0.0, torch_fuel / torch_max) if torch_on else 0.0
	_torch.visible = torch_on
	_bounce.light_energy=_torch.light_energy*.235
	for q in slings():      # si riforma solo dove c'e' ancora melma
		if Sling.kind(gear.on[q].d) == "slime": gear.on[q].d = Sling.code("slime", Sling.units(gear.on[q].d) + Bal.SLIME_REGEN * (1.0 + hero.v("slime_regen")) * dt)
	_tgt -= dt
	if _tgt <= 0.0 or not bot.is_empty():
		_tgt = 0.08
		target = game.find_target(cam.global_position, -cam.global_basis.z, self)
	elif target.has("id") and target.type in ["piton", "rope", "ladder", "drop", "bag", "body"] and not Net.objs.has(target.id):
		target = {}
	if not frozen and hug_time<=0.:
		_actions(dt)

func _vitals(dt: float) -> void:
	_arcane(dt)
	fatigue = minf(Bal.FATIGUE_MAX, fatigue + Bal.FATIGUE_PER_MIN * dt / 60.0)
	_regen_delay -= dt
	var hanging := hang()
	if _regen_delay <= 0.0 and mode == M.WALK:
		if is_on_floor():
			stamina += Bal.STAMINA_REGEN * dt * (1.25 if moving < 0.2 else 0.8) * (1.0 - 0.4 * short(thirst)) * (1.0 - 0.35 * cold()) * (1.0 - 0.2 * hot())
		elif hanging:
			stamina += Bal.STAMINA_REGEN_HANG * dt
	if sitting:
		var r := minf(Bal.REST_RATE * (1.0 + hero.v("rest")) * dt, minf(fatigue, rest_left()))
		if hero.v("rest_hp") > 0.0: hp = minf(max_hp(), hp + hero.v("rest_hp") * dt)
		fatigue -= r
		_rested[_rest_id] = _rested.get(_rest_id, 0.0) + r
		fear = maxf(0.0, fear - 4.0 * dt)
		if game.fire_far(chest()) < Bal.FIRE_R and rest_left() > 0.0: hp = maxf(hp, minf(max_hp(), hp + 0.5 * (1.0 + hero.v("rest")) * dt))
	if fed > 0.0:
		fed -= dt
		if fed <= 0.0: digest({}, "", 0.0)
	_needs(dt)
	if hero.v("regen") > 0.0 and venom + bleed <= 0.0 and hp < max_hp() * 0.5: hp += hero.v("regen") * dt
	if hero.v("regrow") > 0.0 and venom + bleed <= 0.0 and hunger > 0.0 and hp < max_hp(): hp = minf(max_hp(), hp + hero.v("regrow") * dt)
	stamina = clampf(stamina, 0.0, max_stamina())
	if venom > 0.0:
		var v := minf(venom, Bal.VENOM_RATE * dt)
		venom -= v
		if hp > v: hp -= v      # non passa da damage: niente scossoni, la vita cala e basta
		else: damage(v + 1.0, "ucciso dal veleno")
	if bleed > 0.0:
		var v := minf(bleed, Bal.BLEED_RATE * dt)
		bleed -= v
		if hp > v: hp -= v
		else: damage(v + 1.0, "dissanguato")
	if global_position.y < -gen.depth - Bal.REFUGE_RISE - 70.0:
		damage(999, "caduto nel nulla")

## Quanto manca un bisogno: 0 a posto, 1 a secco.
static func short(v: float) -> float: return clampf((Bal.NEED_LOW - v) / Bal.NEED_LOW, 0.0, 1.0)
func cold() -> float: return clampf((-temp - Bal.TEMP_LOW) / 40.0, 0.0, 1.0)
func hot() -> float: return clampf((temp - Bal.TEMP_LOW) / 40.0, 0.0, 1.0)

## Fame, sete, freddo e caldo (concept, 0.28). La costituzione rallenta tutto, i vestiti riparano, i fuochi scaldano.
var _warned := {}
func _needs(dt: float) -> void:
	var slow := (1.0 - hero.v("need")) * dt / 60.0
	hunger = maxf(0.0, hunger - Bal.HUNGER * slow)
	thirst = maxf(0.0, thirst - Bal.THIRST * slow * (1.35 if mode == M.CLIMB else 1.0) * (1.0 + 1.2 * hot()))
	var far := game.fire_far(chest())
	if water.x > 0.3: wet = 1.0
	else: wet = maxf(0.0, wet - dt / Bal.DRY_TIME * (6.0 if far < Bal.FIRE_R else 1.0))
	var to := game.climate(chest()) - Bal.WET_COLD * wet
	to *= 1.0 - hero.v("cold" if to < 0.0 else "heat")
	var by_fire := far < Bal.FIRE_R
	if by_fire: to = maxf(to, 0.0)      # accanto al fuoco non si ha freddo; il caldo delle viscere resta quello
	temp = move_toward(temp, to, (Bal.FIRE_WARM if by_fire and to > temp and temp < 0.0 else Bal.TEMP_RATE) * dt)
	if (hunger <= 0.0 or thirst <= 0.0 or absf(temp) >= 85.0) and hp > Bal.NEED_FLOOR: hp = maxf(Bal.NEED_FLOOR, hp - Bal.NEED_HURT * dt)
	for w: Array in [["fame", hunger < Bal.NEED_LOW, "Mangia: la stamina cala", "hungry"], ["sete", thirst < Bal.NEED_LOW, "Bevi: riprendi fiato più piano", "thirsty"],
			["freddo", temp < -Bal.TEMP_LOW, "Fuoco, pasto caldo o vestiti", "cold"], ["caldo", temp > Bal.TEMP_LOW, "Bevi o bagnati", "hot"]]:
		if w[1] and not _warned.get(w[0], false): game.hud.say(w[2], w[3])
		_warned[w[0]] = w[1]

## Il pasto in corso: effetti, quale, per quanto.
func digest(fx: Dictionary, k: String, t: float) -> void:
	meal_fx = fx; meal = k; fed = t
	hero.eat(fx)
	hp = minf(hp, max_hp())
	stamina = minf(stamina, max_stamina())

## Sorsi in tutte le borracce.
func sips() -> int:
	var n := 0
	for b in [bag, sack]:
		if b:
			for s in b.st:
				if s.k == "flask": n += maxi(0, int(s.d))
	return n

func sip(n: int) -> void:
	for b in [bag, sack]:
		if b:
			for s in b.st:
				while n > 0 and s.k == "flask" and s.d >= 1:
					s.d -= 1; n -= 1

func fill_flask() -> void:
	for b in [bag, sack]:
		if b:
			for s in b.st:
				if s.k == "flask": s.d = float(Bal.THINGS.flask.uses)

## Mangia o beve una cosa gia' in mano.
func consume(k: String) -> void:
	var F: Dictionary = Bal.FOOD[k]
	var what := -1.0
	if k == "flask":
		if sips() <= 0: return
		sip(1)
	elif k == "dish":
		var s := bag.first(k)
		if s.is_empty(): return
		what = s.d
		F = Cook.food(what)
		_one(bag, s)
	else: bag.remove(k)
	var more := (1.0 + hero.v("food")) * hero.skill("food")
	hunger = minf(100.0, hunger + F.get("food", 0.0) * more)
	thirst = minf(100.0, thirst + F.get("drink", 0.0))
	if temp < 0.0: temp = minf(0.0, temp + F.get("warm", 0.0))
	fatigue = maxf(0.0, fatigue - F.get("rest", 0.0) * more)
	if F.has("venom") and hero.v("raw") <= 0.0: poison(F.venom)
	if F.has("time"):
		var fx := {}
		for e in F.fx: fx[e] = F.fx[e] * more
		meal_d = what
		digest(fx, k, (F.time + hero.v("food_time")) * (1.0 + hero.v("buff")))
		heal(F.get("hp", 0.0) + hero.v("food_hp"))
		learn("cucina", 5.0)
		add_item("bowl", 1)
	if count(k) <= 0: _back = Bal.HAND_ITEMS.find(melee())      # finito: torna la lama
	Sfx.play("pickup" if k != "flask" else "splat", -8.0 if k != "flask" else -14.0, 0.7 if k != "flask" else 1.6)

func drink_here() -> void:
	if have("flask") > 0: fill_flask()
	elif randf() < Bal.DIRTY: poison(10.0)
	thirst = 100.0
	Sfx.play("splat", -12.0, 1.5)
	game.hud.say("Borraccia piena" if have("flask") > 0 else "Bevuto", "water")

func can_cook() -> bool:
	return game.fire_far(chest()) < Bal.COOK_R

## Vero quando il peso e' tutto sul legame.
func rest_left() -> float:
	return Bal.REST_TOTAL - _rested.get(_rest_id, 0.0)

func hang() -> bool:
	return not tie.is_empty() and _taut and mode == M.WALK and not is_on_floor()

# -------------------------------------------------------------------- cammino

## La prima volta che si incontra un buco o una nicchia si spiega che cosa sono.
var _told := {}
var _look_t := 0.0
func _notice(dt: float) -> void:
	_look_t -= dt
	if _look_t > 0.0 or _told.size() > 2: return
	_look_t = 0.5
	var k := CaveGen.cell(chest())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				for m in gen.marks.get(k + Vector3i(x, y, z), []):
					if _told.has(m[1]) or m[0].distance_to(chest()) > (16.0 if m[1] == 2 else 7.0): continue
					if not game.enemies.raiders.sees(chest(), m[0]): continue
					_told[m[1]] = true
					game.hud.say("Funghi pallidi: uno strapiombo. Con picchetto e corda si scende in fretta." if m[1] == 1 else "Il pavimento manca: passa di lato, in parete. Un picchetto a metà fa riprendere fiato." if m[1] == 3 else "Funghi ambrati, in alto: una nicchia da scalare. Forse c'e' qualcosa di buono.")
					return

var _jumped := false            ## in aria per un salto, non per una caduta
var _jump_buf := 0.0
func _walk(iv: Vector2, dt: float) -> void:
	_release_time = maxf(0.,_release_time-dt)
	var b := _walk_basis(iv.x)
	var wish := b * Vector3(iv.x, 0, -iv.y)
	if wish.length() > 1.0:
		wish = wish.normalized()
	# in corda, su un appoggio a mezza parete: S porta verso il vuoto e si continua a scendere
	if iv.y < 0 and is_on_floor() and tie.get("kind", "") == "rope":
		var o := gen.normal(chest(), 0.8)
		o.y = 0.0
		if o.length() > 0.2 and chest().y - gen.drop(chest() + o.normalized() * 1.1, 6.0).y > 3.2: wish = o.normalized()
	water = gen.water_at(global_position)
	# dove l'acqua arriva sopra la testa ci si stacca dal fondo e si torna a galla
	var ground := is_on_floor() and water.x < Bal.SWIM_DEPTH + 0.15
	var flow := Vector3(water.y, 0, water.w)
	var swim := water.x > Bal.SWIM_DEPTH
	if water.x>0.05: _ab_wet=3
	if not ground: _ab_prev_speed=0.
	if not swim: _ab_swim=0.
	if flow != Vector3.ZERO and not _told_river:
		_told_river = true
		game.hud.say("La corrente ti trascina: controcorrente si passa solo di corsa.")
	_notice(dt)
	if tapped("prone") and ground and not swim: _lie = not _lie
	var getup := prone and tapped("jump")      # Spazio da sdraiati: ci si rialza, non si salta
	if swim or hang() or _air_t > 0.7 or key("crouch") or getup: _lie = false
	_crouch(key("crouch") and ground and not swim, dt)
	if ground:
		_coyote = 0.12
		var sp := Bal.WALK
		if prone: sp = _crawl(wish)
		elif crouched:
			sp = Bal.CROUCH
		elif guarding: sp *= Bal.GUARD_SPEED
		elif aiming: sp *= Bal.AIM_SPEED
		elif pull > 0.0: sp *= Bal.PULL_SPEED
		elif key("sprint") and iv.y > 0 and stamina > 1.0:
			sp = Bal.SPRINT
			spend(Bal.SPRINT_COST * (1.0 + load_f()) * dt)
		sp *= load_walk() * (1.0 - 0.08 * cold()) * (1.0 + hero.v("speed") + (hero.v("food_speed") if fed > 0.0 else 0.0)) * (Bal.HEX_SLOW if curse > 0.0 else 1.0)
		if flow == Vector3.ZERO:
			sp *= lerpf(1.0, 0.45, clampf(water.x / Bal.SWIM_DEPTH, 0.0, 1.0))
		# in pendenza la velocita' e' lungo il terreno, non in pianta: in discesa non si accelera, in salita si fatica
		var fn := get_floor_normal()
		var rise := -(fn.x * wish.x + fn.z * wish.z) / maxf(fn.y, 0.5)
		sp *= (1.0 - 0.2 * clampf(rise, 0.0, 1.0)) / sqrt(1.0 + rise * rise)
		if is_on_wall() and flow == Vector3.ZERO:
			var wn := get_wall_normal()
			wn = Vector3(wn.x, 0, wn.z).normalized()
			sp *= 1.0 - Bal.WALL_DRAG * clampf(-wish.dot(wn), 0.0, 1.0)
		var h := Vector3(velocity.x, 0, velocity.z).lerp(wish * sp + flow, 1.0 - exp(-dt * 11.0))
		velocity.x = h.x; velocity.z = h.z
		moving = h.length()
		_step += moving * dt * 0.55
		if fmod(_step, 1.0) < moving * dt * 0.55 and moving > 0.6:
			var surface:=Sfx.ab_step(water.x,_ab_green(),prone,_ab_wet>0)
			Sfx.at(surface,global_position,-24.0 if prone else (-21.0 if crouched else -15.0),randf_range(.94,1.06),32.0)
			if _ab_wet>0 and water.x<=0.05: _ab_wet-=1
		if not prone and water.x<=.05 and _ab_prev_speed>3.0 and moving<1.6:
			_ab_scrape(not _ab_green())
		if moving>3.0 or moving<1.6: _ab_prev_speed=moving
	elif swim and not hang():
		# a galla: lento, ma senza affondare
		_coyote = 0.0
		moving = 0.0
		_ab_swim+=dt*wish.length()
		if _ab_swim>.64:
			_ab_swim=0.
			Sfx.at("nuoto",chest(),-10.,randf_range(.91,1.03),32.)
		var h := Vector3(velocity.x, 0, velocity.z).lerp(wish * Bal.WALK * 0.55, 1.0 - exp(-dt * 4.0))
		velocity.x = h.x; velocity.z = h.z
		velocity.y = lerpf(velocity.y, clampf((water.x - Bal.SWIM_DEPTH) * 3.0, -1.0, 2.0), 1.0 - exp(-dt * 7.0))
	else:
		_coyote -= dt
		moving = 0.0
		if hang():
			_rope_move(iv, wish, dt)
		else:
			# in aria si corregge la traiettoria, non si prende altra velocita' (prima cresceva senza limite)
			var h := Vector3(velocity.x, 0, velocity.z)
			var top := maxf(h.length(), Bal.WALK * 0.7)
			h = (h + wish * Bal.AIR_PUSH * dt * (1.-.78*smoothstep(0.,.34,_release_time))).limit_length(top) + flow * 2.0 * dt
			velocity.x = h.x; velocity.z = h.z
			var k := 1.0
			if _jumped:
				if velocity.y > 0.0: k = Bal.JUMP_CUT if (bot.is_empty() or bot.has("jump")) and not key("jump") else 1.0
				elif velocity.y > -5.0: k = Bal.JUMP_FALL
			if feather > 0.0 and velocity.y < 0.0: k *= Bal.FEATHER_FALL
			velocity.y = maxf(velocity.y - Bal.GRAVITY * k * dt, -45.0)
	if ground and velocity.y <= 0.1: _jumped = false
	var press := tapped("jump")
	_jump_buf = Bal.JUMP_BUFFER if press else _jump_buf - dt
	if (press and hang()) or (_jump_buf > 0.0 and _coyote > 0.0):
		_jump_buf = 0.0
		if hang():
			if is_on_wall() or _near_wall():
				velocity += shove(gen.normal(chest(), 0.8)) * 4.2 + Vector3.UP * 0.8
				Sfx.at("grab", chest(), -6.0)
		elif prone or getup: pass
		elif stamina > 4.0:
			velocity.y = Bal.JUMP * lerpf(1.0, 0.7, clampf(load_f(), 0, 1))
			if ground:
				var gn := get_floor_normal()
				var sink := (gn.x * velocity.x + gn.z * velocity.z) / maxf(gn.y, 0.5)      # quanto scende il terreno al secondo
				velocity.y -= clampf(sink * Bal.JUMP_DOWNHILL, 0.0, velocity.y * 0.5)
			_jumped = true
			spend(5.0)
			_coyote = 0.0
	if clicked and _no_grab <= 0.0 and hammer.is_empty() and not prone:
		_try_grab()
		if mode == M.CLIMB:
			return
	if _air_t > 0.12 and not prone and iv.y > 0 and velocity.y < 2.5 and velocity.y > -6.0 and stamina > 5.0:
		if _try_mantle():
			return
	_lift -= dt
	if ground: _climb_from_floor(iv)
	_apply_tie(dt)
	var before := velocity
	_air_speed = -velocity.y
	var was := global_position
	move_and_slide()
	_unwedge(was, wish, dt)
	_finish_line()
	_stair_t -= dt
	# Anche la corrente può trascinare oltre un piccolo gradino sommerso.
	var step_dir := wish
	if wish.length() <= 0.1 and flow.length() > 2.0 and water.x > 0.18:
		step_dir = flow.normalized()
	if ground and before.y <= 0.1 and step_dir.length() > 0.1 and tie.is_empty() and water.x < Bal.SWIM_DEPTH:
		var d := step_dir.normalized()
		if not _step_up(d, was, Vector2(before.x, before.z).length(), dt) and is_on_wall():      # di sbieco: si prova dritti contro ogni bordo toccato
			for i in get_slide_collision_count():
				var wn := get_slide_collision(i).get_normal()
				if wn.y > 0.75: continue
				wn = -Vector3(wn.x, 0, wn.z).normalized()
				if wn.dot(d) > 0.25 and _step_up(wn, was, Vector2(before.x, before.z).length(), dt): break
	if is_on_floor() and not ground:
		var imp := -before.y
		_dip_v = -clampf(imp, 0.0, 12.0) * 0.28
		if imp > 3.0:
			Sfx.at(Sfx.ab_land(imp,gen.water_at(global_position).x),global_position,clampf(-14.0+imp,-11.,-2.),randf_range(.95,1.04))
		if imp > Bal.FALL_SAFE_SPEED:
			damage((imp - Bal.FALL_SAFE_SPEED) * Bal.FALL_DAMAGE * (1.0 - hero.v("fall")), "caduta")
	elif get_slide_collision_count() > 0 and not ground:
		var lost := (before - velocity).length()
		if lost > Bal.FALL_SAFE_SPEED + 1.0:
			Sfx.at("caduta_terra",chest(),-4.0)
			damage((lost - Bal.FALL_SAFE_SPEED - 1.0) * Bal.FALL_DAMAGE * 0.8 * (1.0 - hero.v("fall")), "schiantato contro la parete")
	# strisciare su una parete ripida frena, invece di partire come sul ghiaccio
	if is_on_wall_only() and not hang() and get_wall_normal().y > 0.3: velocity *= exp(-dt * Bal.SCREE_DRAG)

## Spinta con Spazio dalla roccia di normale n: all'indietro, lungo la linea dello sguardo. Di sbieco si parte di sbieco.
func shove(n: Vector3) -> Vector3:
	var d := Basis.from_euler(Vector3(pitch, yaw, 0)).z
	if d.dot(n) <= 0.0: return n      # si guarda altrove: dritti via dalla parete
	if absf(n.y) < 0.6 and absf(d.y) > 0.5: d = Basis(Vector3.UP, yaw).z * sqrt(0.75) + Vector3.UP * 0.5 * signf(d.y)      # guardando i piedi non si vola in alto
	var off := d.dot(n)
	return (d + n * (0.25 - off)).normalized() if off < 0.25 else d      # sempre un po' in fuori, mai a strisciare

func _near_wall() -> bool:
	return gen.sdf(chest()) > -0.9

## Sdraiati si guarda attorno solo fin dove arriva il collo.
func _neck(y: float) -> float:
	return wrapf(lie_yaw + clampf(wrapf(y - lie_yaw, -PI, PI), -Bal.NECK, Bal.NECK), -PI, PI)

## Le gambe stese dietro al petto, rivolto a y, stanno nel vuoto?
func _legs_fit(y: float) -> bool:
	var back := Basis(Vector3.UP, y).z
	for d: float in [0.5, 0.9, 1.3]:
		var q := global_position + back * d + Vector3.UP * 0.28
		var free := false      # il terreno dietro puo' salire o scendere
		for h: float in [0.0, 0.22, -0.2, 0.45, -0.45]:
			if gen.sdf(q + Vector3.UP * h) < -0.10: free = true; break
		if not free: return false
	return true

## Incuneati in una fessura della roccia, senza appoggio e senza potersi muovere: si torna sull'ultimo terreno buono.
func _unwedge(was: Vector3, wish: Vector3, dt: float) -> void:
	if is_on_floor():
		_wedge = 0.0
		if _firm.is_empty() or _firm[-1].distance_to(global_position) > 0.6:
			_firm.append(global_position)
			if _firm.size() > 3: _firm.pop_front()
		return
	if hang() or not tie.is_empty() or was.distance_to(global_position) > 0.004 or get_slide_collision_count() < 1:
		_wedge = 0.0
		return
	_wedge += dt
	if _wedge < 0.7 or wish.length() < 0.1: return
	_wedge = 0.0
	velocity = Vector3.ZERO
	while not _firm.is_empty():
		var f: Vector3 = _firm.pop_back()
		if f.distance_to(global_position) > 4.0: break
		if f.distance_to(global_position) > 0.5:
			global_position = f + Vector3.UP * 0.05
			return

## Il corpo e' lungo: si gira verso dove si guarda solo se le gambe ci passano. Nelle strettoie resta com'e' e si esce all'indietro.
func _lie_turn(dt: float) -> void:
	if not _legs_fit(lie_yaw):      # strisciando le gambe seguono la curva: il verso piu' vicino in cui stanno
		for i in range(1, 13):
			var l := _legs_fit(lie_yaw + i * 0.06)
			var r := _legs_fit(lie_yaw - i * 0.06)
			if l or r:
				lie_yaw = wrapf(lie_yaw + (0.06 if l else -0.06) * minf(i, dt * 60.0), -PI, PI)
				break
	else:
		var to := lie_yaw + clampf(wrapf(yaw - lie_yaw, -PI, PI), -dt * 2.4, dt * 2.4)
		if _legs_fit(to): lie_yaw = wrapf(to, -PI, PI)
	yaw = _neck(yaw)

## Strisciando: piano; dove scorre l'acqua in discesa si scivola.
func _crawl(wish: Vector3) -> float:
	var flow: Vector3 = gen.slide_at(global_position)
	if flow == Vector3.ZERO: return Bal.CRAWL * (Bal.CRAWL_BACK if wish.dot(Basis(Vector3.UP, lie_yaw).z) > 0.3 else 1.0)
	var d := flow.normalized().dot(wish)
	return lerpf(Bal.CRAWL, Bal.CRAWL_WATER if d > 0.0 else Bal.CRAWL_UP, absf(d))

func _crouch(want: bool, dt: float) -> void:
	# sdraiarsi si puo' sempre; per rialzarsi serve posto, prima accucciati e poi in piedi
	if _lie and not prone:
		prone = true
		lie_yaw = yaw
		for i in 32:      # ci si stende dove c'e' posto per le gambe
			var y := yaw + (i + 1) / 2 * 0.2 * (1.0 if i % 2 else -1.0)
			if _legs_fit(y): lie_yaw = wrapf(y, -PI, PI); break
	elif prone and not _lie and not test_move(global_transform, Vector3.UP * (1.0 - cap.height)) and gen.sdf(global_position + Vector3.UP * 0.9) < -0.08: prone = false
	if prone:
		_lie_turn(dt)
		crouched = true
		cap.radius = move_toward(cap.radius, 0.27, dt * 0.4)
		var low := move_toward(cap.height, Bal.PRONE_H, dt * 3.2)
		if not is_equal_approx(low, cap.height):
			cap.height = low
			col.position.y = low * 0.5
		return
	cap.radius = move_toward(cap.radius, 0.34, dt * 0.4)
	if crouched and not want:
		if test_move(global_transform, Vector3.UP * 0.7) or gen.sdf(global_position + Vector3.UP * 1.6) > -0.15:
			want = true
	crouched = want
	var h := move_toward(cap.height, 1.0 if want else 1.75, dt * 5.0)
	if not is_equal_approx(h, cap.height):
		cap.height = h
		col.position.y = h * 0.5

# ---------------------------------------------------------------- arrampicata

func _try_grab() -> void:
	if Vector2(water.y, water.w) != Vector2.ZERO:
		game.hud.say("La corrente ti strappa via", "water")
		return
	var c := chest()
	var f := -cam.global_basis.z
	var hit := ray(c, c + Vector3(f.x, 0, f.z).normalized() * Bal.GRAB_REACH)
	if hit.is_empty():
		hit = ray(c, c + f * (Bal.GRAB_REACH + 0.1))
	if hit.is_empty():
		hit = ray(c, c - gen.normal(c, 0.8) * (Bal.GRAB_REACH + 0.1))
	if hit.is_empty() or hit.normal.y > 0.72:
		return
	var v := velocity.length()
	if stamina < 3.0:
		game.hud.say("Senza fiato", "lungs", true)
		return
	# in caduta la presa riesce sempre, ma si striscia lungo la roccia rallentando in modo costante
	_brake = v if v > Bal.GRAB_SOFT else 0.0
	if _brake > 0.0:
		var cost := max_stamina() * 0.5 * clampf(v / Bal.GRAB_FULL_SPEED, 0.0, 1.0)
		_brake_cost = cost * Bal.GRAB_BRAKE / v
		shake = clampf(v * 0.05, 0.2, 0.7)
		Sfx.at("rocks", c, -6.0)
	_lie = false; prone = false; cap.radius = 0.34
	_crouch(false, 1.0)
	wall_n = hit.normal
	_exit_key = 0.
	_right_wall = Basis(Vector3.UP,yaw).x
	wall_axis(wall_n)
	velocity = Vector3.ZERO
	mode = M.CLIMB
	_grip_pos = global_position
	_grip_t = 0.0
	Sfx.at("grab", c, -4.0, randf_range(0.9, 1.1))

## Con la piccozza in mano si scala senza stamina.
func picking() -> bool:
	return Bal.HAND_ITEMS[hand] == "pick" and count("pick") > 0

## Si consuma con i metri di parete percorsi, in ogni direzione; stare fermi non costa.
func _pick_wear() -> void:
	var m := global_position.distance_to(_pick_at)
	if m < 1.0: _pick_m += m      # oltre, e' un aggancio nuovo e non strada fatta
	while _pick_m >= 1.0:
		_pick_m -= 1.0
		var left := (bag if bag.uses("pick") > 0 else sack).uses("pick")
		if left == 11: game.hud.say("Ancora 10 m", "pick")
		if (bag if bag.uses("pick") > 0 else sack).wear("pick"):
			_pick_m = 0.0
			game.hud.say("In pezzi", "pick", true)
			Sfx.play("snap", -2.0)
			return

func _climb(iv: Vector2, dt: float) -> void:
	var c := chest()
	_pick_t -= dt
	if _pick_t > 0.0: iv.y = 1.0
	var pick := picking()
	if pick: _pick_wear()
	_pick_at = global_position
	if not _lip.is_empty():
		_do_lip(dt)
		return
	var nt := gen.normal(c - wall_n * 0.25, 0.6)
	var far := Bal.GRIP_REACH * (1.4 if _brake > 0.0 else 1.0)
	var hit := ray(c, c - nt * far)
	if hit.is_empty():
		hit = ray(c, c - wall_n * far)
	in_hole = false
	var flat := _across(c, hit)
	if not flat.is_empty():      # finestra: vale la parete attorno, come se la buca non ci fosse
		hit = flat
		nt = flat.normal
		in_hole = true
	elif nt.y > 0.5:      # col petto appena sopra un gradino la roccia piu' vicina sta sotto: conta la parete che prosegue
		var ahead := Vector3(wall_n.x, 0, wall_n.z)
		if ahead.length() > 0.3:
			var w := ray(c, c - ahead.normalized() * 1.15)
			if not w.is_empty() and w.normal.y < 0.4:
				hit = w
				nt = w.normal
	if hit.is_empty():
		# girando uno spigolo vivo la roccia puo' stare appena sopra o sotto
		for y: float in [-0.7, 0.7]:
			hit = ray(c, c + (Vector3.UP * y - wall_n).normalized() * Bal.GRIP_REACH)
			if not hit.is_empty(): break
	if hit.is_empty():
		if iv.y > 0 and _try_mantle():
			return
		_loose += dt
		if _loose < Bal.GRIP_GRACE:
			velocity = -wall_n * 3.0 + Vector3.DOWN * _brake
			move_and_slide()
			return
		_let_go()
		return
	_loose = 0.0
	wall_n = wall_n.lerp(nt, 1.0 - exp(-dt * 9.0))
	wall_n = wall_n.normalized() if wall_n.length() > 0.1 else nt
	if wall_n.y > 0.70:
		mode = M.WALK
		return
	var right := wall_axis(wall_n)
	var up := wall_n.cross(right).normalized()
	rock = gen.rock_kind(hit.position)
	var mv := up * iv.y + right * iv.x
	if mv.length() > 1.0:
		mv = mv.normalized()
	if not hammer.is_empty():
		mv = Vector3.ZERO
	var over := clampf(-wall_n.y / 0.8, 0.0, 1.0)
	var slab := clampf(wall_n.y / 0.7, 0.0, 1.0)
	var k: float = Bal.ROCK_COST[rock] * lerpf(1.0, Bal.CLIMB_OVERHANG_MULT, over) * lerpf(1.0, 0.5, slab)
	k *= (1.0 + load_f() * Bal.CLIMB_WEIGHT_MULT) * (1.0 - hero.v("climb_cost"))
	if sack: k *= Bal.SACK_CLIMB
	moving = mv.length()
	# col cordino teso si riposa anche in parete
	var rest := not tie.is_empty() and _taut and moving < 0.1
	if rest:
		stamina += Bal.STAMINA_REGEN_HANG * 0.6 * dt
	elif _brake <= 0.0 and not pick:      # la frenata ha gia' il suo costo, con la piccozza non si fatica
		spend(lerpf(Bal.CLIMB_COST_HANG, Bal.CLIMB_COST_MOVE * (Bal.CLIMB_COST_DOWN if iv.y < 0 else 1.0), moving) * k * dt)
	var sp := (Bal.CLIMB_DOWN_SPEED if iv.y < 0 else Bal.CLIMB_SPEED) * load_climb() * (1.0 - 0.12 * cold()) * (1.0 + hero.v("climb_speed") + (hero.v("food_speed") if fed > 0.0 else 0.0))
	# mano dopo mano: tirata, presa, tirata. In media la velocita' e' la stessa
	sp *= 1.0 - Bal.CLIMB_PULSE + Bal.CLIMB_PULSE * absf(sin(_climb_step * PI)) * PI * 0.5
	if _pick_t > 0.0: sp = 4.2
	velocity = mv * sp
	if _brake > 0.0:
		velocity = -up * _brake + right * iv.x * 1.5
		_brake = maxf(0.0, _brake - Bal.GRAB_BRAKE * dt)
		spend(_brake_cost * dt)
		shake = maxf(shake, 0.12)
		var low := ray(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * (0.2 + _brake * dt * 2.0))
		if not low.is_empty() and low.normal.y > 0.68:
			# il pavimento arriva prima: si atterra con la velocita' che resta
			mode = M.WALK
			velocity = Vector3.DOWN * _brake
			_brake = 0.0
			return
	# appigli friabili e ghiaccio
	if rock == 2:
		if global_position.distance_to(_grip_pos) > 0.75:
			_grip_pos = global_position; _grip_t = 0.0
		_grip_t += dt
		if _grip_t > Bal.CRUMBLE_TIME and not rest:
			_grip_t = 0.0
			_slip = 0.32
			if not pick: spend(9.0)
			shake = 0.7
			Sfx.at("rocks", c, 0.0)
			game.hud.say("L'appiglio cede", "alert")
	else:
		_grip_t = 0.0
		if rock == 3 and moving < 0.1 and not rest:
			velocity -= up * 0.22
	if _slip > 0.0:
		_ab_scrape(true)
		velocity = -up * 4.0
	var d := c.distance_to(hit.position)
	# incastrato sotto uno spigolo: il corpo si scosta dalla roccia e gli gira attorno
	var free := _snag > 0.25
	velocity += -wall_n * clampf((d - (0.85 if free else 0.52)) * 8.0, -3.0, 4.0 + _brake * 0.4)
	if free:
		# La manovra di disincastro non deve contrastare un comando laterale.
		var probe := _snag_n*1.6
		if iv.x!=0.:
			probe = probe.slide(right)+right*iv.x*.55
		else:
			probe += right*(1.2 if fmod(_snag_t,2.4)<1.2 else -1.2)*clampf(_snag_t-.6,0.,1.)
		velocity += probe
		_snag_t += dt
	else: _snag_t = maxf(0.0, _snag_t - dt * 0.3)
	_climb_step += moving * dt * 1.5
	if moving > 0.1 and fmod(_climb_step, 1.0) < moving * dt * 1.5:
		Sfx.at("grab", c, -14.0, randf_range(0.85, 1.25))
	if iv.y > 0 and _brake <= 0.0 and _try_mantle():
		return
	_apply_tie(dt)
	var was := global_position
	move_and_slide()
	if moving > 0.1 and _slip <= 0.0 and _brake <= 0.0 and get_slide_collision_count() > 0:
		if _snag <= 0.25: _snag_n = get_slide_collision(0).get_normal()
		_snag = clampf(_snag + (dt if (global_position - was).dot(mv) < sp * dt * 0.3 else -dt * 0.7), 0.0, 0.6)
	else: _snag = maxf(0.0, _snag - dt)
	if _snag > 0.07 and moving > 0.1 and _no_lip <= 0.0 and _try_lip(mv): return
	if iv.y < 0:
		var gr := ray(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.15)
		if not gr.is_empty() and gr.normal.y > 0.68:
			# un gradino stretto col vuoto subito fuori si scavalca anche in discesa
			var o := global_position + wall_n * 1.0 + Vector3.UP * 0.3
			if ray(chest(), o).is_empty() and ray(o, o + Vector3.DOWN * 1.5).is_empty():
				if not _lip.is_empty() or _try_lip(-up): return
			mode = M.WALK
			return
	if tapped("jump") and stamina > Bal.CLIMB_LEAP_COST * 0.6:
		spend(Bal.CLIMB_LEAP_COST)
		mode = M.WALK
		velocity = (mv * 5.2 + wall_n * 0.5 if moving > 0.1 else shove(wall_n) * 7.7) + Vector3.UP * 1.0
		Sfx.at("grab", c, -2.0, 0.8)
		return
	if stamina <= 0.0:
		game.hud.say("Le braccia cedono", "glove", true)
		Sfx.at("rocks", c, -4.0)
		_no_grab = 0.6
		_let_go()
	elif clicked and hammer.is_empty():
		_let_go()

func _let_go() -> void:
	mode = M.WALK
	_loose = 0.0
	velocity = wall_n * 0.6 + Vector3.DOWN * _brake      # chi molla a meta' frenata continua a cadere
	_brake = 0.0
	_fix_len()

## Una buca stretta con la parete da tutte e due le parti (o sopra e sotto): restituisce il punto dove la parete sarebbe, o {}.
func _across(c: Vector3, hit: Dictionary) -> Dictionary:
	var n := wall_n
	if absf(n.y) > 0.5: return {}
	var side := Vector3.UP.cross(n).normalized()
	var up := n.cross(side)
	var deep: float = Bal.GRIP_REACH if hit.is_empty() else (c - (hit.position as Vector3)).dot(n)
	for o: Vector3 in [side * Bal.HOLE.x, up * Bal.HOLE.y]:
		if not ray(c, c + o).is_empty() or not ray(c, c - o).is_empty(): continue
		var a := ray(c + o, c + o - n * 1.3)
		var b := ray(c - o, c - o - n * 1.3)
		if a.is_empty() or b.is_empty() or a.normal.dot(n) < 0.6 or b.normal.dot(n) < 0.6: continue
		var da: float = (c - (a.position as Vector3)).dot(n)
		var db: float = (c - (b.position as Vector3)).dot(n)
		if absf(da - db) > 0.35 or deep < maxf(da, db) + 0.3: continue
		var m: Vector3 = ((a.normal as Vector3) + (b.normal as Vector3)).normalized()
		return {"position": c - n * (da + db) * 0.5, "normal": m, "collider": a.collider}
	return {}

## Vero se il punto b sta dentro un'apertura troppo stretta per essere un passaggio: architrave basso e stipiti ai lati.
func _slot(b: Vector3, f: Vector3) -> bool:
	var q := b + Vector3.UP * 0.5
	var side := Vector3.UP.cross(f).normalized()
	return not ray(q, q + Vector3.UP * 1.8).is_empty() and not ray(q, q + side * Bal.HOLE.x).is_empty() and not ray(q, q - side * Bal.HOLE.x).is_empty()

## Una sporgenza ferma il corpo: ci si stacca dalla parete, si allungano le mani sul suo bordo e la si scavalca.
## Cerca lo scarto piu' piccolo che la supera; vale in ogni direzione.
func _try_lip(mv: Vector3) -> bool:
	_no_lip = 0.25
	if stamina < 4.0 or not hammer.is_empty(): return false
	var n := wall_n
	var way := mv.normalized()
	var sh := CapsuleShape3D.new()
	sh.radius = cap.radius * 0.92
	sh.height = cap.height * 0.96
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.collision_mask = 1
	var sp := get_world_3d().direct_space_state
	var mid := Vector3.UP * (cap.height * 0.5 + 0.02)
	var sweep := func(a: Vector3, b: Vector3) -> bool:
		q.transform = Transform3D(Basis(), a + mid)
		q.motion = b - a
		return sp.cast_motion(q)[0] > 0.99 and ray(a + mid, b + mid).is_empty()
	var a := global_position + n * 0.03
	for e: float in [0.2, 0.35, 0.5, 0.7, 0.9, 1.1]:
		var p1 := a + n * e
		if not sweep.call(a, p1): return false
		for r: float in [0.45, 0.75, 1.1]:
			var p2 := p1 + way * r
			if not sweep.call(p1, p2 + way * 0.15): break
			# da li' le mani devono arrivare alla roccia, e il corpo non deve ritrovarsi contro la stessa sporgenza
			var c2 := p2 + (chest() - global_position)
			var g := ray(c2, c2 - n * (e + 0.95))
			if g.is_empty() or g.normal.y > 0.72: continue
			var near: float = (c2 - (g.position as Vector3)).dot(n)
			var back := minf(e, maxf(0.0, near - 0.5))
			if back > 0.05 and r < 1.0 and sweep.call(p2, p2 - n * minf(back, 0.25)) == false and near > 0.9: continue
			_lip = {"a": global_position, "mid": p1, "b": p2, "t": 0.0, "e": e, "time": 0.55 + e * 0.45, "n": n, "way": way, "hands": _edge(a, n, way, e)}
			_snag = 0.0
			velocity = Vector3.ZERO
			spend(Bal.LIP_COST * (0.5 + e) * (0.0 if picking() else 1.0))
			Sfx.at("grab", chest(), -5.0, 0.75)
			return true
	return false

## Dove vanno le mani: la faccia della sporgenza, vicino al suo orlo. [punto, normale] per mano.
func _edge(a: Vector3, n: Vector3, way: Vector3, e: float) -> Array:
	var c := a + (chest() - global_position) + n * (e + 0.25)
	var side := way.cross(n).normalized()
	var out := []
	for s: float in [-1.0, 1.0]:
		var best := {}
		var far := 9.0
		for i in 10:
			var o := c + side * s * 0.23 + way * (0.15 + i * 0.09)
			var h := ray(o, o - n * (e + 1.2))
			if h.is_empty() or h.normal.dot(n) < 0.3: continue
			var d: float = (o - (h.position as Vector3)).dot(n)
			if d < far + 0.06:      # il punto piu' in fuori, e di quello il piu' lontano: l'orlo
				far = minf(far, d)
				best = h
		out.append([] if best.is_empty() else [best.position + best.normal * 0.03, best.normal])
	return out

func _do_lip(dt: float) -> void:
	_lip.t += dt / float(_lip.time)
	var t: float = minf(1.0, _lip.t)
	var a: Vector3 = _lip.a
	var m: Vector3 = _lip.mid
	var b: Vector3 = _lip.b
	# mano al bordo; il corpo si stacca e dondola; poi la tirata
	var to := a.lerp(m, smoothstep(0.18, 0.5, t)) if t < 0.5 else m.lerp(b, smoothstep(0.5, 1.0, t))
	var was := global_position
	velocity = (to - was) / dt
	move_and_slide()
	moving = 1.0
	_climb_step += dt * 0.8
	if t > 0.5 and not _lip.has("pull"):
		_lip.pull = true
		shake = maxf(shake, 0.16)
		Sfx.at("grab", chest(), -3.0, 1.1)
	if stamina <= 0.0 or clicked:
		_lip = {}
		_let_go()
	elif t >= 1.0 or global_position.distance_to(to) > 0.35:
		_no_lip = 0.1 if t >= 1.0 else 1.0
		_lip = {}
		_no_mantle = minf(_no_mantle, 0.0)

## Quanto si e' staccati dalla parete mentre si supera una sporgenza, 0..1.
func lean() -> float:
	return 0.0 if _lip.is_empty() else sin(clampf((float(_lip.t) - 0.15) / 0.85, 0.0, 1.0) * PI)

## Issarsi su un bordo o una cengia.
func _try_mantle() -> bool:
	if _no_mantle > 0.0:
		return false
	var f := -wall_n if mode == M.CLIMB else Basis(Vector3.UP, yaw) * Vector3.FORWARD
	f.y = 0
	if f.length() < 0.1:
		f = Vector3.UP.cross(_right_wall) if mode==M.CLIMB else Basis(Vector3.UP,yaw)*Vector3.FORWARD
	f = f.normalized()
	for h: float in [2.15, 1.7, 1.25, 0.85]:
		for fw: float in [0.75, 1.15]:
			var top := global_position + Vector3.UP * (h + 0.25)
			var over := top + f * fw
			if not ray(chest(), top).is_empty() or not ray(top, over).is_empty():
				continue
			var g := ray(over, over + Vector3.DOWN * (h + 0.1), 5)
			if g.is_empty() or g.normal.y < 0.68 or g.position.y < global_position.y + 0.45:
				continue
			var q := PhysicsShapeQueryParameters3D.new()
			var sh := CapsuleShape3D.new()
			sh.radius = 0.3; sh.height = 1.0
			q.shape = sh
			q.transform = Transform3D(Basis(), g.position + Vector3.UP * 0.62)
			q.collision_mask = 1
			if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				continue
			var b: Vector3 = g.position + Vector3.UP * 0.04
			if mode == M.CLIMB and _slot(b, f): continue      # il davanzale di una finestra non e' una cengia
			var mid := _mantle_way(b, -f)
			if mid == Vector3.INF: continue
			_mantle = {"a": global_position, "mid": mid, "b": b, "t": 0.0, "climb": mode == M.CLIMB, "axis": f.cross(Vector3.UP).normalized(), "shift": 0.}
			mode = M.MANTLE
			velocity = Vector3.ZERO
			hammer = {}
			spend(6.0)
			Sfx.at("grab", chest(), -6.0, 0.8)
			return true
	return false

## Il punto da cui passare per issarsi senza attraversare sporgenze: dritto in su, o scostandosi dalla parete.
func _mantle_way(b: Vector3, out: Vector3) -> Vector3:
	var sh := CapsuleShape3D.new()
	sh.radius = 0.2
	sh.height = 0.9
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.collision_mask = 1
	var sp := get_world_3d().direct_space_state
	var up := Vector3.UP * 0.55
	for k: float in [0.0, 0.25, 0.5]:
		var mid := Vector3(global_position.x, b.y + 0.1, global_position.z) + out * k
		var free := true
		for leg: Array in [[global_position, mid], [mid, b]]:
			q.transform = Transform3D(Basis(), leg[0] + up)
			q.motion = leg[1] - leg[0]
			if sp.cast_motion(q)[0] < 0.99 or not ray(leg[0] + up, leg[1] + up).is_empty():
				free = false
				break
		if free: return mid
	return Vector3.INF

## Verifica l'intero tragitto residuo e l'appoggio finale prima di spostare la presa.
func _mantle_clear(current:Vector3,mid:Vector3,end:Vector3,t:float) -> bool:
	var floor_hit := ray(end+Vector3.UP*.14,end+Vector3.DOWN*.18,5)
	if floor_hit.is_empty() or floor_hit.normal.y<.68 or floor_hit.position.y>end.y+.01:return false
	var path := [global_position,current]
	if t<.6: path.append(mid)
	path.append(end)
	for i in range(1,path.size()):
		var step:Vector3=path[i]-path[i-1]
		if step.length_squared()<.000001:continue
		if test_move(Transform3D(Basis.IDENTITY,path[i-1]),step):return false
	return true

func _do_mantle(dt: float) -> void:
	_mantle.t += dt / 0.55
	var t: float = minf(1.0, _mantle.t)
	var a: Vector3 = _mantle.a
	var b: Vector3 = _mantle.b
	var mid: Vector3 = _mantle.mid
	var base := a.lerp(mid,t/.6) if t<.6 else mid.lerp(b,(t-.6)/.4)
	cap.height = 1.0
	col.position.y = 0.5
	crouched = true
	var axis:Vector3=_mantle.axis
	var side:=float(key("right"))-float(key("left"))
	if side!=0.:
		var offset:float=_mantle.shift+side*.93*dt
		var add:=axis*offset
		if _mantle_clear(base+add,mid+add,b+add,t): _mantle.shift=offset
	global_position=base+axis*float(_mantle.shift)
	if t >= 1.0:
		_exit_key=side
		_exit_axis=axis
		mode = M.WALK
		velocity = Vector3.DOWN
		_no_mantle = 0.6
		_air_t = 0.0
		_fix_len()

# ------------------------------------------------------------ corda e cordino

func tie_used() -> float:
	var s := 0.0
	var p: PackedVector3Array = tie.piv
	for i in range(1, p.size()):
		s += p[i].distance_to(p[i - 1])
	return s

func untie() -> void:
	# La velocità appartiene al corpo, anche senza vincolo.
	_release_time = .34 if hang() else 0.
	_reset_line()
	tie = {}

func _reset_line() -> void:
	line_motion.idle()
	_line_step = false
	_end_cue = false
	_taut = false

func clip_cord(id: int) -> void:
	tie = {"kind": "cord", "id": id, "piv": PackedVector3Array([Net.objs[id].data.pos + Net.objs[id].data.n * 0.12]), "len": Bal.CORD_LENGTH, "max": Bal.CORD_LENGTH}
	_fix_len()
	Sfx.at("clip", chest(), -4.0)
	to_rope()

## Dal picchetto dove sono agganciato pende una corda: si sta tutti su quella, il cordino non serve piu'.
func to_rope() -> void:
	if tie.get("kind", "") != "cord": return
	var r := Net.rope_on(tie.id)
	if r == 0: return
	tie.kind = "rope"
	tie.id = r
	tie.max = Bal.ROPE_LENGTH
	_fix_len()

## Aggancia alla corda nel punto s (metri dall'ancoraggio).
func grab_rope(id: int, s: float) -> void:
	if velocity.length() > Bal.GRAB_MAX_SPEED:
		game.hud.say("Troppo veloce", "glove", true)
		return
	var path: PackedVector3Array = game.rope_paths[id]
	tie = {"kind": "rope", "id": id, "piv": PackedVector3Array([path[0]]), "len": 0.0, "max": Bal.ROPE_LENGTH}
	# ricostruisce gli spigoli su cui la corda gia' appoggia
	var acc := 0.0
	for i in range(1, path.size()):
		acc += path[i].distance_to(path[i - 1])
		if acc > s:
			break
		_wrap_to(path[i])
	_wrap_to(chest())
	if mode != M.CLIMB:
		velocity *= 0.4
	_fix_len()
	if mode == M.WALK and is_on_floor(): game.hud.say("Guarda in su e [W] per salire", "rope")
	Sfx.at("rope", chest(), -4.0)

func _fix_len() -> void:
	_reset_line()
	_release_time = 0.
	if tie.is_empty():
		return
	var p: PackedVector3Array = tie.piv
	tie.len = clampf(p[p.size() - 1].distance_to(chest()) + 0.15, 0.4, maxf(0.4, tie.max - tie_used()))

## La corda gira attorno agli spigoli della roccia.
func _wrap() -> void:
	if tie.is_empty():
		return
	if not Net.objs.has(tie.id):
		untie()
		return
	_wrap_to(chest())

func _wrap_to(c: Vector3) -> void:
	var p: PackedVector3Array = tie.piv
	var last := p[p.size() - 1]
	while p.size() > 1 and ray(c, p[p.size() - 2]).is_empty() and ray(p[p.size() - 2], c).is_empty():
		tie.len += last.distance_to(p[p.size() - 2])
		p.remove_at(p.size() - 1)
		last = p[p.size() - 1]
	var h := ray(last, c)
	if not h.is_empty() and h.position.distance_to(last) > 0.35 and h.position.distance_to(c) > 0.3 and p.size() < 14:
		var np: Vector3 = h.position + h.normal * 0.15
		p.append(np)
		tie.len = maxf(0.4, tie.len - np.distance_to(last))
	tie.piv = p

var _lift := 0.0           ## mi sto staccando da terra lungo la corda

## Da terra, con la corda che scende da sopra: avanti la scala, senza bisogno di saltare o di una parete.
## Chi e' appena sceso invece cammina via; per risalire guarda in su.
func _climb_from_floor(iv: Vector2) -> void:
	if tie.get("kind", "") != "rope" or iv.y <= 0.0 or iv.x != 0.0 or stamina < 2.0: return
	var to: Vector3 = tie.piv[tie.piv.size() - 1] - chest()
	var flat := Vector2(to.x, to.z).length()
	if to.length() < 2.4 or to.y < flat * 1.2: return
	if not looks_up(): return
	_lift = 0.35
	tie.len = to.length() - 0.03
	velocity = Vector3(0, .66, 0)
	line_motion.rate = -.66

func _rope_move(iv: Vector2, _wish: Vector3, dt: float) -> void:
	var wallc := _near_wall()
	if wallc and is_on_wall() and velocity.length()>1.4: _ab_scrape(true)
	var used := tie_used()
	var lim := maxf(.4,tie.max-used)
	var burden := load_f()
	var fast := key("sprint")
	var piv:PackedVector3Array = tie.piv
	# Regola del committente: W sale solo guardando in su, altrimenti spinge in avanti. S scende sempre. A e D ai lati.
	var out := chest()-piv[-1]
	_rope_climb = iv.y > 0. and looks_up()
	var look := Basis(Vector3.UP,yaw)
	var push := look.x*iv.x - look.z*(maxf(iv.y,0.) if not _rope_climb else 0.)
	var right := push.normalized() if push.length() > .05 else look.x
	if not _rope_climb: iv.y = minf(iv.y,0.)
	iv.x = 1. if push.length() > .05 else 0.
	tie.len = line_motion.drive(dt,iv,fast,tie.kind=="cord",burden,tie.len,lim,stamina>.5)
	velocity = line_motion.swing(dt,out,velocity,right,wallc,fast)
	velocity.y -= Bal.GRAVITY*dt
	if line_motion.feed < 0.:
		var effort := -line_motion.feed / (Bal.ROPE_UP*lerpf(1.,.5,clampf(burden,0.,1.))*(.6 if tie.kind=="cord" else 1.))
		spend(Bal.ROPE_UP_COST*(1.+burden)*(.7 if wallc else 1.25)*effort)
		if line_motion.grip: Sfx.at("rope",chest(),-15.,.83+.18*absf(line_motion.rate))
		if tie.len < 2.2:
			var g := ray(chest(),chest()+Vector3.DOWN*(cap.height*.62+.55),5)
			if not g.is_empty() and g.normal.y>.66:
				tie.len = minf(lim,tie.len+1.2)
				line_motion.idle()
				velocity.y = minf(velocity.y,.5)
	if tie.len < lim-.28: _end_cue = false

## Si guarda abbastanza in su da salire con [W]. Chi sta gia' salendo puo' abbassare un po' lo sguardo.
func looks_up() -> bool: return pitch > (Bal.ROPE_LOOK - 0.15 if _rope_climb else Bal.ROPE_LOOK)

func sliding() -> bool:
	return hang() and line_motion.rate > .06

func line_sound() -> Vector2:
	if not hang() or frozen: return Vector2(0.,1.)
	return line_motion.sound()

func _apply_tie(dt: float) -> void:
	var held_last := _taut
	_taut = false
	_line_step = false
	if tie.is_empty(): return
	var p: PackedVector3Array = tie.piv
	var to := chest()-p[-1]
	var dist := to.length()
	var lim := maxf(.4,tie.max-tie_used())
	tie.len = minf(tie.len,lim)
	if (is_on_floor() and _lift <= 0.) or mode == M.CLIMB:
		_reset_line()
		tie.len = minf(lim,dist+.2)
		if mode==M.CLIMB: _taut = dist>lim-.4 or (moving<.1 and dist>=tie.len-.12)
		# Vincolo statico mentre le mani o i piedi sono sulla roccia.
		if dist>=tie.len:
			var n:=to.normalized()
			velocity-=n*(maxf(0.,velocity.dot(n))+minf((dist-tie.len)*9.,5.))
		return
	if dist < .01 or dist < tie.len-(.22 if held_last else .12):
		line_motion.idle()
		return
	_taut = not is_on_floor()
	var incoming := velocity
	velocity = line_motion.solve(dt,to,incoming,tie.len,tie_used()+tie.len,load_f())
	_line_step = true
	if line_motion.catch_speed>3.:
		var n:=to.normalized()
		var integrated:=velocity
		velocity=incoming.slide(n)
		_arrest(line_motion.catch_speed)
		if tie.is_empty(): return
		velocity=integrated
	if not _end_cue and tie.len>=lim-.001 and line_motion.stretch>.01:
		_end_cue = true
		if line_motion.catch_speed <= 3.:
			var intensity:=clampf(line_motion.axial/Bal.ROPE_DOWN_FAST,0.,1.)
			Sfx.at("rope",chest(),-14.+intensity*9.,.91-.28*intensity)

func _finish_line() -> void:
	if not _line_step: return
	if get_slide_collision_count()==0: velocity=line_motion.end_velocity
	_line_step=false

## La corda ferma una caduta: strappo su corpo e picchetto.
func _arrest(v: float) -> void:
	var id: int = tie.id
	var piton := id
	if tie.kind == "rope":
		piton = Net.objs[id].data.piton
	shake = clampf(v / 14.0, 0.2, 1.0)
	Sfx.at("clip", chest(), 0.0, 0.7)
	Sfx.at("rope", chest(), 0.0, 0.7)
	if v > 11.0:
		damage((v - 11.0) * 4.0, "strappo della corda")
	var q: float = Net.objs[piton].data.q if Net.objs.has(piton) else 1.0
	var lim := lerpf(Bal.PITON_WEAK_BREAK, Bal.PITON_SOLID_BREAK, q)
	if v > lim and randf() < clampf((v - lim) / 6.0 + 0.25, 0.0, 0.95):
		Sfx.at("snap", chest(), 4.0)
		game.hud.say("HA CEDUTO", "piton", true)
		untie()
		velocity += Vector3.DOWN * v * 0.5
		Net.break_piton(piton, gen.drop(Net.objs[piton].data.pos + Net.objs[piton].data.n * 0.5, 200.0) + Vector3.UP * 0.1)

# ---------------------------------------------------------------------- scala

func grab_ladder(id: int) -> void:
	var d: Dictionary = Net.objs[id].data
	var ab: Vector3 = d.b - d.a
	var t := clampf((chest() - d.a).dot(ab) / ab.length_squared(), 0.02, 0.98)
	_ladder = {"id": id, "t": t}
	untie()
	mode = M.LADDER
	velocity = Vector3.ZERO
	Sfx.at("ladder", chest(), -8.0)

func _on_ladder(iv: Vector2, dt: float) -> void:
	if not Net.objs.has(_ladder.id):
		mode = M.WALK
		return
	var d: Dictionary = Net.objs[_ladder.id].data
	var ab: Vector3 = d.b - d.a
	var up := 1.0 if ab.y >= 0 else -1.0
	var f := -cam.global_basis.z
	_ladder.t += iv.y * up * Bal.LADDER_SPEED * dt / ab.length()
	moving = absf(iv.y)
	_climb_step += moving * dt * 2.0
	if moving > 0 and fmod(_climb_step, 1.0) < dt * 2.0:
		Sfx.at("ladder", chest(), -18.0, randf_range(1.0, 1.3))
	var t: float = _ladder.t
	var flat := Vector3(ab.x, 0, ab.z)
	var n := gen.normal(d.a.lerp(d.b, 0.7), 1.0)
	if flat.length() > 0.3:
		n = -flat.normalized() * up
	var goal: Vector3 = d.a + ab * clampf(t, 0, 1) + n * 0.42
	velocity = (goal - global_position) * 12.0
	velocity = velocity.limit_length(5.0)
	move_and_slide()
	if tapped("jump") or tapped("interact") or clicked:
		mode = M.WALK
		velocity = n * 1.5
		return
	var at_top := (t >= 0.86 and up > 0) or (t <= 0.14 and up < 0)
	if at_top and iv.y > 0:
		mode = M.WALK
		if _try_mantle():
			return
		if t > 1.05 or t < -0.05:
			velocity = Vector3(f.x, 0, f.z).normalized() * 2.5 + Vector3.UP * 3.0
			return
		mode = M.LADDER
	elif iv.y < 0 and (t < -0.02 or t > 1.02 or is_on_floor()):
		mode = M.WALK

# ---------------------------------------------------------------------- azioni

func _actions(dt: float) -> void:
	if hug_time>0.:return
	for i in Gear.QUICK_MAX:
		if tapped("slot%d" % (i + 1)): _quick(i)
	_wheel(dt)
	if tapped("next"): _cycle(1)
	if tapped("prev"): _cycle(-1)
	if tapped("sack"): put_down()
	if tapped("light"):
		Sfx.at("empty", chest(), -8.0, 1.2)
		if torch_on: torch_on = false
		elif torch_fuel > 0.0: torch_on = true
		elif count("battery") > 0:
			_new_battery()
			torch_on = true
		else: game.hud.say("Scarica: cerca in casse e corpi", "battery", true)
	if tapped("untie") and not tie.is_empty():
		untie()
		Sfx.at("clip", chest(), -6.0, 1.3)
	if tapped("interact") and mode != M.LADDER:
		_press = {}
		if target.get("type", "") in ["drop", "bag"] and Net.objs.has(target.id) and not grasp(Net.objs[target.id]).is_empty(): _press = {"at": target, "t": Time.get_ticks_msec()}
		else: _interact()
	elif not _press.is_empty() and not key("interact"):      # tocco breve: si raccoglie come sempre
		if Time.get_ticks_msec() - int(_press.t) < 1500 and Net.objs.has(_press.at.id):
			target = _press.at
			_interact()
		_press = {}
	_guard(dt)
	_marking(dt)
	_blow_t -= dt
	if not _swing.is_empty():
		_swing.t -= dt
		if _swing.t <= 0.0: _impact()
	var use := tapped("use") and not wheel_open()
	if use: mark_t = 0.0      # chi attacca smette
	if prone and two():      # sdraiati non c'e' posto per un'arma a due mani
		if use or tapped("melee"): game.hud.say("Sdraiati: solo armi a una mano", item(), true)
		use = false
	hit_t = maxf(0.0, hit_t - dt)
	spell_t = maxf(0.0, spell_t - dt * 2.2)
	if not (prone and two()): _gun(dt, use)
	if item() == Sling.K:
		_sling(use, dt)
		use = false
	else: heave = 0.0
	if rune() != "":
		_charge(dt)
		use = false
	if _back >= 0 and _blow_t < -0.1:
		_select(_back)
		_back = -1
	if tapped("melee") and not (prone and two()):
		if gun() != "" or Bal.cast(item()) or item() in [Sling.K, "staff"]: _back = hand
		_blow()
	elif gun() != "":
		pass
	elif use and item() == "staff":
		game.hud.say("Serve una runa", "staff", true)
	elif use and item() != Sling.K and not Bal.cast(item()) and not game.enemies.aimed(cam.global_position, -cam.global_basis.z, Bal.HAMMER_REACH).is_empty():
		_blow()
	elif use and Bal.hits(item()) and count(item()) > 0: _blow()
	elif not hammer.is_empty():
		_hammer(dt, use)
	elif use:
		_use()
	# azioni a pressione prolungata
	var want := ""
	var need := 1.0
	if key("teleport") and is_on_floor():
		want = "teleport"; need = 4.0 / (1.0 + hero.v("touch"))
	elif key("interact") and target.get("type", "") == "altar":
		want = "altar"; need = 2.5 / (1.0 + hero.v("touch"))
	elif key("interact") and target.get("type", "") == "vault" and not target.key:
		want = "vault"; need = Bal.PICK_TIME
	elif key("interact") and target.get("type", "") == "trap":
		want = "trap"; need = Bal.TRAP_TIME
	elif key("interact") and not _press.is_empty() and target.get("id", -1) == _press.at.id:
		want = "seize"; need = Bal.SEIZE_TIME
	elif key("interact") and target.get("type", "") == "body" and (is_on_floor() or hang() or water.x > 0.0):
		want = "revive"; need = Bal.REVIVE_TIME / (1.0 + hero.v("revive"))
	elif tapped("recover") and target.get("type", "") == "rope" and not target.take:
		game.hud.say("Si toglie da dove è legata", "rope", true)
	elif key("recover") and target.get("take", false):
		want = "recover"; need = 1.4
	elif key("recover") and item() == Sling.K and target.get("type", "") != "rope" and Sling.kind(pouch()) != "" and not _emptied:
		want = "empty"; need = Bal.SLING_EMPTY
	elif key("use") and hammer.is_empty() and (item() in ["bandage", "serum"] or Bal.FOOD.has(item())) and count(item()) > 0 and (is_on_floor() or hang()) and (item() != "flask" or sips() > 0):
		want = item(); need = 1.2 if want == "flask" else (2.5 / (1.0 + hero.v("heal_speed") * float(want in ["bandage", "serum"])))
	elif key("use") and hammer.is_empty() and (Bal.POTIONS.has(item()) or item() in ["odd_brew", "odd_relic"]) and count(item()) > 0 and (is_on_floor() or hang()):
		want = item(); need = Bal.SIP if Bal.POTIONS.has(want) else Lore.time(self)
	if want in ["revive", "recover", "bandage", "serum", "vault", "trap"] or Bal.FOOD.has(want) or Bal.POTIONS.has(want): need /= 1.0 + hero.v("interact")
	if want in ["revive", "bandage", "serum"]: need /= hero.skill("care")
	if want != hold.what:
		hold = {"what": want, "t": 0.0, "need": need, "id": target.get("id", 0)}
		if want == "teleport":
			Sfx.play("teleport", -8.0, 0.65)
	elif want != "":
		if want in ["recover", "revive", "altar", "vault", "trap"] and target.get("id", 0) != hold.id:
			hold.t = 0.0; hold.id = target.get("id", 0)
		if want == "vault" and int(hold.t / 3.0) != int((hold.t + dt) / 3.0): Net.send_effect("pry", [target.id])      # il ferro sulla pietra si sente
		hold.t += dt
		if hold.t >= need:
			hold = {"what": "", "t": -0.6, "need": 1.0}
			_hold_done(want)

## Slot rapidi della cintura, "" = vuoto.
var quicks := ["", "", "", "", "", "", "", ""]

func _quick(i: int) -> void:
	if i >= gear.quick():
		game.hud.say("Slot %d: cintura migliore" % (i + 1), "belt", true)
		return
	var k: String = quicks[i]
	if k == "": game.hud.say("Slot %d vuoto: [Tab]" % (i + 1), "pouch", true)
	elif count(k) <= 0: game.hud.say(Bal.info(k).name, k, true)
	else: _select(Bal.HAND_ITEMS.find(k))

## Mette un oggetto in uno slot rapido. Se era gia' in un altro, si scambiano.
func set_quick(i: int, k: String) -> bool:
	if i >= gear.quick() or not k in Bal.HAND_ITEMS or k == Sling.K: return false
	var was := quicks.find(k)
	if was >= 0: quicks[was] = quicks[i]
	quicks[i] = k
	_unslot()
	Sfx.play("pickup", -14.0, 1.2)
	return true

## Le cose di uso immediato occupano da sole gli slot vuoti; un'arma anche quello di qualcosa che e' finito.
func fill_quick() -> void:
	for k in Bal.QUICK:
		if count(k) <= 0 or k in quicks: continue
		for i in gear.quick():
			if quicks[i] == "" or (Bal.MELEE.has(k) or Bal.WEAPONS.has(k)) and count(quicks[i]) <= 0:
				quicks[i] = k
				break

var _rune := "r_fire"      ## l'ultima runa scelta, quella del tocco di B
var wheel := {}            ## ventaglio di Q o G: {key, t, v: dove punta il mouse, pick}

func wheel_open() -> bool:
	return not wheel.is_empty() and wheel.t >= Bal.WHEEL_HOLD

## Angolo dell'opzione i su n: un arco sopra il centro, da sinistra a destra.
static func wheel_angle(i: int, n: int) -> float:
	return -PI / 2 + (i - (n - 1) * 0.5) * (deg_to_rad(38) if n > 2 else deg_to_rad(64))

## Posti con una borsa porta melma, nell'ordine in cui G li scorre.
func slings() -> Array:
	return Sling.SLOTS.filter(func(s): return gear.on.has(s))

## Contenuto (numero di Sling) della borsa scelta.
func pouch() -> float:
	return float(gear.on[sling].d) if gear.on.has(sling) else 0.0

## G: impugna la borsa, di nuovo G passa alla prossima. Vuole due mani: niente in parete o con la borsa grande in mano.
func _next_sling() -> void:
	var l := slings()
	if l.is_empty():
		game.hud.say("Nessuna borsa porta melma: [Tab]", Sling.K, true)
		return
	if _one_free():
		game.hud.say("Servono due mani", Sling.K, true)
		return
	if item() == Sling.K and l.has(sling): sling = l[(l.find(sling) + 1) % l.size()]
	elif not l.has(sling): sling = l[0]
	heave = 0.0
	if item() == Sling.K:
		_vm.swap()
		Sfx.play("rope", -16.0, 1.4)
	else: _select(Bal.HAND_ITEMS.find(Sling.K))

var _emptied := false      ## X ancora premuto dopo averla svuotata
## X tenuto: via il contenuto. Sassi e simili tornano fra le proprie cose, la melma si perde.
func empty_sling() -> void:
	var k := Sling.kind(pouch())
	if k == "": return
	var n := Sling.pieces(pouch())
	gear.on[sling].d = 0.0
	_emptied = true
	heave = 0.0
	if k != "slime" and n > 0: add_item(k, n)
	Sfx.play("splat" if k == "slime" else "break_stone", -8.0, 0.8)
	game.hud.say("Borsa vuota", Sling.K)

## Mette fino a n pezzi di k in una borsa che contiene d. Restituisce [nuovo contenuto, quanti ne sono entrati].
static func stuff(d: float, k: String, n: int) -> Array:
	n = mini(n, Sling.space(d, k))
	return [Sling.code(k, Sling.units(d) + n * Sling.UNITS[k]), n] if n > 0 else [d, 0]

## La melma che serve, presa dalle borse addosso. Falso, senza toccare nulla, se non basta.
func spend_slime(u: float) -> bool:
	var l := slings().filter(func(s): return Sling.kind(gear.on[s].d) == "slime")
	if l.reduce(func(a, s): return a + Sling.units(gear.on[s].d), 0.0) < u: return false
	for s in l:
		var m := minf(u, Sling.units(gear.on[s].d))
		gear.on[s].d = Sling.code("slime", Sling.units(gear.on[s].d) - m)
		u -= m
	return true

## Le borse che una pozza puo' riempire: quelle gia' con la melma, se no una vuota (prima quella scelta).
func thirsty() -> Array:
	var l := slings().filter(func(s): return Sling.kind(gear.on[s].d) == "slime" and Sling.units(gear.on[s].d) < Sling.ROOM - 0.1)
	if not l.is_empty(): return l
	l = slings().filter(func(s): return Sling.kind(gear.on[s].d) == "")
	return [] if l.is_empty() else [sling] if l.has(sling) else [l[0]]

## Mira col destro, potenza col sinistro tenuto; col solo clic un lancio medio.
func _can_toss() -> bool:
	return item() == Sling.K and count(Sling.K) > 0 and not _one_free() and not prone and mode == M.WALK and hold.what == "" and not wheel_open()

func _sling(use: bool, dt: float) -> void:
	if not slings().has(sling) and not slings().is_empty(): sling = slings()[0]
	if count(Sling.K) <= 0:      # tolta mentre la si teneva
		_back = Bal.HAND_ITEMS.find(melee())
		return
	if not _can_toss():
		heave = 0.0
		if use: game.hud.say("Servono due mani", Sling.K, true)
		return
	if not aiming:
		heave = 0.0
		if use: _hurl(1.0)
		return
	if use and not _loaded():
		_hurl(1.0)      # dice perche' no
		return
	if key("use") and (use or heave > 0.0) and _blow_t <= 0.0: heave = minf(1.0, maxf(heave, 0.001) + dt / Bal.SLING_TIME)
	elif heave > 0.0 and not key("use"):
		var k := lerpf(Bal.SLING_PUSH.x, Bal.SLING_PUSH.y, heave)
		heave = 0.0
		_hurl(k)

func _slime_cost() -> float:
	return Bal.SLIME_COST * (1.0 - hero.v("slime"))

func _loaded() -> bool:
	return Sling.units(pouch()) >= _slime_cost() if Sling.kind(pouch()) == "slime" else Sling.pieces(pouch()) > 0

## Velocita' di partenza di cio' che si lancia, con spinta k (1 = clic semplice).
func toss_v(k: float) -> Vector3:
	var s := Bal.SLIME_SPEED if Sling.kind(pouch()) == "slime" else Bal.STONE_SPEED
	return (-cam.global_basis.z * s + Vector3.UP * 2.0) * k + velocity * 0.6

func _hurl(k: float) -> void:
	if _blow_t > 0.0: return
	var what := Sling.kind(pouch())
	if not _loaded():
		game.hud.say("Borsa vuota: [Tab]" if what != "slime" else "Quasi vuota", Sling.K, true)
		Sfx.play("empty", -14.0, 0.9)
		return
	_blow_t = Bal.SLING_COOL
	sitting = false
	gear.on[sling].d = Sling.code(what, Sling.units(pouch()) - (_slime_cost() if what == "slime" else Sling.UNITS[what]))
	if what == "slime": learn("alchimia", 0.6)
	var v := toss_v(k)
	Net.send_effect(what, [cam.global_position - cam.global_basis.z * 0.4, v, Net.me()] + ([lerpf(0.6, 1.3, clampf(inverse_lerp(Bal.SLING_PUSH.x, Bal.SLING_PUSH.y, k), 0.0, 1.0))] if what == "stone" and k != 1.0 else []))
	_vm.strike()
	if Sling.kind(pouch()) == "": game.hud.say("Borsa vuota", Sling.K, true)

## La strada che farebbe il lancio, per chi mira: punti fino al primo urto.
func toss_path() -> PackedVector3Array:
	var out := PackedVector3Array()
	if not aiming or not _can_toss() or not _loaded(): return out
	var q := cam.global_position - cam.global_basis.z * 0.4
	var v := toss_v(lerpf(Bal.SLING_PUSH.x, Bal.SLING_PUSH.y, heave))
	for i in 46:
		var n := q + v * 0.05
		v.y -= Bal.GRAVITY * 0.05
		var d := q.distance_to(n)
		var t := gen.march(q, (n - q) / d, d)
		if t >= 0.0:
			out.append(q + (n - q) / d * t)
			break
		out.append(n)
		q = n
	return out

## Tocco: Q picchetti, B ultima runa (di nuovo: la prossima). Tenuto premuto: ventaglio, si sceglie col mouse e si rilascia.
func _wheel(dt: float) -> void:
	if not key("recover"): _emptied = false
	if wheel.is_empty() and tapped("slime"):
		_next_sling()
		return
	if wheel.is_empty():
		for k in Bal.WHEELS:
			if tapped(k): wheel = {"key": k, "t": 0.0, "v": Vector2.ZERO, "pick": ""}
		return
	if bot.is_empty() and not game.input_ok():
		wheel = {}
		return
	if key(wheel.key):
		wheel.t += dt
		return
	var to: String = wheel.pick
	var opts := fan()
	if not wheel_open():
		to = "piton"
		if wheel.key != "piton":
			to = _rune
			if count(to) <= 0:
				var own := opts.filter(func(k): return count(k) > 0)
				if own.is_empty():
					wheel = {}
					game.hud.say("Le lasciano gli altari", "rune", true)
					return
				to = own[0]
			if item() in opts:
				for i in range(1, opts.size() + 1):
					var o: String = opts[(opts.find(item()) + i) % opts.size()]
					if count(o) > 0:
						to = o
						break
	wheel = {}
	if to == "": return
	if count(to) <= 0 and to != "piton":
		game.hud.say(Bal.info(to).name, to, true)
		return
	if to in Bal.WHEELS.rune: _rune = to
	_select(Bal.HAND_ITEMS.find(to))

func _point(rel: Vector2) -> void:
	wheel.v = (wheel.v + rel).limit_length(110.0)
	wheel.pick = ""
	if wheel.v.length() < 28.0: return
	var opts := fan()
	var best := deg_to_rad(50)
	for i in opts.size():
		var d := absf(angle_difference(wheel.v.angle(), wheel_angle(i, opts.size())))
		if d < best: best = d; wheel.pick = opts[i]

## Le scelte del ventaglio aperto. Rune e canti sono tanti: si vedono solo quelli che si hanno.
func fan() -> Array:
	var l: Array = Bal.WHEELS[wheel.key]
	return l.filter(func(k): return count(k) > 0) if wheel.key == "rune" else l

## Rotella: solo cio' che si possiede (il martello c'e' sempre).
func _cycle(d: int) -> void:
	var n := Bal.HAND_ITEMS.size()
	for i in range(1, n + 1):
		var j := posmod(hand + d * i, n)
		if count(Bal.HAND_ITEMS[j]) > 0 or Bal.HAND_ITEMS[j] == "piton":
			_select(j)
			return

func _select(i: int) -> void:
	if hand != i:
		hand = i
		reloading = 0.0
		hammer = {}
		pull = 0.0
		charge = 0.0
		if _back < 0: _gun_t = maxf(_gun_t, Bal.DRAW.get(item(), 0.0) / (1.0 + hero.v("draw")))      # tempo di estrarla
		_vm.swap()
		Sfx.play("pickup", -16.0, 1.3)
	if _back < 0 and bag.held().get("k", item()) != item(): _put_away()

## Un gradino basso davanti ai piedi si sale camminando, qualunque cosa sia: scala, soglia, sasso piatto.
## Il corpo sale subito, l'occhio lo raggiunge in un attimo (_lag), quindi non si vede lo scatto.
var _stair_t := 0.0
var _lag := Vector3.ZERO
func _step_up(d: Vector3, was: Vector3, sp: float, dt: float) -> bool:
	if _stair_t > 0.0 or (global_position - was).dot(d) > maxf(sp, 1.0) * dt * 0.6: return false
	var space := get_world_3d().direct_space_state
	var feet := global_position
	var ahead := cap.radius + 0.10
	var q := PhysicsRayQueryParameters3D.create(feet + d * ahead + Vector3.UP * (Bal.STEP_UP + 0.05), feet + d * ahead + Vector3.UP * 0.03, collision_mask, [get_rid()])
	var hit := space.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.66: return false      # un muro, o una pendenza da scalare
	var up: float = hit.position.y - feet.y + 0.03 + cap.radius * (1.0 / hit.normal.y - 1.0)      # su una rampa il corpo tondo appoggia piu' in alto
	var t := global_transform
	if test_move(t, Vector3.UP * up): return false      # testa contro il soffitto
	t.origin.y += up
	if test_move(t, d * ahead): return false
	t.origin += d * ahead
	var k := KinematicCollision3D.new()
	if test_move(t, Vector3.DOWN * up, k): t.origin += k.get_travel()
	_lag += global_position - t.origin
	global_position = t.origin
	_stair_t = ahead / maxf(sp, 1.5)
	return true

func _hold_done(w: String) -> void:
	match w:
		"teleport": game.teleport_home()
		"altar": Net.open_cache(Bal.ALTAR + target.id)
		"vault": Net.open_cache(Bal.VAULT + target.id)
		"trap": Net.open_cache(Bal.TRAP + target.id)
		"empty": empty_sling()
		"seize":
			_press = {}
			_seize(target.id)
		"revive":
			Net.revive(target.id)
			learn("medicina", 30.0)
		"recover":
			var what: int = target.get("take_id", target.id)
			if tie.get("id", 0) == what:
				untie()
			Net.take(what)
		"bandage":
			bag.remove("bandage")
			if hp < max_hp() - 5.0 or venom + bleed > 0.0: learn("medicina", 9.0)
			heal(38.0 * hero.skill("heal"))
			venom = 0.0
			bleed = 0.0
			Sfx.play("rope", -8.0, 1.4)
		"serum":
			bag.remove("serum")
			heal((60.0 + hero.v("serum")) * hero.skill("heal"))
			learn("medicina", 6.0)
			learn("alchimia", 6.0)
			venom = 0.0
			bleed = 0.0
			fatigue = 0.0
			fear = 0.0
			Sfx.play("web_hit", -8.0, 1.4)
		_:
			if count(w) <= 0: return
			if Bal.FOOD.has(w): consume(w)
			elif Bal.POTIONS.has(w): drink(w)
			elif w in ["odd_brew", "odd_relic"]: study(w)

func _interact() -> void:
	if target.is_empty():
		return
	match target.type:
		"parley": game.parley.open(target.id)
		"rope":
			if tie.get("id", 0) != target.id:
				grab_rope(target.id, target.s)
		"piton":
			if not tie.is_empty() and tie.id in [target.id, Net.rope_on(target.id)]: untie()
			else: clip_cord(target.id)
		"ladder": grab_ladder(target.id)
		"cache": Net.open_cache(target.id)
		"vault" when target.key: game.segreti.use_key(target.id)
		"heap" when target.dig == 0:      # senza cumulo da rompere
			Sfx.at("rocks", chest(), -10.0, 1.6)
			Net.open_cache(Bal.HEAP + target.id)
		"bag":
			if sack and not (bag.kind == 0 and Bag.from(Net.objs[target.id].data.bag).is_pack()): game.hud.say("Mani occupate: [H] posa", "sack", true)
			else: Net.take(target.id)
		"drop": Net.take(target.id)
		"brazier":
			if spend_slime(Bal.SLIME_LIGHT): Net.light_brazier(target.id)
			else: game.hud.say("Servono 3 unità di melma", "slime", true)
		"rest":
			sitting = true
			_rest_id = target.id
			Sfx.play("rope", -14.0, 0.7)
			if can_cook(): game.hud.cook.open()
		"pot": game.liquids.serve(target.id)
		"liquid": game.liquids.dip(target.id)
		"stone", "herb":
			Net.open_cache(target.id)
		"shop": game.main.camp_ui.cave(target.id)
		"water": drink_here()
		"pool":
			var dry := thirsty()
			if slings().is_empty(): game.hud.say("Serve una borsa porta melma", Sling.K, true)
			elif dry.is_empty(): game.hud.say("Già piena" if slings().any(func(s): return Sling.kind(gear.on[s].d) == "slime") else "Prima svuotane una", Sling.K, true)
			elif game.draw_pool(target.id):
				for s in dry: gear.on[s].d = Sling.FULL
				learn("alchimia", 5.0)
				_vm.strike()
				Sfx.at("splat", chest(), -4.0, 0.7)
				game.hud.say("Piena", "slime")

func _use() -> void:
	match item():
		"piton":
			if count("piton") <= 0:
				game.hud.say("Finiti", "piton", true)
				return
			if mode == M.LADDER or mode == M.MANTLE:
				return
			var o := cam.global_position
			var h := ray(o, o - cam.global_basis.z * 2.3)
			if h.is_empty():
				game.hud.say("Più vicino alla roccia", "piton", true)
				return
			hammer = {"pos": h.position, "n": h.normal, "kind": gen.rock_kind(h.position), "hits": 0, "score": 0.0, "t": 0.0, "marks": []}
			_vm.strike()
			Sfx.at("hammer0", h.position, -6.0, 1.2)
		"rope":
			if count("rope") <= 0:
				game.hud.say("Finite", "rope", true)
			elif target.get("type", "") == "piton" and Net.rope_on(target.id) == 0:
				bag.remove("rope")
				Net.place("rope", {"piton": target.id})
			else:
				game.hud.say("Mira un picchetto libero", "rope")
		"ladder":
			if count("ladder") <= 0:
				game.hud.say("Finite", "ladder", true)
				return
			var g := game.ladder_ghost(self)
			if g.get("ok", false):
				bag.remove("ladder")
				Net.place("ladder", {"a": g.a, "b": g.b})
				Sfx.at("ladder", g.a, 0.0)
		"potful", "panful":
			var s := bag.first(item())
			if s.is_empty(): return
			var o := cam.global_position
			var h := ray(o, o - cam.global_basis.z * 3.0)
			var q: Vector3 = h.position + h.normal * 0.2 if not h.is_empty() else o - cam.global_basis.z * 1.2
			var d: float = s.d
			var k: String = s.k
			_one(bag, s)
			Net.place("pot", {"pos": gen.drop(q, 60.0) + Vector3.UP * 0.02, "k": k, "d": d})
			if count(k) <= 0: _back = Bal.HAND_ITEMS.find(melee())
			Sfx.play("ladder", -14.0, 0.8)
		"s_march", "s_war", "s_rest": game.magic.sing(self, item())
		"acid": game.magic.hurl(self)
		"flask":
			if count("flask") > 0 and sips() <= 0 and tapped("use"): game.hud.say("Vuota", "flask", true)
		"lamp", "fire":
			if count(item()) <= 0: return
			var o := cam.global_position
			var h := ray(o, o - cam.global_basis.z * 3.0)
			var q: Vector3 = h.position + h.normal * 0.2 if not h.is_empty() else o - cam.global_basis.z * 1.2
			q = gen.drop(q, 60.0)
			if item() == "fire" and gen.water_at(q + Vector3.UP * 0.02).x > 0.0:
				if tapped("use"): game.hud.say("Troppo bagnato", "fire", true)
				return
			var what := item()
			bag.remove(what)
			Net.place(what, {"pos": q})
		"hook":
			if count("hook") <= 0: return
			var o := cam.global_position
			var h := ray(o, o - cam.global_basis.z * Bal.HOOK_REACH)
			if h.is_empty(): game.hud.say("Massimo %d m" % int(Bal.HOOK_REACH), "hook", true)
			elif h.position.y < o.y + 1.5: game.hud.say("Mira più in alto", "hook")
			else:
				bag.remove("hook")
				_vm.strike()
				Sfx.at("throw", o, 0.0, 0.8)
				Net.place("hook", {"pos": h.position, "n": h.normal})
		"pick":
			if count("pick") <= 0 or _pick_t > 0.0: return
			if mode == M.WALK and not is_on_floor():
				_try_grab()
				_brake = 0.0      # la punta morde subito: niente scivolata
			if mode != M.CLIMB:
				game.hud.say("Solo in parete", "pick", true)
				return
			_pick_t = Bal.PICK_PULL
			_vm.strike()
			Net.send_effect("snd", ["hammer1", chest(), 1.3])

## Tre martellate: colpisci quando il cursore passa al centro.
func hammer_x(ago := 0.0) -> float:
	return 0.5 + 0.5 * sin(maxf(0.0, hammer.t - ago) * Bal.HAMMER_SPIN - PI / 2)      # parte dal bordo: il primo passaggio si vede arrivare

func hammer_width() -> float:
	return 0.12 if hammer.kind == 2 else (0.14 if hammer.kind == 3 else 0.17)

## Cono lungo e stretto, uguale per tutti.
static func chest_lamp(c := Color(1.0, 0.93, 0.78)) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = c
	l.light_energy = Bal.TORCH_ENERGY
	l.spot_range = Bal.TORCH_RANGE
	l.spot_angle = Bal.TORCH_ANGLE
	l.spot_angle_attenuation = 1.9      # bordo sfumato
	l.spot_attenuation = 0.9
	return l

## Contatto un po' difettoso.
static func flicker(t: float, who: float, charge: float) -> float:
	var seg := floorf(t / 1.6)
	var h := fposmod(sin(seg * 12.9898 + who * 78.233) * 43758.5453, 1.0)
	var low := charge < 0.15
	var v := 0.97 + 0.03 * sin(t * 31.0)
	var u := fposmod(t, 1.6)
	# solo un tremolio ogni tanto; diventa evidente quando la batteria sta per finire
	if (h < 0.22 or low) and u > h * 3.0 and u < h * 3.0 + (0.5 if low else 0.16):
		if fposmod(sin(floorf(t * 19.0) * 91.7 + who) * 9631.3, 1.0) < 0.5: v *= 0.25 if low else 0.6
	return v * (0.65 if low else 1.0)

func _new_battery() -> void:
	bag.remove("battery")
	torch_fuel = torch_max
	Sfx.play("reload", -10.0, 1.4)
	game.hud.say("Cambiata   ×%d" % count("battery"), "battery")

## Arma da fuoco in mano, o "".
func gun() -> String:
	var it := item()
	return it if Bal.WEAPONS.has(it) and count(it) > 0 else ""

## Ho il livello di Armi a distanza che quest'arma chiede.
func can_shoot(g: String) -> bool:
	return (hero.level("fuoco") if hero.exists() else Bal.NOBODY) >= int(Bal.WEAPONS[g].get("lv", 0))

## La miglior arma da usare con una mano sola: una pistola che so usare, se no la lama.
func sidearm() -> String:
	for k: String in ["pistol3", "pistol2", "pistol"]:
		if count(k) > 0 and can_shoot(k): return k
	return melee()

func _gun(dt: float, use: bool) -> void:
	_gun_t -= dt
	_steady(dt)
	# con una mano occupata a reggersi, la pompa lascia il posto alla pistola
	if Bal.kin(item()) == "shotgun" and (mode in [M.CLIMB, M.LADDER] or sack) and Bal.WEAPONS.has(sidearm()):
		_select(Bal.HAND_ITEMS.find(sidearm()))
	var g := gun()
	if g == "": return
	var W: Dictionary = Bal.WEAPONS[g]
	if g in ["bow", "crossbow"] and _one_free():
		pull = 0.0
		if use:
			if sack: game.hud.say("Due mani: [H] posa la borsa", g, true)
			else:
				if _draw_from < 0: _draw_from = hand
				_select(Bal.HAND_ITEMS.find(sidearm()))
				_draw_t = 0.8
				if gun() == "": _blow()
		return
	if W.has("pull"):
		_bow(dt, W, use)
		return
	if not can_shoot(g):      # in mano si', ma non si spara e non si carica
		reloading = 0.0
		if use or tapped("reload"):
			game.hud.say("Serve Armi a distanza %d" % W.lv, g, true)
			Sfx.play("empty", -8.0)
		return
	var one := Bal.kin(g) == "shotgun"        # la pompa si ricarica una cartuccia alla volta
	if reloading > 0.0:
		reloading -= dt
		if reloading <= 0.0:
			var n := mini(1 if one else W.mag - mags[g], W.mag if W.has("can") else count(W.ammo))
			mags[g] += n
			bag.remove(W.ammo, 1 if W.has("can") else n)
			if one and mags[g] < W.mag and count(W.ammo) > 0: _reload(g)
			elif one: Sfx.play("pump", -8.0)
	if tapped("reload") and reloading <= 0.0: _reload(g)
	if g == "crossbow" and mags[g] <= 0 and reloading <= 0.0 and _gun_t <= 0.0 and count(W.ammo) > 0: _reload(g)      # in mano si carica da sola
	if not use or _gun_t > 0.0 or mode == M.MANTLE or _blow_t > 0.0:
		return
	if mags[g] <= 0:
		if reloading <= 0.0:
			Sfx.play("empty", -6.0)
			_reload(g)
		return
	if reloading > 0.0 and not one: return
	if Bal.kin(g) == "shotgun" and sack:
		game.hud.say("Due mani: [H] posa la borsa", g, true)
		return
	if g == "foam" and not _foam(): return
	reloading = 0.0
	mags[g] -= 1
	_gun_t = W.cool
	_draw_t = 0.8
	sitting = false
	if g == "crossbow": _shoot_arrow(W, g, 1.0)
	elif g != "foam": _fire(W, g)
	if mags[g] <= 0: _reload(g)

var charge := 0.0             ## runa che si carica, da 0 a 1: parte lasciando il tasto, e sotto 1 rende molto meno (Magic.worth)
var _charge_off := false      ## rinunciato, o manca il mana: si aspetta che il tasto torni su

## La runa che il click lancia: quella in mano, o col bastone l'ultima scelta fra quelle che si hanno. "" = nessuna.
func rune() -> String:
	if Bal.RUNES.has(item()): return item() if count(item()) > 0 else ""
	if item() != "staff" or count("staff") <= 0: return ""
	if Bal.RUNES.has(_rune) and count(_rune) > 0: return _rune
	for k: String in Bal.RUNES:
		if count(k) > 0: return k
	return ""

## Una runa si carica tenendo premuto e parte lasciando, solo se e' pronta. Il destro rinuncia. Il mana si paga al lancio.
func _charge(dt: float) -> void:
	var down := key("use")
	if not down: _charge_off = false
	if mode == M.MANTLE or wheel_open() or not game.input_ok() and bot.is_empty():
		charge = 0.0
		_charge_off = down
		return
	if charge > 0.0 and key("grab"):
		charge = 0.0
		_charge_off = down
		return
	var k := rune()
	if not down:
		var c := charge
		charge = 0.0
		if c >= Bal.CAST_LEAST: game.magic.cast(self, k, c)
		return
	if _charge_off or _blow_t > 0.0: return
	if charge <= 0.0:
		if mana < Magic.cost(self, k):
			game.hud.say("Mana: serve %d" % int(Magic.cost(self, k)), k, true)
			Sfx.play("empty", -12.0, 0.8)
			_charge_off = true
			return
		Sfx.play("teleport", -24.0, 1.8)
	var was := charge
	charge = minf(1.0, charge + dt / float(Bal.RUNES[k].cast))
	if charge >= 1.0 and was < 1.0: Sfx.play("clip", -8.0, 1.5)

## L'arco si tende tenendo premuto e scocca lasciando. Il destro rinuncia; senza fiato la corda cede.
func _bow(dt: float, W: Dictionary, use: bool) -> void:
	if not game.input_ok() and bot.is_empty() or mode == M.MANTLE or _blow_t > 0.0 or wheel_open():
		pull = 0.0
		return
	if count(W.ammo) <= 0:
		pull = 0.0
		if use: game.hud.say("Finite", W.ammo, true)
		return
	var down := key("use")
	if not down: _pull_off = false
	if pull > 0.0 and key("grab"):
		pull = 0.0
		_pull_off = true
	if down and not _pull_off and _gun_t <= 0.0:
		if pull == 0.0: Sfx.play("rope", -10.0, 0.7)
		sitting = false
		pull = minf(1.0, pull + dt / W.pull * reload_k())
		if pull >= 1.0: spend(Bal.PULL_COST * dt)
		if stamina <= 0.0:
			pull = 0.0
			_pull_off = true
			game.hud.say("Senza fiato", "lungs", true)
	elif not down and pull > 0.0:
		var k := pull
		pull = 0.0
		if k < Bal.PULL_MIN: return
		_gun_t = W.cool
		bag.remove(W.ammo)
		_shoot_arrow(W, "bow", k)

## Parte una freccia: vola davvero, la seguono tutti, se colpisce lo decide chi l'ha tirata.
func _shoot_arrow(W: Dictionary, g: String, k: float) -> void:
	var b := cam.global_basis
	var a := randf() * TAU
	var r := sqrt(randf()) * spread(W)
	var d := (-b.z + b.x * cos(a) * r + b.y * sin(a) * r).normalized()
	var dmg: float = W.dmg * lerpf(Bal.PULL_WEAK, 1.0, k) * power("gun_dmg")
	Net.send_effect("arrow", [cam.global_position + d * 0.4, d * W.speed * lerpf(0.5, 1.0, k) + velocity * 0.3, Net.me(), dmg, g])
	_vm.recoil(0.7 if g == "crossbow" else 0.35, false)
	_rc_to += Vector2(W.kick * kick(), randf_range(-0.3, 0.3) * W.kick)
	_bloom = minf(_bloom + W.bloom, Bal.AIM_MAX)
	focus = 0.0
	_draw_t = 0.8

## Un grumo di schiuma: vola ad arco e si indurisce dove tocca.
func _foam() -> bool:
	var q := cam.global_position
	var d := -cam.global_basis.z
	var v := d * 26.0
	for i in 60:
		var nx := q + v * 0.04
		v.y -= Bal.GRAVITY * 0.04
		if gen.sdf(nx) > -0.25: break
		q = nx
		if q.distance_to(cam.global_position) > Bal.FOAM_REACH: break
	if gen.sdf(q) < -Bal.FOAM_R * 0.6: q = gen.drop(q, 40.0)      # niente a cui attaccarsi: cade e si ammucchia
	var id := gen.foam_near(q, 0.6)
	if id != 0:
		q = _beside(gen.foams[id][0], q, d)
	else: q += gen.normal(q, 0.8) * 0.5
	# anche ai piedi, ma mai attorno a chi spara: il grumo si scosta quanto basta
	var off := q - chest()
	if off.length() < Bal.FOAM_R + 0.35: q = chest() + (off.normalized() if off.length() > 0.1 else d) * (Bal.FOAM_R + 0.35)
	Net.send_effect("foam_shot", [cam.global_position - cam.global_basis.z * 0.6 + Vector3.DOWN * 0.2, q])
	Net.place("foam", {"pos": q})
	_vm.strike()
	return true

## Sulla schiuma gia' ferma il grumo nuovo si mette di lato o sopra, alla stessa distanza: mai verso chi spara.
func _beside(f: Vector3, q: Vector3, d: Vector3) -> Vector3:
	var fw := Vector3(d.x, 0, d.z)
	fw = fw.normalized() if fw.length() > 0.1 else -global_basis.z
	var side := fw.cross(Vector3.UP)
	var a0 := atan2((q - f).y, (q - f).dot(side))
	for r: float in [1.1, 2.0, 2.9]:
		for i in 8:
			var a := a0 + (i + 1) / 2 * (PI / 4) * (1.0 if i % 2 else -1.0)
			var c := f + (side * cos(a) + Vector3.UP * sin(a)) * Bal.FOAM_R * r
			if gen.sdf(c) < 0.0: return c
	return q + d * 0.6      # tutto pieno attorno: si ispessisce in avanti

func _reload(g: String) -> void:
	var W: Dictionary = Bal.WEAPONS[g]
	if mags[g] >= W.mag: return
	if count(W.ammo) <= 0:
		if mags[g] <= 0: game.hud.say("Finite", Bal.WEAPONS[g].ammo, true)
		return
	reloading = W.reload / reload_k()
	Sfx.play("reload", -8.0, randf_range(0.95, 1.05))

func reload_k() -> float:
	return (1.0 + hero.v("reload")) * hero.skill("reload")

static func falloff(W: Dictionary, d: float) -> float:
	return lerpf(1.0, W.min, clampf((d - W.full) / (W.far - W.full), 0.0, 1.0))

## Mezza apertura del cono dei colpi adesso, in radianti. Il mirino disegna proprio questa.
func spread(W: Dictionary) -> float:
	if W.spread <= 0.0: return 0.0
	var g := hero.grade("fuoco") if hero.exists() else 0.5
	var open := minf(aim_open + _bloom, Bal.AIM_MAX)
	var green := pow(1.0 - g, 2.0) if hero.exists() else 0.0      # la mano inesperta trema anche da fermi
	var tight: float = (W.spread + W.loose * open) * hero.skill("spread")
	if not W.has("hip"): return (tight + Bal.AIM_GREEN * green) * (1.0 - hero.v("aim"))
	# senza mirare si spara nel mucchio; il destro tenuto stringe fino alla rosa vera dell'arma
	var wide: float = W.hip * lerpf(Bal.AIM_HAND.x, Bal.AIM_HAND.y, g) + W.loose * open
	tight += Bal.AIM_REST * green
	return lerpf(maxf(wide, tight), tight, smoothstep(0.0, 1.0, focus)) * (1.0 - hero.v("aim"))

## Secondi per stringere del tutto la mira.
func aim_time() -> float:
	return lerpf(Bal.AIM_TIME.x, Bal.AIM_TIME.y, hero.grade("fuoco") if hero.exists() else 0.5)

func _can_aim() -> bool:
	var g := gun()
	return held and g != "" and Bal.WEAPONS[g].has("hip") and can_shoot(g) and reloading <= 0.0 and hammer.is_empty() and hold.what == "" and not wheel_open() and mode != M.MANTLE and (mode != M.CLIMB or drawn) and not (two() and _one_free())

func kick() -> float:
	return (1.0 - hero.v("recoil")) * hero.skill("kick")

func _steady(dt: float) -> void:
	aiming = _can_aim() or held and _can_toss()
	focus = minf(1.0, focus + dt / aim_time()) if aiming else maxf(0.0, focus - dt * 5.0)
	if aiming: sitting = false
	var to := 0.0
	if mode == M.WALK and is_on_floor() and not hang():
		to = clampf(Vector2(velocity.x, velocity.z).length() / Bal.WALK, 0.0, 2.0) * (Bal.AIM_CROUCH if crouched else 1.0)
	elif mode == M.WALK and not hang(): to = Bal.AIM_AIR
	else: to = (Bal.AIM_WALL if drawn and held else Bal.AIM_CLIMB) + clampf(moving, 0.0, 1.0)
	aim_open = lerpf(aim_open, to, 1.0 - exp(-dt * (12.0 if to > aim_open else 6.0)))      # si apre in fretta, si richiude piano
	_bloom = maxf(0.0, _bloom - dt * 1.6)

func _fire(W: Dictionary, g: String) -> void:
	var o := cam.global_position
	var b := cam.global_basis
	var ends := PackedVector3Array()
	var blood := PackedVector3Array()
	var hits := {}
	var felt := []
	var sp := spread(W)
	for i in W.pellets:
		var a := randf() * TAU
		var r := sqrt(randf()) * sp
		var d := (-b.z + b.x * cos(a) * r + b.y * sin(a) * r).normalized()
		var wall := gen.march(o, d, W.range)
		var far: float = wall if wall >= 0.0 else W.range
		var f: Dictionary = game.enemies.trace(o, d, far)
		if f.is_empty():
			ends.append(o + d * far)
			continue
		ends.append(f.pos)
		blood.append(f.pos)
		var k := "%s%d" % [f.kind, f.id]
		if not hits.has(k): hits[k] = {"kind": f.kind, "id": f.id, "dmg": 0.0, "head": false, "pos": f.pos}
		hits[k].dmg += W.dmg * falloff(W, f.dist) * (W.head * (1.0 + hero.v("head")) if f.head else 1.0)
		if f.head: hits[k].head = true
	for k in hits:
		hits[k].dmg *= power("gun_dmg")
		learn("fuoco", minf(hits[k].dmg * W.xp, 90.0) * Bal.XP_HIT)
		Net.strike(hits[k].kind, hits[k].id, hits[k].dmg, o)
		hit_t = 0.18
		hit_head = hits[k].head
		felt.append([hits[k].kind, hits[k].id, hits[k].pos, -b.z, clampf(hits[k].dmg / 45.0, 0.4, 1.4)])
	Net.send_effect("shot", [o + (-b.z * 0.7 + b.x * 0.16 - b.y * 0.14), ends, g, Net.me(), blood, felt])
	_vm.recoil(1.2 if Bal.kin(g) == "pistol" else 1.9)
	var up: float = W.kick * randf_range(0.85, 1.15) * kick()
	pitch = clampf(pitch + up * Bal.RECOIL_KEEP, -1.5, 1.5)
	_rc_to += Vector2(up * (1.0 - Bal.RECOIL_KEEP), randf_range(-0.35, 0.35) * W.kick * maxf(1.0, hero.skill("kick")))
	_bloom = minf(_bloom + W.bloom, Bal.AIM_MAX)
	focus = 0.0
	shake = maxf(shake, 0.35 if Bal.kin(g) == "pistol" else 0.65)

## La migliore arma da mischia che ho, o le mani.
func melee() -> String:
	var one := _one_free()
	if Bal.hits(item()) and count(item()) > 0 and not (one and item() in Bal.TWO): return item()
	for k in Bal.MELEE:
		if Bal.hits(k) and count(k) > 0 and not (one and k in Bal.TWO): return k
	return "fist"

func _blow() -> void:
	if _blow_t > 0.0 or mode == M.MANTLE:
		return
	var mk := melee()
	if vein() and count("pickaxe") > 0: mk = "pickaxe"      # davanti a una vena il piccone esce da solo
	var M_: Dictionary = Bal.MELEE.get(mk, {"dmg": Bal.HAMMER_DAMAGE, "cool": Bal.HAMMER_COOL})
	var cost: float = M_.get("cost", Bal.HAMMER_STAMINA)
	if stamina < cost:
		game.hud.say("Senza fiato", "lungs", true)
		return
	pull = 0.0
	if mode == M.CLIMB and two() and _draw_from < 0 and mk != item(): _draw_from = hand      # finito il colpo la si riprende
	_select(Bal.HAND_ITEMS.find(mk))
	hammer = {}
	_blow_t = M_.cool / (1.0 + hero.v("atk_speed")) / hero.skill("atk")
	spend(cost)
	_vm.strike()
	game.enemies.shots.cut()
	_swing = {"t": M_.get("land", Bal.BLOW_LAND), "mk": mk, "dmg": M_.dmg}
	Net.send_effect("swing", [Net.me(), cam.global_position, randf_range(0.9, 1.1) * (0.8 if Bal.kin(mk) == "club" else 0.65 if Bal.kin(mk) in ["axe", "maul"] else 1.0), _vm._combo, Bal.kin(mk),_swing.t])

func _esito_mischia(tipo: String) -> void:
	_vm.esito_impatto(tipo)
	if tipo!="vuoto": Net.send_effect("esito_mischia",[Net.me(),tipo])

var _swing := {}      ## colpo partito che deve ancora arrivare: {t, mk, dmg}

## La lama arriva: si decide adesso cosa ha preso.
func _impact() -> void:
	var mk: String = _swing.mk
	var dmg: float = _swing.dmg
	_swing = {}
	var o := cam.global_position
	var d := -cam.global_basis.z
	var M_: Dictionary = Bal.MELEE.get(mk, {})
	var reach: float = M_.get("reach", Bal.HAMMER_REACH)
	var f: Dictionary = game.enemies.aimed(o, d, reach)
	if f.is_empty() and target.get("dig", 0) != 0:
		_esito_mischia("roccia")
		_vm.land(0.05)
		if vein() and mk != "pickaxe":      # la vena resiste a tutto il resto
			var at: Vector3 = game.world.dig(target.dig).pos + Vector3.UP * 0.2
			Net.send_effect("clank", [at, (o - at).normalized()])
			game.hud.say("Serve il piccone", "pickaxe", true)
			return
		_dig(target.dig, mk)
		if mk in ["pickaxe", "machete"] and bag.wear(mk):
			game.hud.say("In pezzi", mk, true)
			Sfx.play("snap", -2.0)
		return
	if f.is_empty():
		var fo := gen.foam_near(o + d * 1.6, 0.4)
		if fo != 0:
			_esito_mischia("carne")
			Net.hit_foam(fo, 130.0)
			Net.send_effect("snd", ["splat", o, 0.8])
			return
		var t := gen.march(o, d, 1.7)
		if t >= 0.0:      # la roccia respinge la lama
			_esito_mischia("roccia")
			_vm.land(0.03)
			shake = maxf(shake, 0.22)
			Net.send_effect("clank", [o + d * t, gen.normal(o + d * t)])
		else: _esito_mischia("vuoto")
		return
	dmg *= power("melee_dmg")
	if riposte > 0.0:
		dmg *= 1.0 + Bal.RIPOSTE + hero.v("riposte")
		riposte = 0.0
	learn("melee", minf(dmg, 90.0) * Bal.XP_HIT)
	stamina = minf(max_stamina(), stamina + hero.v("hit_sta"))
	hp = minf(max_hp(), hp + hero.v("hit_hp"))
	mana = minf(top_mana(), mana + hero.v("hit_mana"))
	# il colpo si sente: la lama si ferma un istante nella carne, la vista segue il fendente
	_esito_mischia("carne")
	_vm.land(Bal.BLOW_STOP)
	shake = maxf(shake, 0.42)
	_rc_to += Vector2(-0.018, _vm.side * 0.03)
	hit_t = 0.18
	hit_head = false
	var punto: Vector3=f.pos
	if f.kind in ["raider","zombie"]:
		var v: Avatar=(game.enemies.raiders.vis if f.kind=="raider" else game.enemies.zombies.vis).get(f.id)
		if is_instance_valid(v):
			punto=Body.Gesto.superficie(v.global_position,v._man.size,o,d,v.get_meta("duck",false))
	Net.send_effect("blow", [f.kind, f.id, punto, d, clampf(dmg / 45.0, 0.5, 1.3)])
	Net.strike(f.kind, f.id, dmg, o)
	if M_.has("stun"): Net.parry(f.kind, f.id, chest())
	for x in (_beside_him(f, o, d, reach, M_.arc - 1) if M_.has("arc") else []):
		Net.send_effect("blow", [x.kind, x.id, x.pos, d, 0.8])
		Net.strike(x.kind, x.id, dmg * 0.7, o)
	if Bal.info(mk).has("uses") and bag.wear(mk):
		game.hud.say("In pezzi", mk, true)
		Sfx.play("snap", -2.0)

## Gli altri mostri che il fendente largo incontra, dal piu' vicino.
func _beside_him(f: Dictionary, o: Vector3, d: Vector3, reach: float, most: int) -> Array:
	var out := []
	for x in game.magic.near(o + d * reach * 0.6, reach * 0.8):
		var v: Vector3 = x.pos - o
		if x.kind == f.kind and x.id == f.id or v.length() > reach + 0.5 or v.normalized().dot(d) < 0.35: continue
		if gen.march(o, v.normalized(), v.length() - 0.5) >= 0.0: continue
		out.append(x)
	out.sort_custom(func(a, b): return a.pos.distance_squared_to(o) < b.pos.distance_squared_to(o))
	return out.slice(0, most)

## Sto guardando una vena di minerale?
func vein() -> bool:
	return target.get("vein", false)

var _dug := {}      ## cumulo -> colpi gia' dati

## A mani nude ci vuole il doppio. Chi rompe tutto con un colpo ("dig") ci riesce anche a pugni.
func _dig(id: int, mk := "") -> void:
	if Net.opened.has(id): return
	var D: Dictionary = game.world.dig(id)
	if D.is_empty(): return
	_dug[id] = _dug.get(id, 0.0) + (2.0 if hero.v("dig") > 0.0 else 0.5 if mk == "fist" else 1.0)
	shake = maxf(shake, 0.26)
	_rc_to += Vector2(-0.010, _vm.side * 0.016)
	if _dug[id] < D.hp:
		Net.send_effect("chip", [id, float(_dug[id]) / D.hp])      # il cumulo cala a ogni colpo, per tutti
		return
	if D.kind in Bal.VEIN_KINDS: learn("mining", 14.0)
	if target.type == "heap": Net.open_cache(Bal.HEAP + target.id)       # non si perde cio' che c'era da frugare
	Net.open_cache(id)
	for x in game.world.grass_near(D.pos, 0.9): Net.open_cache(x)      # il fendente falcia anche l'erba accanto

func _hammer(dt: float, use: bool) -> void:
	hammer.t += dt
	if cam.global_position.distance_to(hammer.pos) > 2.9 or mode == M.MANTLE:
		hammer = {}
		return
	if clicked or tapped("untie"):
		hammer = {}
		return
	if not use:
		return
	# su un computer lento il cursore visto al centro, quando il clic arriva, e' gia' piu' in la': vale il punto migliore appena mostrato
	var x := hammer_x()
	for i in range(1, 9):
		var y := hammer_x(Bal.HAMMER_SEEN * i / 8.0)
		if absf(y - 0.5) < absf(x - 0.5): x = y
	var e := absf(x - 0.5)
	var w := hammer_width()
	var sc := 1.0 if e < w * 0.5 else (0.6 if e < w else 0.0)
	hammer.score += sc
	hammer.marks.append([x, sc])
	_vm.strike()
	Net.send_effect("snd", ["hammer%d" % hammer.hits, hammer.pos, 1.0 if sc > 0.5 else 0.75])
	shake = maxf(shake, 0.25)
	hammer.hits += 1
	if hammer.hits >= 3:
		var q: float = hammer.score / 3.0
		bag.remove("piton")
		Sfx.at("piton_ok" if q > 0.55 else "piton_bad", hammer.pos, -4.0)
		game.hud.say("Solido" if q > 0.75 else ("Discreto" if q > 0.5 else "Precario"), "piton", q <= 0.5)
		game.auto_clip = mode == M.CLIMB or (not tie.is_empty() and tie.kind == "cord" and not is_on_floor())
		Net.place("piton", {"pos": hammer.pos, "n": hammer.n, "q": q})
		hammer = {}

func state() -> Array:
	return [global_position, lie_yaw if prone else yaw, pitch, mode + (10 if hang() else 0) + (40 if prone else 20 if crouched or sitting else 0), torch_on, item(), hp * 100.0 / max_hp(), tie.get("id", 0), tie.get("piv", PackedVector3Array()), moving, wall_n, sack != null, ["", "buckler", "shield"].find(shield()) + 10 * int(guarding) + 100 * int(mode == M.CLIMB and not one_hand())]
