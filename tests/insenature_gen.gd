extends SceneTree
## Quante insenature escono, seme per seme, e quanto tempo costano: -s tests/insenature_gen.gd -- --taglia=0.2
func _init():
	var a := {}
	for x in OS.get_cmdline_user_args(): a[x.trim_prefix("--").get_slice("=", 0)] = x.get_slice("=", 1)
	var from := int(a.get("da", "1000"))
	for s in range(from, from + int(a.get("semi", "6"))):
		var t := Time.get_ticks_msec()
		var g := CaveGen.new(s, 1, float(a.get("taglia", "0.2")))
		var t1 := Time.get_ticks_msec()
		var c := g.coves.filter(func(x): return not x.crack)
		var before := g.coves.size()
		var tunnels := g.rooms.size() + g.links.filter(func(l): return l.kind == "galleria").size()
		var t2 := Time.get_ticks_msec()
		g.coves.clear(); g._ki.clear(); CaveGen.Insenature.dig(g)
		print("seme %d: %d ms (insenature %d); tunnel %d, insenature %d, percorribili %d (acqua %d, cieche %d, incroci %d, alte %d), lunghezza media %.0f, max %d, pozze %d, uguali %s" % [s, t1 - t, Time.get_ticks_msec() - t2, tunnels, before, c.size(), c.filter(func(x): return x.wet).size(),
			c.filter(func(x): return x.into.size() == 1).size(), c.filter(func(x): return x.into.max() >= 0).size(), c.filter(func(x): return x.h > 1.0).size(), c.reduce(func(a, x): return a + x.pts.size() - 1, 0.0) / maxf(1, c.size()), c.map(func(x): return x.pts.size() - 1).max(), g.liquids.size(), before == g.coves.size()])
	quit()
