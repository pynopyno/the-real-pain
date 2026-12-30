extends "res://tests/meccaniche.gd"
## Dove finiscono i mercanti, su quattro caverne da --seed.
func _ready():
	await get_tree().process_frame; var none = 0; var far = 0; var tot = 0; var s0 = int(dev.a.get("seed", "1000"))
	for s in range(s0, s0 + 4):
		var G = CaveGen.new(s, 1 + s % 4, 0.6)
		for i in G.rests.size():
			var p = Bottega.place(G, i); tot += 1
			if p == Critters.NONE: none += int(i == 0); far += int(i > 0); print("  senza ", s, " ", i)
	print("MERCANTI: senza al bivacco %d, ai ristori %d, su %d posti" % [none, far, tot]); get_tree().quit()
