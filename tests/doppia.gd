extends SceneTree
func h(s, z): 
	var g = CaveGen.new(s, 1, z, Bal.BORGHI, Bal.BORGHI_MAX, Vector3i(5,1,1))
	return [hash(g.path), hash(g.ends), hash(g.shelters), hash(g.coves.map(func(c): return c.pts)), hash(g.statues.map(func(x): return [x.pos, x.kind])), hash(g.homes.map(func(x): return x.pos)), hash(g.lakes), hash(g.liquids.map(func(x): return str(x)))]
func _init():
	for s in 3:
		var a = h(2000 + s, 0.35); var b = h(2000 + s, 0.35); print("DOPPIA ", s, " ", a == b, " ", a if a == b else [a, b])
	quit()
