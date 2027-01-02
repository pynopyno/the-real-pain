extends SceneTree
# Test autonomo. Le opzioni sono seme, scala effettiva, variabilità.
func _init():
	var args := OS.get_cmdline_user_args()
	var seed_v := int(args[0]) if args.size()>0 else 1001
	var sz := float(args[1]) if args.size()>1 else .35
	var form := Vector3i(int(args[2]) if args.size()>2 else 3,1,1)
	var g = load("res://scripts/cave_gen.gd").new(seed_v,1,sz,Bal.BORGHI,Bal.BORGHI_MAX,form)
	var out = {"depth":g.depth,"h":[],"e":[],"ends":[],"p":pts(g.path),"len":roundi(g.length_of(g.path))}
	var issues = 0
	for h in g.halls: out.h.append(xyz(h.pos)+[h.r])
	for e in g.links:
		out.e.append([e.a,e.b,e.safe,pts(e.pts),e.get("inlet",""),e.get("outlet","")])
		if e.safe and (e.get("inlet","lato")!="lato" or e.get("outlet","lato")!="lato"): issues+=1
		if e.get("inlet","")=="pavimento" and (g.halls[e.a].lake or e.a==0): issues+=1
		if e.get("outlet","")=="volta" and e.b>=g.fin0(): issues+=1
	for e in g.ends:
		out.ends.append([e.hall,e.kind,pts(e.pts)])
		var wet = g.water_at(g.drop(e.pos,12.)+Vector3.UP*.1).x > 0.
		var cache = false
		for c in g.caches:
			if c.pos.distance_to(e.pos)<6.: cache=true
		var ok = (e.kind=="riparo")==g.sheltered(e.pos) and (e.kind=="pozza")==wet and (e.kind=="scorta")==cache
		if not ok:
			print("ATTENZIONE ",e.kind," ",e.pos," acqua ",wet," scorta ",cache)
			issues+=1
	var f=FileAccess.open("user://abissi-%d.json"%seed_v,FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("ABISSI ",seed_v," sale ",g.halls.size()," rami ",g.ends.size()," controlli falliti ",issues)
	quit(1 if issues else 0)
func xyz(p):
	return [snappedf(p.x,.01),snappedf(-p.y,.01),snappedf(p.z,.01)]
func pts(v):
	var a=[]
	for p in v:a.append(xyz(p))
	return a
