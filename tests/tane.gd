extends Node
## Solo generazione: su piu' caverne controlla che ci siano tana del boss e schemi.  --da=1000 --semi=5 --taglia=0.5
var main; var dev
func _ready():
	await get_tree().process_frame; var none = 0; var few = 0
	for s in range(int(dev.a.get("da", "1000")), int(dev.a.get("da", "1000")) + int(dev.a.get("semi", "5"))):
		Net.sandbox = true; main.profile.boss = int(dev.a.get("certo", "0")); Net.boss = main.profile.boss > 0; main._do_host(); Net.start_expedition(s, float(dev.a.get("taglia", "0.5")))
		while main.game == null or main.game.loading(): await get_tree().process_frame
		var g = main.game; var E = g.enemies; var ks = g.gen.caches.filter(func(c): return c.has("schema")); var H = g.gen.halls[E.lair] if E.lair >= 0 else {}
		print("  seme ", s, " hall ", g.gen.halls.size(), " tana ", E.lair, " fascia ", H.get("band", -1), " di ", g.gen.halls[-1].band, " quota ", snappedf(H.pos.y / g.gen.halls[-1].pos.y, 0.01) if E.lair >= 0 else 0, " raggio ", H.get("r", 0), " schemi ", ks.size(), " di nicchia ", ks.filter(func(c): return c.has("rich")).size(), " tipo ", E.bosses.b.get("kind", -1)); none += int(E.lair < 0); few += int(ks.is_empty())
		Net.leave(); main._drop_game(); await get_tree().process_frame
	print("FALLITI ", few, " senza tana ", none); get_tree().quit()
