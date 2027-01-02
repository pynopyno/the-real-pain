extends SceneTree
## --headless --path . --script tests/population.gd
const P = preload("res://scripts/population.gd")
var checks := 0
var failed := 0
func check(cond: bool, context: Array) -> void:
	checks += 1
	if cond: return
	if failed < 5: push_error(str(context))
	failed += 1

func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234567
	for n in 1001:
		var humans := roundi(n*0.60)
		var p := P.plan(n,humans,n,n/8,0,n,n,true,rng)
		var count: int = p.deck.size()+p.tiny+p.zombies+humans
		var spider: int = p.deck.count(0)+p.deck.count(1)+p.deck.count(2)+p.tiny
		var flies: int = p.deck.count(4)
		check(count==n and spider>=floori(n*.20) and spider<=floori(n*.20)+ceili(n*.14) and flies==roundi(n*.10),[n,humans,spider,flies,count])
		check(abs(p.deck.count(1)-p.deck.count(2))<=1,[n,spider])
		check(p.deck.count(5)*2<=p.deck.count(3)+2 and p.deck.count(5)<=n*.05+1,["lizard rari",n,p.deck.count(5),p.deck.count(3)])
	# Molte case e appena 31 posti normali come nel piano ridotto del seme 1001.
	for mandatory in [4,19]:
		var scarce := P.plan(158,95,31,13,mandatory,114,10,true,rng)
		var fauna := 0
		for k in [3,5,6,7,8]: fauna+=scarce.deck.count(k)
		check(scarce.deck.count(4)==16 and fauna>=5 and scarce.zombies>=mandatory,[mandatory,fauna,scarce])
		check(scarce.deck.size()+scarce.tiny+scarce.zombies==63,[mandatory,scarce])
	for i in 20000:
		var humans := rng.randi_range(0,100)
		var regular := rng.randi_range(0,100)
		var tiny := rng.randi_range(0,100)
		var z := rng.randi_range(0,100)
		var obligatory := rng.randi_range(0,z)
		var wet := rng.randi_range(0,10)
		var n := humans + rng.randi_range(0,regular+tiny+z)
		var models := rng.randf() > .15
		var p := P.plan(n,humans,regular,tiny,obligatory,z,wet,models,rng)
		var count: int = p.deck.size()+p.tiny+p.zombies+humans
		var spider: int = p.deck.count(0)+p.deck.count(1)+p.deck.count(2)+p.tiny
		var ctx := [n,humans,regular,tiny,obligatory,z,wet,models,count,spider]
		check(count<=maxi(n,humans+obligatory) and spider*2<=count+1,ctx)
		check(p.deck.size()<=regular and p.tiny<=tiny and p.tiny>=0 and p.zombies>=obligatory and p.zombies<=z,ctx)
		check(p.deck.count(6)+p.deck.count(7)<=wet and (models or p.deck.count(0)==p.deck.size()),ctx)
	var pop := P.new()
	var flies := 0
	for i in 10000:
		var k: int = pop.hunter(rng)
		flies+=int(k==P.ROACH)
		check(pop.spiders*2<=i+1 and k in [P.BASE,P.CHUP,P.ROACH,P.LIZARD],[i,k])
	check(pop.spiders==5000 and flies==1000,[pop.spiders,flies])
	print("population checks=",checks," failed=",failed)
	quit(1 if failed>0 else 0)
