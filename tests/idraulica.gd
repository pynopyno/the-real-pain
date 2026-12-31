extends SceneTree
## --headless --path . -s res://tests/idraulica.gd -- 1000 1014 0.2
var errors := 0
var falls := 0
var rows := 0
var tall := 0
var lake := 0
var rock := 0
var stream := 0
var coves := 0
var longest := 0.0

func check(ok: bool, msg: String, p: Vector3) -> void:
	if ok: return
	errors += 1
	if errors < 12: print("FAIL ",msg," ",p)

func _init():
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args.size() > 0 else 1000
	var last := int(args[1]) if args.size() > 1 else 1004
	var scale_ := float(args[2]) if args.size() > 2 else 0.2
	for sd in range(first,last+1):
		var g = load("res://scripts/cave_gen.gd").new(sd,1,scale_)
		print("Seed ",sd," / ",g.flow.runs.size()," tratti, ",g.flow.impacts.size()," impatti")
		check(g.flow.impacts.size() == g.flow.runs.filter(func(r): return r.drop).size(),"getto senza impatto",Vector3.ZERO)
		for r in g.flow.runs:
			var p: PackedVector3Array = r.p
			if r.low: coves += 1
			for i in r.count:
				rows += 1
				var probe: Vector3 = p[i] - Vector3.UP*(r.depth+0.38)
				check(g.bare(probe)>-0.09 or g.Hydrology._bed(g,p[i],r.depth+0.4) != INF,"letto sospeso",p[i])
				if i>0: check(absf(p[i-1].y-p[i].y)<1.1,"dislivello non trattato",p[i])
			if not r.drop: continue
			falls += 1
			var h := p[r.count-1].y - p[-1].y
			longest = maxf(longest,h)
			if h > 3.0: tall += 1
			for j in range(r.count,p.size()):
				check(p[j].y <= p[j-1].y and r.speed[j] >= r.speed[j-1]-0.001,"gravita",p[j])
				check(p[j].distance_to(p[j-1]) < 0.30,"getto interrotto",p[j])
				if j < p.size()-1 and p[r.count-1].y-p[j].y > 0.75:
					check(g.water_at(p[j]).x < 0.02,"corrente in volo",p[j])
			match r.hit:
				-2:
					rock += 1
					check(absf(g.bare(p[-1]))<0.035,"contatto con roccia",p[-1])
				-3:
					stream += 1
					check(g.flow.at(p[-1]).x>0,"contatto con fiume",p[-1])
				-4: check(false,"manca fondo",p[-1])
				_:
					lake += 1
					check(absf(g.lakes[r.hit].pos.y-p[-1].y)<0.02,"quota lago",p[-1])
	print("Sezioni ",rows," insenature ",coves," salti ",falls," oltre 3m ",tall," massimo ",longest," roccia ",rock," lago ",lake," fiume ",stream)
	print("FALLITI ",errors)
	quit(1 if errors else 0)

