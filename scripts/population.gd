extends RefCounted
## Bilancio delle presenze iniziali. Non conta ambienti pericolosi, fauna minuta,
## boss e loro evocazioni. I numeri delle specie seguono l'enum di fauna.gd.
const BASE := 0
const BGE := 1
const RECLUSE := 2
const CHUP := 3
const ROACH := 4
const LIZARD := 5
const ENTITY := 6
const CREATURE := 7
const FRIEND := 8

## Le altre specie, dodici posti (0.63, committente): un lizard invece di quattro, tre chupacabra, e quattro ragni in piu'.
const MIX := [LIZARD, CHUP, CHUP, CHUP, FRIEND, FRIEND, FRIEND, FRIEND, BASE, BASE, BASE, BASE]

static func shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size()-1, 0, -1):
		var j := rng.randi_range(0,i)
		var prev = a[j]
		a[j] = a[i]
		a[i] = prev

## Con slot sufficienti, 20% (arrotondato per difetto) di ragni piu' quelli di MIX, 10%, il resto
## dopo gli NPC va alle altre specie. I guardiani non si cancellano mai.
static func plan(total: int, people: int, ordinary: int, tiny: int, min_z: int, max_z: int, water: int, models: bool, rng: RandomNumberGenerator) -> Dictionary:
	# Nelle insenature entrano solo ragnetti. Anche usando tutte le tane
	# ordinarie e tutti gli zombie, non ne entrano più di un quarto di questi.
	var max_tiny := mini(tiny, floori((people + ordinary + max_z) / 4.0))
	var usable := mini(maxi(total - people,min_z),ordinary + max_z + max_tiny)
	if not models:
		usable = mini(usable, max_z + floori((people + max_z) / 4.0))
	var spider := mini(floori((people + usable) / 5.0),mini(usable - min_z,ordinary + tiny))
	# Riservare prima gli spazi realmente utilizzabili dai mosconi e
	# da almeno il 5% di bestie diverse. Gli zombie non prestano le loro
	# postazioni nelle case e le insenature non ospitano specie grandi.
	var flies := 0
	if models:
		var usable_normal := mini(ordinary, usable - min_z)
		flies = mini(roundi((people + usable) * 0.10), usable_normal)
		var fauna_slots := mini(usable_normal, flies + roundi((people + usable) * 0.05))
		spider = mini(spider, mini(usable - min_z,ordinary + tiny) - fauna_slots)
		# Se restano quasi solo insenature, ridurre i ragni prima di
		# sacrificare BGE e Recluse, salvo carenza anche di zombie.
		var necessary_tiny := maxi(0,usable - ordinary - max_z)
		spider = mini(spider, maxi(necessary_tiny,2*(ordinary - fauna_slots)+1))
	var other := usable - spider - flies
	# Un sesto del gruppo misto va agli zombie, salvo i custodi dei borghi.
	var zeds := clampi(roundi(other / 6.0) if models else other, min_z, mini(max_z,other))
	var simple := roundi(spider * 0.5) if models else spider
	var share := float(tiny) / maxi(1, tiny + ordinary)
	var burrows := mini(roundi(simple * share), tiny)
	var needed := maxi(0,usable - ordinary - max_z)
	burrows = maxi(burrows, mini(mini(maxi(simple,needed),tiny), usable - ordinary - zeds))
	simple = maxi(simple,burrows)
	zeds = maxi(zeds,usable - ordinary - burrows)
	flies = mini(flies,usable-zeds-spider)
	var deck := []
	for i in simple - burrows: deck.append(BASE)
	var offset := rng.randi_range(0,1)
	for i in spider - simple: deck.append(BGE if (i+offset)%2==0 else RECLUSE)
	for i in flies: deck.append(ROACH)
	if models:
		var bag := []
		for i in mini(ordinary - deck.size(), usable-zeds-spider-flies):
			if bag.is_empty():
				bag = MIX.duplicate()
				if water > 0: bag.append_array([ENTITY, ENTITY, ENTITY, ENTITY, CREATURE, CREATURE, CREATURE, CREATURE])
				shuffle(bag,rng)
			var k: int = bag.pop_back()
			if k == ENTITY or k == CREATURE:
				if water > 0: water -= 1
				else: k = MIX[rng.randi_range(0,MIX.size()-1)]
			deck.append(k)
	shuffle(deck,rng)
	return {"deck":deck, "tiny":burrows, "zombies":zeds}

## Le ondate sono esclusivamente di mostri. Mazzi lunghi per evitare
## che si ripetano sempre allo stesso modo. Gli zombie arrivano a parte.
## I cacciatori speciali a distanza non inseguono lungo la scia.
var hunters := []
var issued := 0
var spiders := 0

func hunter(rng: RandomNumberGenerator) -> int:
	if hunters.is_empty():
		for i in 10: hunters.append_array([BASE, BASE, BASE, BASE, BASE, ROACH, CHUP, CHUP, CHUP, LIZARD])
		shuffle(hunters,rng)
	issued += 1
	# I ragni non superano la meta' nemmeno nei prefissi incompleti.
	if hunters.back() == BASE and (spiders + 1) * 2 > issued:
		for i in hunters.size():
			if hunters[i] != BASE:
				hunters[-1] = hunters[i]
				hunters[i] = BASE
				break
	var k: int = hunters.pop_back()
	if k == BASE: spiders += 1
	return k
