extends "res://tests/passaggio.gd"
## Murales: quanti, dove, sempre uguali dallo stesso seme, mai su vie o porte. --foto=1 in finestra: d_* da lontano e da vicino. --taglia=0.667 = vera.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1000")), float(dev.a.get("taglia", "0.3")))
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; calm(); var G = g.gen; var t = Time.get_ticks_usec(); var P = Murales.piano(G); var ms = (Time.get_ticks_usec() - t) / 1000.0
	var quanti = {}; for o in P.opere: var k = "hall" if o.hall else "segni" if o.slug in Murales.SEGNI else "%.1f m" % o.alto; quanti[k] = quanti.get(k, 0) + 1
	print("  piano in %.0f ms: %s, %d blocchi" % [ms, quanti, P.blocchi.size()]); ok("ce ne sono", P.opere.size() > 2)
	ok("giganti nelle hall", P.opere.any(func(o): return o.hall and o.alto >= 6.0), P.opere.filter(func(o): return o.hall).map(func(o): return o.alto))
	ok("stesso seme, stesso piano", hash(Murales.piano(G)) == hash(P)); ok("mai piu' di quattro per blocco", P.blocchi.values().all(func(b): return b.size() <= Murales.POSTI))
	for i in 300: if g.world.murales.is_empty(): await w(0.1)
	ok("nel mondo lo stesso piano", hash(g.world.murales) == hash(P))
	if dev.a.has("foto"):
		p.torch_on = true; p.torch_fuel = 100.0; p.frozen = true; var visti = {}; var n = 0
		for o in P.opere:
			var k = "hall" if o.hall else "segno" if o.slug in Murales.SEGNI else str(o.alto)
			if visti.get(k, 0) >= (3 if o.hall else 2) or n > 10: continue
			visti[k] = visti.get(k, 0) + 1; n += 1
			var mira = o.base + Vector3.UP * o.alto * 0.5; var largo = minf(maxf(G.march(mira + o.fronte * 2.0, o.fronte, 14.0), 0.5) + 1.2, o.alto * 1.1 + 1.0)
			p.global_position = mira + o.fronte * largo - Vector3.UP * 1.4; p.velocity = Vector3.ZERO; await w(4.0); await aim(mira); await w(0.4)
			var l = OmniLight3D.new(); l.omni_range = 30.0; l.light_energy = float(dev.a.get("luce", "0")); g.add_child(l); l.global_position = mira + o.fronte * largo * 0.8; await w(0.2); await snap("d_%s_%s" % [k, o.slug])
			if o.hall or o.alto > 3.0: p.global_position = mira + o.fronte * (G.march(mira + o.fronte * 3.0, -o.fronte, 6.0) * -1.0 + 4.3) - Vector3.UP * 1.4; await w(0.3); await aim(mira); await w(0.4); await snap("d_%s_%s_vicino" % [k, o.slug])
			if k == "3.6" and visti[k] == 1:      # il segno del giocatore (Y) resta sopra
				Net.players[Net.me()].tag = -99.0; p._mark_next = 0.0; p.mark_t = 0.0; p.frozen = false; p.bot["tap_tag"] = true; await w(0.5); p.frozen = true
				ok("il segno si lascia anche sul murale", Net.objs.values().any(func(x): return x.kind == "tag")); await w(1.8); await snap("d_segnato")
			l.queue_free()
		print("  blocchi dipinti %d, video %d MB" % [g.world._dipinti.size(), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576])
	print("FALLITI ", fails); get_tree().quit()
